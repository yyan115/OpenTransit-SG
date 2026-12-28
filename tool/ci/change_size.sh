#!/usr/bin/env bash
# A change stays small enough to review and says what it does.
# Arguments are the base, the head, the title and the description.
set -euo pipefail
limit=400
title_limit=72
branch_limit=4

lines=$(git diff --numstat "$1...$2" -- . ':(exclude)pubspec.lock' |
  awk '$1 != "-" { total += $1 + $2 } END { print total + 0 }')
echo "$lines changed lines, the limit is $limit"
test "$lines" -le "$limit"

echo "The title has ${#3} characters, the limit is $title_limit"
test "${#3}" -le "$title_limit"
if [ -z "$4" ]; then
  echo 'Describe the change.' >&2
  exit 1
fi

# Main and at most three branches of work, apart from those that propose new versions.
branches=$(git ls-remote --heads origin | grep -vc 'refs/heads/dependabot/' || true)
echo "$branches branches, the limit is $branch_limit"
test "$branches" -le "$branch_limit"
