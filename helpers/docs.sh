#!/usr/bin/env bash
# Writes the tables of requirements, inputs and outputs in the README.md of every stack
# and module. With --check, only reports READMEs that need it and changes nothing.
set -euo pipefail

cd "$(dirname "$0")/.."

check=false
if [[ ${1:-} == --check ]]; then check=true; fi

failed=0
fail() {
  echo "$1" >&2
  failed=1
}

while IFS= read -r file; do
  dir=${file%/*}
  readme=$dir/README.md

  # Without these checks, terraform-docs would add the tables to a README without markers,
  # or create a README that has nothing but tables.
  if [[ ! -f $readme ]]; then
    fail "$readme is missing. Write it, with the two TF_DOCS markers, then run: mise run docs"
  elif [[ $(grep -oE '^<!-- (BEGIN|END)_TF_DOCS -->$' "$readme") != \
    $'<!-- BEGIN_TF_DOCS -->\n<!-- END_TF_DOCS -->' ]]; then
    fail "$readme needs the lines <!-- BEGIN_TF_DOCS --> and <!-- END_TF_DOCS -->, once each and in this order. Add them, then run: mise run docs"
  elif $check; then
    terraform-docs --config "$PWD/.terraform-docs.yml" --output-check "$dir" >/dev/null ||
      fail "$readme is out of date. Run: mise run docs"
  else
    terraform-docs --config "$PWD/.terraform-docs.yml" "$dir" || failed=1
  fi
done < <(find terraform -name .terraform -prune -o -name versions.tf -print | sort)

exit "$failed"
