#!/usr/bin/env bash
# Mount a macOS DMG, copy the app to an Applications-style folder, launch the
# copied app and confirm that it stays running. This is an install/launch smoke
# test under the CI GUI login session, not a full manual GUI review.
# Usage: tool/smoke_macos_dmg.sh <path-to-dmg>
set -euo pipefail

DMG="$(readlink -f "${1:?usage: smoke_macos_dmg.sh <dmg>}")"
if [ ! -f "$DMG" ]; then
  echo "DMG not found: $DMG" >&2
  exit 1
fi

WORK="$(mktemp -d)"
MOUNT="$WORK/mount"
INSTALL="$WORK/Applications"
mkdir -p "$MOUNT" "$INSTALL"
cleanup() {
  if [ -d "${APP:-}" ]; then
    pkill -f "$APP/Contents/MacOS/Exam Trainer" 2>/dev/null || true
  fi
  if [ -d "$MOUNT" ] && mount | grep -Fq "on $MOUNT "; then
    hdiutil detach "$MOUNT" -quiet -force || true
  fi
  rm -rf "$WORK"
}
trap cleanup EXIT

hdiutil attach "$DMG" -nobrowse -readonly -mountpoint "$MOUNT" -quiet
test -d "$MOUNT/Exam Trainer.app"
test -L "$MOUNT/Applications"

# Copy out of the read-only image like a user dragging the app to Applications.
ditto "$MOUNT/Exam Trainer.app" "$INSTALL/Exam Trainer.app"
hdiutil detach "$MOUNT" -quiet
APP="$INSTALL/Exam Trainer.app"
BIN="$APP/Contents/MacOS/Exam Trainer"
if [ ! -x "$BIN" ]; then
  echo "Installed app executable not found: $BIN" >&2
  exit 1
fi

"$BIN" >"$WORK/app.log" 2>&1 &
PID=$!
sleep 8
if ! kill -0 "$PID" 2>/dev/null; then
  echo "FAIL: installed app exited during launch smoke" >&2
  cat "$WORK/app.log" >&2 || true
  log show --last 30s --style compact --predicate 'process == "Exam Trainer"' 2>/dev/null | tail -40 >&2 || true
  exit 1
fi
echo "Launch smoke passed: installed app stayed running (PID $PID)"
kill "$PID" 2>/dev/null || true
wait "$PID" 2>/dev/null || true
