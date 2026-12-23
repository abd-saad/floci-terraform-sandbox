"""Worker: takes jobs from the SQS queue and marks their items as ready."""

import json
import os
import signal
import sys
import time
import uuid

import boto3
import psycopg
from botocore.config import Config

QUEUE_URL = os.environ["QUEUE_URL"]
POLL_SECONDS = 20
RETRY_SECONDS = 5

# Region, credentials and endpoint come from the environment. A read has to be allowed to
# take longer than a poll.
sqs = boto3.client(
    "sqs",
    config=Config(
        connect_timeout=2,
        read_timeout=POLL_SECONDS + 5,
        retries={"mode": "standard", "total_max_attempts": 2},
    ),
)


def connect():
    # Host, user, password and database come from the PG* environment variables.
    return psycopg.connect(connect_timeout=5)


def wait_for_database():
    # Without this, a short outage would use up every try of a job that is fine.
    while True:
        try:
            connect().close()
            return
        except psycopg.OperationalError as error:
            print(f"Database not ready: {error}")
            time.sleep(RETRY_SECONDS)


def receive_job():
    response = sqs.receive_message(
        QueueUrl=QUEUE_URL,
        MaxNumberOfMessages=1,
        WaitTimeSeconds=POLL_SECONDS,
        MessageSystemAttributeNames=["ApproximateReceiveCount"],
    )
    messages = response.get("Messages", [])
    return messages[0] if messages else None


def mark_ready(item_id):
    with connect() as db:
        updated = db.execute(
            "UPDATE items SET status = 'ready' WHERE id = %s", (item_id,)
        ).rowcount
    return updated == 1


def process(job):
    item_id = uuid.UUID(json.loads(job["Body"])["item_id"])

    if mark_ready(item_id):
        print(f"Item {item_id} is ready")
    elif int(job["Attributes"]["ApproximateReceiveCount"]) == 1:
        # The API sends the job just before it saves the item, so try once more.
        raise LookupError(f"item {item_id} doesn't exist yet")
    else:
        print(f"Item {item_id} was deleted, nothing to do")

    sqs.delete_message(QueueUrl=QUEUE_URL, ReceiptHandle=job["ReceiptHandle"])


def handle(job):
    try:
        process(job)
    except Exception as error:
        print(f"Job {job['MessageId']} failed: {error!r}")
        try:
            # SQS counts the tries and moves the job to the dead-letter queue after the last.
            sqs.change_message_visibility(
                QueueUrl=QUEUE_URL,
                ReceiptHandle=job["ReceiptHandle"],
                VisibilityTimeout=RETRY_SECONDS,
            )
        except Exception as error:
            # The job comes back anyway, when the queue's own timeout ends.
            print(f"Could not reschedule job {job['MessageId']}: {error!r}")


def main():
    # SIGTERM ends a wait at once. During a job it is held back until the job is done.
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    print("Waiting for jobs")

    while True:
        wait_for_database()
        try:
            job = receive_job()
        except Exception as error:
            print(f"Could not read the queue: {error!r}")
            time.sleep(RETRY_SECONDS)
            continue

        if job:
            signal.pthread_sigmask(signal.SIG_BLOCK, {signal.SIGTERM})
            handle(job)
            signal.pthread_sigmask(signal.SIG_UNBLOCK, {signal.SIGTERM})


if __name__ == "__main__":
    main()
