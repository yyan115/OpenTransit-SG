#!/usr/bin/env bash
# Puts the pinned Flutter into the folder of the first argument and fetches the locked libraries.
set -euo pipefail
dir=$1
version=3.50.4
commit=fd84ba6db81a704a5cc59ea539c3ecc244c930b3

if [ ! -x "$dir/bin/flutter" ]; then
  git init -q "$dir"
  git -C "$dir" remote add origin https://github.com/flutter/flutter.git
  git -C "$dir" fetch -q --depth 1 origin "$commit"
  git -C "$dir" checkout -q FETCH_HEAD
  git -C "$dir" tag "$version"
fi
test "$(git -C "$dir" rev-parse HEAD)" = "$commit"
echo "$dir/bin" >> "$GITHUB_PATH"
"$dir/bin/flutter" --suppress-analytics config --no-analytics > /dev/null
"$dir/bin/flutter" --suppress-analytics pub get --enforce-lockfile
