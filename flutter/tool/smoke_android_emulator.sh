#!/usr/bin/env bash
# Run the Android emulator smoke test while the emulator from
# ReactiveCircus/android-emulator-runner is booted.
# Usage (from repository root): bash flutter/tool/smoke_android_emulator.sh
# Expects android-artifact/ to contain the downloaded app-release.apk and
# ANDROID_SERIAL (set by the emulator action) or one adb device.
set -euo pipefail

APK="$(find android-artifact -name 'app-release.apk' -type f | head -1)"
if [ -z "$APK" ]; then
  echo "Android release APK not found under android-artifact" >&2
  exit 1
fi
APK="$PWD/$APK"
SERIAL="${ANDROID_SERIAL:-}"
if [ -z "$SERIAL" ]; then
  SERIAL="$(adb devices | awk 'NR>1 && $2=="device" {print $1; exit}')"
fi
if [ -z "$SERIAL" ]; then
  echo "No running Android emulator found" >&2
  exit 1
fi
echo "Emulator serial: $SERIAL"
cd flutter

echo '=== Integration workflow: Home -> Settings ==='
flutter test integration_test/app_test.dart -d "$SERIAL"

echo '=== Install and launch release APK ==='
adb -s "$SERIAL" uninstall com.examtrainer.examtrainer >/dev/null 2>&1 || true
adb -s "$SERIAL" install "$APK"
adb -s "$SERIAL" logcat -c
adb -s "$SERIAL" shell am start -W -n com.examtrainer.examtrainer/.MainActivity
sleep 10
PID="$(adb -s "$SERIAL" shell pidof com.examtrainer.examtrainer | tr -d '\r')"
if [ -z "$PID" ]; then
  echo "Release APK is not running after launch" >&2
  exit 1
fi
ACTIVITY="$RUNNER_TEMP/activity.txt"
adb -s "$SERIAL" shell dumpsys activity activities > "$ACTIVITY"
grep -E 'mResumedActivity|topResumedActivity' "$ACTIVITY" | grep -q 'com.examtrainer.examtrainer'
if adb -s "$SERIAL" logcat -d -t 300 | grep -q 'FATAL EXCEPTION'; then
  adb -s "$SERIAL" logcat -d -t 300
  echo "Fatal exception in Android log after release launch" >&2
  exit 1
fi
echo "Android emulator smoke passed: debug integration workflow and release APK launch (PID $PID)."
