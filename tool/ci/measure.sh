#!/usr/bin/env bash
# Measures the start and the memory of the release app on the running emulator and fails above a limit.
set -euo pipefail
package=io.github.yyan115.opentransitsg
apk=build/app/outputs/flutter-apk/app-x86_64-release.apk
starts=5

limit() {
  python3 -I -c 'import json,sys; print(json.load(open("tool/limits.json"))[sys.argv[1]])' "$1"
}

flutter build apk --release --split-per-abi --dart-define=DEMO=true
adb install -r "$apk" > /dev/null

times=()
for _ in $(seq "$starts"); do
  adb shell am force-stop "$package"
  times+=("$(adb shell am start -W -n "$package/.MainActivity" | awk '/TotalTime/ { print $2 }' | tr -d '\r')")
done
# The middle value, so that one slow start of the emulator does not decide.
start=$(printf '%s\n' "${times[@]}" | sort -n | sed -n "$(((starts + 1) / 2))p")
sleep 10
memory=$(adb shell dumpsys meminfo "$package" | awk '/TOTAL PSS:/ { print $3; exit }' | tr -d '\r')

echo "start ${start} ms of ${times[*]}, limit $(limit startMillis)"
echo "memory ${memory} KB, limit $(limit memoryKb)"
test "$start" -le "$(limit startMillis)"
test "$memory" -le "$(limit memoryKb)"
