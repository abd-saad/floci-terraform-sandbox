#!/usr/bin/env bash
# End-to-end test of the three-tier app: page, API and database.
set -euo pipefail

cd "$(dirname "$0")/.."

if ! url=$(terraform -chdir=terraform/environments/dev/app output -raw app_url 2>/dev/null) || [[ $url != http* ]]; then
  echo "No app_url output. Run: mise run apply app" >&2
  exit 1
fi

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
expect '.id == $id and .name == "smoke test"' --arg id "$id"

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

echo "All smoke tests passed"
