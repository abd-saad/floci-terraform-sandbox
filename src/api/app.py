"""Items API: create, read, list and delete items in PostgreSQL.

A new item is "pending" until the worker has handled its job. An item can have one file, which
the browser uploads to and downloads from S3 itself, with links that this API signs.
"""

import json
import os
import time
import unicodedata
import uuid
from urllib.parse import quote

import boto3
import psycopg
from botocore.config import Config
from botocore.exceptions import BotoCoreError, ClientError
from flask import Flask, request
from psycopg.rows import dict_row

app = Flask(__name__)
# Every request body is a small piece of JSON. Files go straight to S3.
app.config["MAX_CONTENT_LENGTH"] = 64 * 1024

QUEUE_URL = os.environ["QUEUE_URL"]
ATTACHMENTS_BUCKET = os.environ["ATTACHMENTS_BUCKET"]
# Where the browser reaches S3. Empty on AWS, where that is the same address as for the API.
S3_PUBLIC_ENDPOINT = os.environ.get("S3_PUBLIC_ENDPOINT")

MAX_ATTACHMENT_BYTES = 10 * 1024 * 1024
LINK_SECONDS = 300

# Region, credentials and endpoint come from the environment. Short timeouts, so that a
# request can't hang when SQS or S3 is down.
aws_config = Config(
    connect_timeout=2,
    read_timeout=3,
    retries={"mode": "standard", "total_max_attempts": 2},
)
sqs = boto3.client("sqs", config=aws_config)
s3 = boto3.client("s3", config=aws_config)

# Only signs links, which doesn't connect to S3. A link works only for the address it was
# signed for.
s3_links = boto3.client(
    "s3",
    endpoint_url=S3_PUBLIC_ENDPOINT or None,
    config=Config(
        signature_version="s3v4",
        # On AWS, "virtual" gives the address of the bucket's own region.
        s3={"addressing_style": "path" if S3_PUBLIC_ENDPOINT else "virtual"},
    ),
)


def connect():
    # Host, user, password and database come from the PG* environment variables.
    return psycopg.connect(connect_timeout=5, row_factory=dict_row)


def create_table():
    # The database can still be starting when the container does.
    for attempt in range(30):
        try:
            with connect() as db:
                db.execute(
                    """
                    CREATE TABLE IF NOT EXISTS items (
                        id uuid PRIMARY KEY,
                        name text NOT NULL,
                        created_at timestamptz NOT NULL DEFAULT now()
                    )
                    """
                )
                # Items from before this column existed count as ready.
                db.execute(
                    """
                    ALTER TABLE items
                    ADD COLUMN IF NOT EXISTS status text NOT NULL DEFAULT 'ready'
                    """
                )
                # The name of the item's file, or null if it has none.
                db.execute("ALTER TABLE items ADD COLUMN IF NOT EXISTS attachment text")
            return
        except psycopg.OperationalError as error:
            app.logger.warning("Database not ready: %s", error)
            time.sleep(2)
    raise RuntimeError("Could not connect to the database")


def to_json(item):
    return {
        "id": str(item["id"]),
        "name": item["name"],
        "status": item["status"],
        "attachment": item["attachment"],
    }


def read_body():
    data = request.get_json(force=True, silent=True)
    return data if isinstance(data, dict) else {}


def is_name(name):
    # No control characters (Cc), and no half characters (Cs), which can't be saved.
    return (
        isinstance(name, str)
        and name.strip() != ""
        and len(name) <= 255
        and not any(unicodedata.category(char) in ("Cc", "Cs") for char in name)
    )


def is_uploaded(item_id):
    try:
        file = s3.head_object(Bucket=ATTACHMENTS_BUCKET, Key=str(item_id))
    except ClientError as error:
        # Without s3:ListBucket, S3 answers 403 for a file that doesn't exist.
        if error.response["ResponseMetadata"]["HTTPStatusCode"] in (403, 404):
            return False
        raise
    return file["ContentLength"] <= MAX_ATTACHMENT_BYTES


# Errors from SQS are handled where the job is sent, so these come from S3.
@app.errorhandler(BotoCoreError)
@app.errorhandler(ClientError)
def storage_error(error):
    app.logger.error("File storage failed: %s", error)
    return {"message": "Could not reach the file storage, try again later"}, 503


@app.get("/health")
def health():
    return {"status": "ok"}


