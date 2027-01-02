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
START_OUT="$(adb -s "$SERIAL" shell am start -n com.examtrainer.examtrainer/.MainActivity 2>&1 || true)"
echo "$START_OUT"
PID=""
for _ in $(seq 1 30); do
  PID="$(adb -s "$SERIAL" shell pidof com.examtrainer.examtrainer 2>/dev/null | tr -d '\r' || true)"
  if [ -n "$PID" ]; then break; fi
  sleep 1
done
if [ -z "$PID" ]; then
  LOGCAT="$RUNNER_TEMP/android_launch_logcat.txt"
  DIAG="$RUNNER_TEMP/android_launch_diag.txt"
  adb -s "$SERIAL" logcat -d -t 3000 > "$LOGCAT" 2>&1 || true
  {
    echo "=== am start ==="; echo "$START_OUT"
    echo "=== exit-info ==="; adb -s "$SERIAL" shell dumpsys activity exit-info com.examtrainer.examtrainer 2>&1 || true
    echo "=== crash buffer ==="; adb -s "$SERIAL" logcat -d -b crash -t 300 2>&1 || true
    echo "=== logcat filter ==="; grep -Ei 'examtrainer|ActivityTaskManager|ActivityManager|AndroidRuntime|FATAL|flutter|superwall|Fatal signal' "$LOGCAT" | tail -n 100 || true
  } > "$DIAG" 2>&1
  cat "$DIAG"
  python3 - "$DIAG" <<'PY'
import sys, urllib.parse
msg = open(sys.argv[1], errors='replace').read()[:2000]
print('::error title=Android emulator smoke::Release APK is not running 30 s after launch: ' + urllib.parse.quote(msg, safe=' '))
PY
  exit 1
fi
ACTIVITY="$RUNNER_TEMP/activity.txt"
adb -s "$SERIAL" shell dumpsys activity activities > "$ACTIVITY"
RESUMED_OUT="$(grep -E 'ResumedActivity' "$ACTIVITY" || true)"
if ! printf '%s\n' "$RESUMED_OUT" | grep -q 'com.examtrainer.examtrainer'; then
  echo "$START_OUT"
  echo "$RESUMED_OUT"
  adb -s "$SERIAL" logcat -d -b crash -t 200 || true
  echo "::error title=Android emulator smoke::Release APK is not the resumed activity: $(printf '%s | %s' "$START_OUT" "$RESUMED_OUT" | tr '\n' ' ' | cut -c1-1400)"
  exit 1
fi
if adb -s "$SERIAL" logcat -d -t 300 | grep -q 'FATAL EXCEPTION'; then
  adb -s "$SERIAL" logcat -d -t 300
  echo "::error title=Android emulator smoke::Fatal exception after release APK launch"
  exit 1
fi
echo "Android release APK launch smoke passed (PID $PID)."

echo '=== Integration workflow: Home -> Settings ==='
# Stop the release process before the test runner installs and starts the debug app.
adb -s "$SERIAL" shell am force-stop com.examtrainer.examtrainer >/dev/null 2>&1 || true
TEST_PASSED=0
INTEGRATION_LOG=""
for ATTEMPT in 1 2 3; do
  INTEGRATION_LOG="$RUNNER_TEMP/android_integration_attempt${ATTEMPT}.log"
  echo "=== Android integration attempt $ATTEMPT ==="
  if flutter test integration_test/app_test.dart -d "$SERIAL" >"$INTEGRATION_LOG" 2>&1; then
    cat "$INTEGRATION_LOG"
    TEST_PASSED=1
    break
  fi
  cat "$INTEGRATION_LOG"
  echo "Android integration attempt $ATTEMPT failed."
  # An ADB or emulator hiccup can fail the tool before any test runs; stop
  # leftovers and try again with the already installed test app.
  adb -s "$SERIAL" shell am force-stop com.examtrainer.examtrainer >/dev/null 2>&1 || true
  sleep 5
done
if [ "$TEST_PASSED" -ne 1 ]; then
  python3 - "$INTEGRATION_LOG" <<'PY'
import sys, urllib.parse
text = open(sys.argv[1], errors='replace').read()
lines = [l.strip() for l in text.splitlines() if l.strip()]
msg = ' | '.join(lines[-24:])
msg = urllib.parse.quote(msg[:1800], safe=' ')
print('::error title=Android emulator smoke::Home -> Settings integration test failed after 3 attempts: ' + msg)
PY
  exit 1
fi
echo "Android emulator smoke passed: release APK launch and debug integration workflow."
