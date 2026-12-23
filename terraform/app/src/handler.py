"""Items API: create, read, list and delete items in DynamoDB."""

import base64
import json
import os
import uuid

import boto3

table = boto3.resource("dynamodb").Table(os.environ["TABLE_NAME"])


def respond(status, body=None):
    response = {"statusCode": status}
    if body is not None:
        response["headers"] = {"content-type": "application/json"}
        response["body"] = json.dumps(body)
    return response


def create_item(event):
    raw = event.get("body") or ""
    try:
        if event.get("isBase64Encoded"):
            raw = base64.b64decode(raw)
        data = json.loads(raw)
    except ValueError:
        return respond(400, {"message": "Body must be valid JSON"})

    name = data.get("name") if isinstance(data, dict) else None
    if not isinstance(name, str) or not name.strip():
        return respond(400, {"message": "'name' must be a non-empty string"})

    item = {"id": str(uuid.uuid4()), "name": name}
    table.put_item(Item=item)
    return respond(201, item)


def list_items(event):
    return respond(200, {"items": table.scan(Limit=100)["Items"]})


def get_item(event):
    item = table.get_item(Key={"id": event["pathParameters"]["id"]}).get("Item")
    return respond(200, item) if item else respond(404, {"message": "Item not found"})


def delete_item(event):
    deleted = table.delete_item(
        Key={"id": event["pathParameters"]["id"]}, ReturnValues="ALL_OLD"
    ).get("Attributes")
    return respond(204) if deleted else respond(404, {"message": "Item not found"})


ROUTES = {
    "POST /items": create_item,
    "GET /items": list_items,
    "GET /items/{id}": get_item,
    "DELETE /items/{id}": delete_item,
}


def handler(event, context):
    route = ROUTES.get(event["routeKey"])
    return route(event) if route else respond(404, {"message": "Not found"})
