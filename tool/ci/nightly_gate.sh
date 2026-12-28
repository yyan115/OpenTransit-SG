#!/usr/bin/env bash
# A failed nightly run stops every merge except its repair. The argument is the title of the change.
set -euo pipefail
result=$(gh run list --workflow nightly.yml --branch main --status completed --limit 1 \
  --json conclusion --jq '.[0].conclusion // "none"')
echo "last nightly run is $result"
if [ "$result" = failure ] && [[ $1 != *'(nightly repair)'* ]]; then
  exit 1
fi
