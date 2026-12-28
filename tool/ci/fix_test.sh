#!/usr/bin/env bash
# The tests of a fix must fail on the code that it repairs. The argument is the base.
set -euo pipefail
base=$1
mapfile -t tests < <(git diff --name-only --diff-filter=AM "$base...HEAD" -- 'test/*_test.dart')
if [ "${#tests[@]}" -eq 0 ]; then
  echo 'A fix brings a test.' >&2
  exit 1
fi
git checkout "$base" -- lib
log=$(mktemp)
if flutter test "${tests[@]}" > "$log" 2>&1; then
  echo 'The tests pass without the fix.' >&2
  exit 1
fi
if grep -q 'Compilation failed' "$log"; then
  cat "$log"
  echo 'The tests do not compile without the fix.' >&2
  exit 1
fi
