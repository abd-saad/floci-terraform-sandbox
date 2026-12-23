"""Items API: create, read, list and delete items in PostgreSQL."""

import time
import uuid

import psycopg
from flask import Flask, request
from psycopg.rows import dict_row

app = Flask(__name__)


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
            return
        except psycopg.OperationalError as error:
            app.logger.warning("Database not ready: %s", error)
            time.sleep(2)
    raise RuntimeError("Could not connect to the database")


def to_json(item):
    return {"id": str(item["id"]), "name": item["name"]}


@app.get("/health")
def health():
    return {"status": "ok"}


@app.post("/items")
def create_item():
    data = request.get_json(force=True, silent=True)
    name = data.get("name") if isinstance(data, dict) else None
    if not isinstance(name, str) or not name.strip():
        return {"message": "Body must be JSON with a non-empty 'name'"}, 400

    item = {"id": uuid.uuid4(), "name": name}
    with connect() as db:
        db.execute("INSERT INTO items (id, name) VALUES (%(id)s, %(name)s)", item)
    return to_json(item), 201


@app.get("/items")
def list_items():
    with connect() as db:
        rows = db.execute(
            "SELECT id, name FROM items ORDER BY created_at DESC LIMIT 100"
        ).fetchall()
    return {"items": [to_json(row) for row in rows]}


@app.get("/items/<uuid:item_id>")
def get_item(item_id):
    with connect() as db:
        row = db.execute(
            "SELECT id, name FROM items WHERE id = %s", (item_id,)
        ).fetchone()
    return to_json(row) if row else ({"message": "Item not found"}, 404)


@app.delete("/items/<uuid:item_id>")
def delete_item(item_id):
    with connect() as db:
        deleted = db.execute("DELETE FROM items WHERE id = %s", (item_id,)).rowcount
    return ("", 204) if deleted else ({"message": "Item not found"}, 404)


create_table()
