#!/usr/bin/env bash
# End-to-end test of the app: page, API, database, job queue, worker, alerts and
# file storage.
# It takes one to three minutes, because the alarm is only checked once a minute.
set -euo pipefail

cd "$(dirname "$0")/.."

# output <name>; prints an output of the app stack
output() {
  local value
  # Without any state, Terraform prints a warning in a box instead of failing.
  if ! value=$(terraform -chdir=terraform/app output -no-color -raw "$1" 2>/dev/null) || [[ -z $value || $value == *$'\n'* ]]; then
    echo "No $1 output. Run: mise run apply app" >&2
    return 1
  fi
  echo "$value"
}

url=$(output app_url)
queue_url=$(output queue_url)
dead_letter_queue_url=$(output dead_letter_queue_url)
alerts_queue_url=$(output alerts_queue_url)
alarm_name=$(output dead_letter_alarm_name)
certificate_arn=$(output certificate_arn)

id=""
files=""
cleanup() {
  if [[ -n $id ]]; then
    curl -s -m 30 --cacert "$files/ca.pem" -o /dev/null -X DELETE "$url/items/$id" || true
  fi
  if [[ -n $files ]]; then rm -rf "$files"; fi
}
trap cleanup EXIT
files=$(mktemp -d)

# request <expected status> <method> <path> [body]; leaves the response in $body
request() {
  local expected=$1 method=$2 path=$3 response status
  local args=(-sS -m 30 --cacert "$files/ca.pem" -w $'\n%{http_code}' -X "$method" -H 'Content-Type: application/json')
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

# transfer <expected status> <description> <link> [curl args...]; uses a link to S3
transfer() {
  local expected=$1 description=$2 link=$3 status
  shift 3
  status=$(curl -sS -m 30 -o "$files/response" -w '%{http_code}' "$@" "$link")
  if [[ ! $status =~ ^($expected)$ ]]; then
    echo "FAIL $description: expected $expected, got $status: $(LC_ALL=C tr -cd '[:print:]' <"$files/response" | head -c 500)" >&2
    exit 1
  fi
  echo "ok   $description -> $status"
}

# aws_api <service> <action> <parameters as JSON> [JSON version]; leaves the response in $body
aws_api() {
  # The queue addresses are http://<host>:<port>/<account>/<name>. Only containers can
  # resolve that host, but floci listens on the same port of this machine.
  if ! body=$(curl -sS -m 30 --fail-with-body --connect-to "::127.0.0.1:" \
    --aws-sigv4 "aws:amz:us-east-1:$1" --user test:test \
    -H "Content-Type: application/x-amz-json-${4:-1.0}" -H "X-Amz-Target: $2" \
    --data "$3" "${queue_url%/*/*}/"); then
    echo "FAIL $2: $body" >&2
    exit 1
  fi
}
sqs() { aws_api sqs "AmazonSQS.$1" "$2"; }

alarm_state() {
  aws_api monitoring GraniteServiceVersion20100801.DescribeAlarms \
    "$(jq -n --arg name "$alarm_name" '{AlarmNames: [$name]}')"
  state=$(jq -r '.MetricAlarms[0].StateValue' <<<"$body")
}

# receive <queue address>; prints the parameters for reading a queue. Reading hides messages
# for a while, so each read returns others, until all were seen.
receive() {
  jq -n --arg url "$1" '{QueueUrl: $url, MaxNumberOfMessages: 10, VisibilityTimeout: 5, WaitTimeSeconds: 2}'
}

# floci signs the certificate itself, so curl has to be told to trust its authority.
aws_api acm CertificateManager.GetCertificate \
  "$(jq -n --arg arn "$certificate_arn" '{CertificateArn: $arn}')" 1.1
jq -r '.CertificateChain' <<<"$body" >"$files/ca.pem"

request 200 GET /
if [[ $body != *"<html"* ]]; then
  echo "FAIL / did not return the web page" >&2
  exit 1
fi

# Plain HTTP only sends browsers on to HTTPS.
http_port=$(output http_port)
redirect=$(curl -sS -m 30 -o /dev/null -w '%{http_code} %{redirect_url}' "http://localhost:$http_port/items?a=b")
if [[ $redirect != "302 $url/items?a=b" ]]; then
  echo "FAIL HTTP should redirect to HTTPS, but got: $redirect" >&2
  exit 1
fi
echo "ok   HTTP redirects to HTTPS"

request 201 POST /items '{"name":"smoke test"}'
id=$(jq -r '.id // empty' <<<"$body")
expect '.name == "smoke test" and .attachment == null and (.id | length > 0)'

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

# One file per item, sent straight to S3 and back. The name needs careful encoding.
name='smoke "tést".bin'
head -c 2000 /dev/urandom >"$files/sent"
upload=$(jq -n --arg name "$name" '{name: $name, size: 2000}')
attachment="/items/$id/attachment"

request 404 GET "$attachment"
request 400 POST "$attachment" "$(jq '.size = 0' <<<"$upload")"
request 400 POST "$attachment" "$(jq '.size = 10 * 1024 * 1024 + 1' <<<"$upload")"
request 200 POST "$attachment" "$upload"
upload_url=$(jq -r '.upload_url' <<<"$body")
request 409 PUT "$attachment" "$upload"

transfer 200 "upload the file" "$upload_url" --upload-file "$files/sent"
request 200 PUT "$attachment" "$upload"
# shellcheck disable=SC2016 # $name is a jq variable
expect '.attachment == $name' --arg name "$name"

request 200 GET "$attachment"
download_url=$(jq -r '.download_url' <<<"$body")
transfer 200 "download the file" "$download_url" --dump-header "$files/headers"
if ! cmp "$files/sent" "$files/response"; then
  echo "FAIL the downloaded file is not the one that was uploaded" >&2
  exit 1
fi
if ! grep -qiF "content-disposition: attachment; filename*=UTF-8''smoke%20%22t%C3%A9st%22.bin" "$files/headers"; then
  echo "FAIL the download does not have the file's name: $(cat "$files/headers")" >&2
  exit 1
fi

request 204 DELETE "/items/$id"
deleted=$id
id=""

# S3 answers 403 or 404 for a missing file, depending on the permissions of the signer.
transfer "403|404" "download the deleted file" "$download_url"

# An upload that ends after the item was deleted must not leave its file behind.
transfer 200 "upload to the deleted item" "$upload_url" --upload-file "$files/sent"
request 404 PUT "/items/$deleted/attachment" "$upload"
transfer "403|404" "download the late file" "$download_url"

request 404 GET "/items/$deleted"
request 404 DELETE "/items/$deleted"
request 404 GET /items/not-a-uuid
request 400 POST /items '{"name":""}'
request 400 POST /items '["not an object"]'
request 400 POST /items 'not json'
request 400 POST /items "$(jq -n '{name: ("x" * 256)}')"
request 413 POST /items "$(jq -n '{name: ("x" * 70000)}')"

job="smoke test: not a job"

# Deletes this test's broken jobs from the dead-letter queue, and no others. Leaves their IDs
# in $taken.
take_broken_jobs() {
  local messages message
  taken=""
  sqs ReceiveMessage "$(receive "$dead_letter_queue_url")"
  messages=$(jq -c --arg job "$job" '.Messages[]? | select(.Body == $job)' <<<"$body")
  while IFS= read -r message; do
    if [[ -z $message ]]; then continue; fi
    taken+="$(jq -r '.MessageId' <<<"$message") "
    sqs DeleteMessage "$(jq --arg url "$dead_letter_queue_url" \
      '{QueueUrl: $url, ReceiptHandle}' <<<"$message")"
  done <<<"$messages"
}

# A run that was stopped halfway leaves its job behind, which would keep the alarm on.
take_broken_jobs

# The alarm only sends an alert when it goes off, so it has to be quiet first. It can still be
# on from an earlier run.
deadline=$((SECONDS + 150))
alarm_state
while [[ $state == ALARM ]]; do
  if ((SECONDS >= deadline)); then
    echo "FAIL the alarm $alarm_name stays on. Look at the jobs on the dead-letter queue" >&2
    exit 1
  fi
  sleep 5
  alarm_state
done

# A job that can't be done has to end up on the dead-letter queue, and raise an alert.
started=$(date -u +%Y-%m-%dT%H:%M:%S)
sqs SendMessage "$(jq -n --arg url "$queue_url" --arg job "$job" '{QueueUrl: $url, MessageBody: $job}')"
message_id=$(jq -r '.MessageId' <<<"$body")

# Look for the alert first. Reading the dead-letter queue would hide the job from the alarm.
deadline=$((SECONDS + 150))
alert=""
while [[ -z $alert ]]; do
  if ((SECONDS >= deadline)); then
    echo "FAIL no alert after 150 seconds" >&2
    exit 1
  fi
  sqs ReceiveMessage "$(receive "$alerts_queue_url")"
  alert=$(jq -r --arg name "$alarm_name" --arg started "$started" '
    first(.Messages[]? | . as $message | .Body | fromjson?
      | select(.AlarmName == $name and .NewStateValue == "ALARM" and .StateChangeTime >= $started)
      | $message.ReceiptHandle) // empty' <<<"$body")
done
sqs DeleteMessage "$(jq -n --arg url "$alerts_queue_url" --arg handle "$alert" \
  '{QueueUrl: $url, ReceiptHandle: $handle}')"
echo "ok   the broken job raised an alert"

deadline=$((SECONDS + 60))
found=""
while [[ -z $found ]]; do
  if ((SECONDS >= deadline)); then
    echo "FAIL the broken job is not on the dead-letter queue after 60 seconds" >&2
    exit 1
  fi
  take_broken_jobs
  if [[ $taken == *"$message_id"* ]]; then found=yes; fi
done
echo "ok   the broken job reached the dead-letter queue"

echo "All smoke tests passed"
