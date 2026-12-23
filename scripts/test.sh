#!/usr/bin/env bash
# Validates every stack and runs its tests, all at once. AWS is mocked, so this needs
# neither floci nor Docker.
set -euo pipefail

cd "$(dirname "$0")/../terraform"

test_stack() {
  terraform -chdir="$1" init -backend=false -input=false >/dev/null &&
    terraform -chdir="$1" validate &&
    if [[ -d $1/tests ]]; then terraform -chdir="$1" test; fi
}

logs=$(mktemp -d)
trap 'rm -rf "$logs"' EXIT

stacks=()
pids=()
for file in */provider.tf; do
  stack=${file%/*}
  test_stack "$stack" >"$logs/$stack" 2>&1 &
  stacks+=("$stack")
  pids+=($!)
done

failed=0
for i in "${!stacks[@]}"; do
  result=ok
  wait "${pids[$i]}" || { result=FAILED failed=1; }
  echo "== ${stacks[$i]}: $result"
  cat "$logs/${stacks[$i]}"
done
exit "$failed"
