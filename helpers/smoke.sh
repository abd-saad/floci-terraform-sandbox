#!/usr/bin/env bash
# End-to-end test of the app: page, API, database, job queue and worker.
set -euo pipefail

cd "$(dirname "$0")/.."

# output <name>; prints an address from the app stack
output() {
  local value
  if ! value=$(terraform -chdir=terraform/app output -raw "$1" 2>/dev/null) || [[ $value != http* ]]; then
    echo "No $1 output. Run: mise run apply app" >&2
    return 1
  fi
  echo "$value"
}

url=$(output app_url)
queue_url=$(output queue_url)
dead_letter_queue_url=$(output dead_letter_queue_url)

id=""
cleanup() {
  if [[ -n $id ]]; then
    curl -s -m 30 -o /dev/null -X DELETE "$url/items/$id" || true
  fi
}
trap cleanup EXIT

# request <expected status> <method> <path> [body]; leaves the response in $body
request() {
  local expected=$1 method=$2 path=$3 response status
  local args=(-sS -m 30 -w $'\n%{http_code}' -X "$method" -H 'Content-Type: application/json')
  if (($# > 3)); then args+=(--data "$4"); fi

  response=$(curl "${args[@]}" "$url$path")
  status=${response##*$'\n'}
  body=${response%$'\n'*}

  if [[ $status != "$expected" ]]; then
    echo "FAIL $method $path: expected $expected, got $status: $body" >&2
    exit 1
  fi
  echo "ok   $method $path -> $status"
}

# expect <jq filter> [jq args...]; checks $body
expect() {
  if ! jq -e "$@" >/dev/null <<<"$body"; then
    echo "FAIL response did not match '$1': $body" >&2
    exit 1
  fi
}

# sqs <action> <parameters as JSON>; leaves the response in $body
sqs() {
  # The queue addresses are http://<host>:<port>/<account>/<name>. Only containers can
  # resolve that host, but floci listens on the same port of this machine.
  if ! body=$(curl -sS -m 30 --fail-with-body --connect-to "::127.0.0.1:" \
    --aws-sigv4 "aws:amz:us-east-1:sqs" --user test:test \
    -H 'Content-Type: application/x-amz-json-1.0' -H "X-Amz-Target: AmazonSQS.$1" \
    --data "$2" "${queue_url%/*/*}/"); then
    echo "FAIL SQS $1: $body" >&2
    exit 1
  fi
}

request 200 GET /
if [[ $body != *"<html"* ]]; then
  echo "FAIL / did not return the web page" >&2
  exit 1
fi

request 201 POST /items '{"name":"smoke test"}'
id=$(jq -r '.id // empty' <<<"$body")
expect '.name == "smoke test" and (.id | length > 0)'

request 200 GET "/items/$id"
# shellcheck disable=SC2016 # $id is a jq variable
expect '.id == $id and .name == "smoke test" and (.status | IN("pending", "ready"))' --arg id "$id"

# The worker has to finish the item.
deadline=$((SECONDS + 30))
until jq -e '.status == "ready"' >/dev/null <<<"$body"; do
  if ((SECONDS >= deadline)); then
    echo "FAIL item is not ready after 30 seconds: $body" >&2
    exit 1
  fi
  sleep 1
  request 200 GET "/items/$id" >/dev/null
done
echo "ok   the worker made the item ready"

request 200 GET /items
# shellcheck disable=SC2016 # $id is a jq variable
expect 'any(.items[]; .id == $id)' --arg id "$id"

request 204 DELETE "/items/$id"
deleted=$id
id=""

request 404 GET "/items/$deleted"
request 404 DELETE "/items/$deleted"
request 404 GET /items/not-a-uuid
request 400 POST /items '{"name":""}'
request 400 POST /items '["not an object"]'
request 400 POST /items 'not json'

# A job that can't be done has to end up on the dead-letter queue.
job="smoke test: not a job"
sqs SendMessage "$(jq -n --arg url "$queue_url" --arg job "$job" '{QueueUrl: $url, MessageBody: $job}')"
message_id=$(jq -r '.MessageId' <<<"$body")

# Reading hides messages for a while, so each read returns others, until all were seen.
receive=$(jq -n --arg url "$dead_letter_queue_url" \
  '{QueueUrl: $url, MaxNumberOfMessages: 10, VisibilityTimeout: 5, WaitTimeSeconds: 2}')
deadline=$((SECONDS + 60))
found=""
while [[ -z $found ]]; do
  if ((SECONDS >= deadline)); then
    echo "FAIL the broken job is not on the dead-letter queue after 60 seconds" >&2
    exit 1
  fi
  sqs ReceiveMessage "$receive"

  # Delete only this test's messages, including any that a failed run left behind.
  messages=$(jq -c --arg job "$job" '.Messages[]? | select(.Body == $job)' <<<"$body")
  while IFS= read -r message; do
    if [[ -z $message ]]; then continue; fi
    if [[ $(jq -r '.MessageId' <<<"$message") == "$message_id" ]]; then found=yes; fi
    sqs DeleteMessage "$(jq --arg url "$dead_letter_queue_url" \
      '{QueueUrl: $url, ReceiptHandle}' <<<"$message")"
  done <<<"$messages"
done
echo "ok   the broken job reached the dead-letter queue"

echo "All smoke tests passed"
