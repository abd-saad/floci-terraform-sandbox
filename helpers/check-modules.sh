#!/usr/bin/env bash
# Fails if a module block uses a module from outside this repo. Its source must be a
# relative path. Provider sources aren't in module blocks, so they don't count.
set -euo pipefail

cd "$(dirname "$0")/.."

find terraform -name .terraform -prune -o \
  \( -name '*.tf' -o -name '*.tftest.hcl' \) -exec awk '
  function report(message) {
    print FILENAME ":" start ": " message
    failed = 1
  }

  FNR == 1 { depth = 0 }
  /^[ \t]*(#|\/\/)/ { next }

  # Start of a block: keep what follows the brace, in case it is all on one line.
  depth == 0 && /^[ \t]*module([ \t]+[^={]*)?[ \t]*[{]/ {
    start = FNR
    depth = 1
    found = 0
    sub(/^[^{]*[{]/, "")
  }

  depth > 0 {
    # Depth 1 is the module block itself, not an object inside it.
    if (depth == 1 && /^[ \t]*source[ \t]*=/) {
      found = 1
      if ($0 !~ /^[ \t]*source[ \t]*=[ \t]*"\.\.?\//)
        report("module source must start with ./ or ../")
    }
    depth += gsub(/[{]/, "") - gsub(/[}]/, "")
    if (depth <= 0 && !found) report("module has no source")
  }

  END { exit failed }
' {} + >&2
