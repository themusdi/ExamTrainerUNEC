#!/usr/bin/env bash
# Launch a packaged Linux build under Xvfb, check first-launch database creation,
# and stop it. This is a launch smoke test, not a full GUI test suite.
# Usage: tool/smoke_linux_package.sh <path-to-exam_trainer-or-AppRun>
set -euo pipefail

ENTRY="$(readlink -f "${1:?usage: smoke_linux_package.sh <entry-point>}")"
if [ ! -x "$ENTRY" ]; then
  echo "entry point is not executable: $ENTRY" >&2
  exit 1
fi
if ! command -v xvfb-run >/dev/null 2>&1; then
  echo "xvfb-run is required for the Linux launch smoke test" >&2
  exit 1
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
export XDG_DATA_HOME="$WORK/data"
mkdir -p "$XDG_DATA_HOME"
export LIBGL_ALWAYS_SOFTWARE=true
export GDK_BACKEND=x11

xvfb-run -a -s "-screen 0 1280x800x24" sh -c '
  set -u
  "$1" >"$2/app.log" 2>&1 &
  pid=$!
  ok=0
  i=0
  while [ "$i" -lt 30 ]; do
    if [ -f "$XDG_DATA_HOME/ExamTrainer/exam_trainer.db" ]; then ok=1; break; fi
    if ! kill -0 "$pid" 2>/dev/null; then break; fi
    sleep 1
    i=$((i + 1))
  done
  if [ "$ok" != 1 ]; then
    echo "Exam Trainer did not create its database under Xvfb" >&2
    kill "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
    cat "$2/app.log" >&2 || true
    exit 1
  fi
  sleep 1
  kill "$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
  echo "Launch smoke passed: database created at $XDG_DATA_HOME/ExamTrainer/exam_trainer.db"
' sh "$ENTRY" "$WORK"
