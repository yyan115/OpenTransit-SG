#!/usr/bin/env bash
# Runs the end to end tests on the running emulator, which must have no Google Play services.
set -euo pipefail
package=io.github.yyan115.opentransitsg
attempts=900

packages=$(adb shell pm list packages)
if [[ $packages == *com.google.android.gms* || $packages == *com.android.vending* ]]; then
  echo 'The emulator image has Google Play. Use a default image.' >&2
  exit 1
fi

# The tests install the app, so the permissions are granted as soon as it is there.
grant() {
  for _ in $(seq "$attempts"); do
    if adb shell pm path "$package" > /dev/null 2>&1; then
      for name in ACCESS_FINE_LOCATION ACCESS_COARSE_LOCATION POST_NOTIFICATIONS; do
        adb shell pm grant "$package" "android.permission.$name" > /dev/null 2>&1 || true
      done
    fi
    sleep 1
  done
}
grant &
granter=$!
trap 'kill "$granter" 2> /dev/null || true' EXIT

dart run tool/check.dart device
