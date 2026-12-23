#!/usr/bin/env bash
# Validates every stack and module, and runs their tests. AWS is mocked, so this needs
# neither floci nor Docker.
set -euo pipefail

cd "$(dirname "$0")/../terraform"

# Download each provider once and share it. The second setting allows that for modules,
# which have no committed lock file.
export TF_PLUGIN_CACHE_DIR=${TF_PLUGIN_CACHE_DIR:-$HOME/.terraform.d/plugin-cache}
export TF_PLUGIN_CACHE_MAY_BREAK_DEPENDENCY_LOCK_FILE=true
mkdir -p "$TF_PLUGIN_CACHE_DIR"

logs=$(mktemp -d)
trap 'rm -rf "$logs"' EXIT

test_dir() {
  terraform -chdir="$1" validate &&
    if [[ -d $1/tests ]]; then terraform -chdir="$1" test; fi
}

dirs=()
while IFS= read -r file; do
  dirs+=("${file%/*}")
done < <(find . -name .terraform -prune -o -name versions.tf -print | sort)

# One at a time, because the shared provider folder doesn't support parallel downloads.
for dir in "${dirs[@]}"; do
  terraform -chdir="$dir" init -backend=false -input=false >/dev/null
done

pids=()
for i in "${!dirs[@]}"; do
  test_dir "${dirs[$i]}" >"$logs/$i" 2>&1 &
  pids+=($!)
done

failed=0
for i in "${!dirs[@]}"; do
  result=ok
  wait "${pids[$i]}" || { result=FAILED failed=1; }
  echo "== ${dirs[$i]#./}: $result"
  cat "$logs/$i"
done
exit "$failed"