@app.post("/items")
def create_item():
    name = read_body().get("name")
    if not is_name(name):
        return {"message": "'name' must be text of at most 255 characters"}, 400

    item = {"id": uuid.uuid4(), "name": name, "status": "pending", "attachment": None}
    try:
        with connect() as db:
            db.execute(
                "INSERT INTO items (id, name, status) VALUES (%(id)s, %(name)s, %(status)s)",
                item,
            )
            # Send the job before the item is saved, so no item is ever without a job. An
            # error here undoes the insert.
            sqs.send_message(
                QueueUrl=QUEUE_URL, MessageBody=json.dumps({"item_id": str(item["id"])})
            )
    except (BotoCoreError, ClientError) as error:
        app.logger.error("Could not send the job: %s", error)
        return {"message": "Could not queue the item, try again later"}, 503
    return to_json(item), 201


@app.get("/items")
def list_items():
    with connect() as db:
        rows = db.execute(
            "SELECT id, name, status, attachment FROM items ORDER BY created_at DESC LIMIT 100"
        ).fetchall()
    return {"items": [to_json(row) for row in rows]}


@app.get("/items/<uuid:item_id>")
def get_item(item_id):
    with connect() as db:
        row = db.execute(
            "SELECT id, name, status, attachment FROM items WHERE id = %s", (item_id,)
        ).fetchone()
    return to_json(row) if row else ({"message": "Item not found"}, 404)


@app.delete("/items/<uuid:item_id>")
def delete_item(item_id):
    with connect() as db:
        deleted = db.execute("DELETE FROM items WHERE id = %s", (item_id,)).rowcount
        if deleted:
            # Before the delete is saved, so an error here keeps the item. Every item, because
            # a file can be uploaded without its name being saved.
            s3.delete_object(Bucket=ATTACHMENTS_BUCKET, Key=str(item_id))
    return ("", 204) if deleted else ({"message": "Item not found"}, 404)


@app.post("/items/<uuid:item_id>/attachment")
def create_upload_link(item_id):
    body = read_body()
    size = body.get("size")
    if not is_name(body.get("name")):
        return {"message": "'name' must be a file name of at most 255 characters"}, 400
    # `type`, because True is also an int.
    if type(size) is not int or not 1 <= size <= MAX_ATTACHMENT_BYTES:
        return {"message": f"'size' must be from 1 to {MAX_ATTACHMENT_BYTES} bytes"}, 400

    with connect() as db:
        if not db.execute("SELECT 1 FROM items WHERE id = %s", (item_id,)).fetchone():
            return {"message": "Item not found"}, 404

    # The size is part of the signature, so S3 refuses a file of another size.
    link = s3_links.generate_presigned_url(
        "put_object",
        Params={"Bucket": ATTACHMENTS_BUCKET, "Key": str(item_id), "ContentLength": size},
        ExpiresIn=LINK_SECONDS,
    )
    return {"upload_url": link}


@app.put("/items/<uuid:item_id>/attachment")
def save_attachment(item_id):
    name = read_body().get("name")
    if not is_name(name):
        return {"message": "'name' must be a file name of at most 255 characters"}, 400

    with connect() as db:
        item = db.execute(
            """
            UPDATE items SET attachment = %s WHERE id = %s
            RETURNING id, name, status, attachment
            """,
            (name, item_id),
        ).fetchone()
        if not item:
            # The item was deleted during the upload, so nothing else would remove the file.
            s3.delete_object(Bucket=ATTACHMENTS_BUCKET, Key=str(item_id))
            return {"message": "Item not found"}, 404
        # After the update, which makes a delete of the same item wait.
        if not is_uploaded(item_id):
            db.rollback()
            return {"message": "The file is not uploaded, or is too large"}, 409
    return to_json(item)


@app.get("/items/<uuid:item_id>/attachment")
def create_download_link(item_id):
    with connect() as db:
        item = db.execute("SELECT attachment FROM items WHERE id = %s", (item_id,)).fetchone()
    if not item or item["attachment"] is None:
        return {"message": "File not found"}, 404

    # Always a download, never a page that opens in the browser. filename* (RFC 6266) takes
    # any name, with everything but plain letters, digits and _.-~ percent-encoded.
    name = quote(item["attachment"], safe="")
    link = s3_links.generate_presigned_url(
        "get_object",
        Params={
            "Bucket": ATTACHMENTS_BUCKET,
            "Key": str(item_id),
            "ResponseContentDisposition": f"attachment; filename*=UTF-8''{name}",
            "ResponseContentType": "application/octet-stream",
        },
        ExpiresIn=LINK_SECONDS,
    )
    return {"download_url": link}


create_table()
