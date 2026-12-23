#!/usr/bin/env bash
# Removes network interfaces left behind by ECS tasks. Run by `mise run up`.
#
# floci forgets its tasks when it stops, but saves their network interfaces. If it is
# killed before cleaning up, the leftovers block deleting security groups and subnets.
# While floci is stopped no task exists, so every saved ECS interface is a leftover.
set -euo pipefail

cd "$(dirname "$0")/.."

file=data/ec2-network-interfaces.json
[[ -f $file ]] || exit 0

# floci keeps this data in memory, so only edit the file while it is stopped.
running=$(docker compose ps --quiet --status running floci)
[[ -z $running ]] || exit 0

is_leftover='(.value.description // "") | startswith("ECS task ")'
count=$(jq "[to_entries[] | select($is_leftover)] | length" "$file")
((count > 0)) || exit 0

tmp=$(mktemp "$file.XXXXXX")
trap 'rm -f "$tmp"' EXIT
jq "with_entries(select($is_leftover | not))" "$file" >"$tmp"
chmod 644 "$tmp"
mv "$tmp" "$file"

echo "Removed $count leftover ECS network interface(s)"
