#!/usr/bin/env bash
# Verify that every Mach-O binary in a macOS app bundle has the expected slices.
# Usage: tool/verify_macos_archs.sh <path-to-app> [universal|x64|arm64]
#   universal: every Mach-O must contain x86_64 and arm64
#   x64:       every Mach-O must contain x86_64
#   arm64:     every Mach-O must contain arm64
set -euo pipefail

APP="$(readlink -f "${1:?usage: verify_macos_archs.sh <app> [universal|x64|arm64]}")"
TOKEN="${2:-universal}"
case "$TOKEN" in
  universal) REQUIRED=(x86_64 arm64) ;;
  x64) REQUIRED=(x86_64) ;;
  arm64) REQUIRED=(arm64) ;;
  *)
    echo "Unknown architecture token: $TOKEN" >&2
    exit 1
    ;;
esac

if [ ! -d "$APP" ]; then
  echo "macOS app bundle not found: $APP" >&2
  exit 1
fi
if ! command -v lipo >/dev/null 2>&1; then
  echo "lipo is required to verify macOS architectures" >&2
  exit 1
fi

COUNT=0
FAILED=0
while IFS= read -r -d '' FILE; do
  KIND="$(file -b "$FILE" 2>/dev/null || true)"
  case "$KIND" in
    *Mach-O*) ;;
    *) continue ;;
  esac
  ARCHS="$(lipo -archs "$FILE" 2>/dev/null || true)"
  if [ -z "$ARCHS" ]; then
    echo "FAIL: cannot read architectures: $FILE" >&2
    FAILED=1
    continue
  fi
  COUNT=$((COUNT + 1))
  for ARCH in "${REQUIRED[@]}"; do
    if ! printf ' %s ' "$ARCHS" | grep -q " $ARCH "; then
      echo "FAIL: $FILE has [$ARCHS], missing $ARCH" >&2
      FAILED=1
    fi
  done
done < <(find "$APP/Contents/MacOS" "$APP/Contents/Frameworks" -type f -print0)

if [ "$COUNT" -eq 0 ]; then
  echo "FAIL: no Mach-O binaries found under $APP" >&2
  exit 1
fi
if [ "$FAILED" -ne 0 ]; then
  echo "macOS architecture verification failed for token: $TOKEN" >&2
  exit 1
fi

MAIN="$APP/Contents/MacOS/Exam Trainer"
if [ -f "$MAIN" ]; then
  echo "OK macOS architecture '$TOKEN': main binary has [$(lipo -archs "$MAIN")]; checked $COUNT Mach-O files"
else
  echo "OK macOS architecture '$TOKEN': checked $COUNT Mach-O files"
fi
