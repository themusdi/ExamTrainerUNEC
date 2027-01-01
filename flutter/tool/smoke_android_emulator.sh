#!/usr/bin/env bash
# Run the Android emulator smoke test while the emulator from
# ReactiveCircus/android-emulator-runner is booted.
# Usage (from repository root): bash flutter/tool/smoke_android_emulator.sh
# Expects android-artifact/ to contain the downloaded app-release.apk and
# ANDROID_SERIAL (set by the emulator action) or one adb device.
set -Eeuo pipefail
trap 'rc=$?; echo "::error title=Android emulator smoke::Command failed at line $LINENO with exit code $rc"; exit $rc' ERR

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

echo '=== Install and launch release APK ==='
adb -s "$SERIAL" uninstall com.examtrainer.examtrainer >/dev/null 2>&1 || true
adb -s "$SERIAL" install "$APK"
adb -s "$SERIAL" logcat -c
adb -s "$SERIAL" shell am start -W -n com.examtrainer.examtrainer/.MainActivity
sleep 10
PID="$(adb -s "$SERIAL" shell pidof com.examtrainer.examtrainer | tr -d '\r')"
if [ -z "$PID" ]; then
  echo "::error title=Android emulator smoke::Release APK is not running after launch"
  exit 1
fi
ACTIVITY="$RUNNER_TEMP/activity.txt"
adb -s "$SERIAL" shell dumpsys activity activities > "$ACTIVITY"
if ! grep -E 'mResumedActivity|topResumedActivity' "$ACTIVITY" | grep -q 'com.examtrainer.examtrainer'; then
  echo "::error title=Android emulator smoke::Release APK is not the resumed activity"
  exit 1
fi
if adb -s "$SERIAL" logcat -d -t 300 | grep -q 'FATAL EXCEPTION'; then
  adb -s "$SERIAL" logcat -d -t 300
  echo "::error title=Android emulator smoke::Fatal exception after release APK launch"
  exit 1
fi
echo "Android release APK launch smoke passed (PID $PID)."

echo '=== Integration workflow: Home -> Settings ==='
INTEGRATION_LOG="$RUNNER_TEMP/android_integration.log"
if ! flutter test integration_test/app_test.dart -d "$SERIAL" >"$INTEGRATION_LOG" 2>&1; then
  cat "$INTEGRATION_LOG"
  python3 - "$INTEGRATION_LOG" <<'PY'
import sys, urllib.parse
text = open(sys.argv[1], errors='replace').read()
lines = [l.strip() for l in text.splitlines() if l.strip()]
keys = ('EXCEPTION', 'Exception', 'Expected:', 'Actual:', 'Which:', 'timed out', 'Timeout', 'Test failed', 'Error', 'pumpAndSettle', 'RenderFlex', 'overflow', 'assertion')
hits = [l for l in lines if any(k in l for k in keys)]
msg = ' | '.join(hits[:18]) if hits else ' | '.join(lines[-18:])
msg = urllib.parse.quote(msg[:1800], safe=' ')
print('::error title=Android emulator smoke::Home -> Settings integration test failed: ' + msg)
PY
  exit 1
fi
echo "Android emulator smoke passed: release APK launch and debug integration workflow."
