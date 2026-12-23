"""Items API: create, read, list and delete items in PostgreSQL.

A new item is "pending" until the worker has handled its job.
"""

import json
import os
import time
import uuid

import boto3
import psycopg
from botocore.config import Config
from botocore.exceptions import BotoCoreError, ClientError
from flask import Flask, request
from psycopg.rows import dict_row

app = Flask(__name__)

QUEUE_URL = os.environ["QUEUE_URL"]

# Region, credentials and endpoint come from the environment. Short timeouts, so that a
# request can't hang when SQS is down.
sqs = boto3.client(
    "sqs",
    config=Config(
        connect_timeout=2,
        read_timeout=3,
        retries={"mode": "standard", "total_max_attempts": 2},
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
            return
        except psycopg.OperationalError as error:
            app.logger.warning("Database not ready: %s", error)
            time.sleep(2)
    raise RuntimeError("Could not connect to the database")


def to_json(item):
    return {"id": str(item["id"]), "name": item["name"], "status": item["status"]}


@app.get("/health")
def health():
    return {"status": "ok"}


@app.post("/items")
def create_item():
    data = request.get_json(force=True, silent=True)
    name = data.get("name") if isinstance(data, dict) else None
    if not isinstance(name, str) or not name.strip():
        return {"message": "Body must be JSON with a non-empty 'name'"}, 400

    item = {"id": uuid.uuid4(), "name": name, "status": "pending"}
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
            "SELECT id, name, status FROM items ORDER BY created_at DESC LIMIT 100"
        ).fetchall()
    return {"items": [to_json(row) for row in rows]}


@app.get("/items/<uuid:item_id>")
def get_item(item_id):
    with connect() as db:
        row = db.execute(
            "SELECT id, name, status FROM items WHERE id = %s", (item_id,)
        ).fetchone()
    return to_json(row) if row else ({"message": "Item not found"}, 404)


@app.delete("/items/<uuid:item_id>")
def delete_item(item_id):
    with connect() as db:
        deleted = db.execute("DELETE FROM items WHERE id = %s", (item_id,)).rowcount
    return ("", 204) if deleted else ({"message": "Item not found"}, 404)


create_table()
