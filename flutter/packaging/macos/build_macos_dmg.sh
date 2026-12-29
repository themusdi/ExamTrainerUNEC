#!/usr/bin/env bash
# Build and verify the macOS disk image from the Flutter release app bundle.
# Usage: packaging/macos/build_macos_dmg.sh <release-version>
# Output: dist/macos/exam-trainer-<release-version>-macos.dmg
set -euo pipefail

VERSION="${1:?usage: build_macos_dmg.sh <release-version>}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
APP="${APP:-$ROOT/build/macos/Build/Products/Release/Exam Trainer.app}"
OUT="${OUT:-$ROOT/dist/macos}"
DMG="$OUT/exam-trainer-${VERSION}-macos.dmg"

if [ ! -d "$APP" ]; then
  echo "macOS app bundle not found at $APP" >&2
  exit 1
fi

mkdir -p "$OUT"
WORK="$(mktemp -d)"
MOUNT="$WORK/mount"
mkdir -p "$MOUNT"
cleanup() {
  if [ -d "$MOUNT" ] && mount | grep -Fq "on $MOUNT "; then
    hdiutil detach "$MOUNT" -quiet -force || true
  fi
  rm -rf "$WORK"
}
trap cleanup EXIT

STAGE="$WORK/stage"
mkdir -p "$STAGE"
# ditto preserves bundle symlinks, permissions, signatures and resource forks.
ditto "$APP" "$STAGE/Exam Trainer.app"
ln -s /Applications "$STAGE/Applications"

rm -f "$DMG"
hdiutil create \
  -volname "Exam Trainer" \
  -srcfolder "$STAGE" \
  -fs HFS+ \
  -format UDZO \
  -ov \
  "$DMG"
hdiutil verify "$DMG"

# Mount read-only and verify the app bundle inside the DMG.
hdiutil attach "$DMG" -nobrowse -readonly -mountpoint "$MOUNT" -quiet
test -d "$MOUNT/Exam Trainer.app"
test -L "$MOUNT/Applications"
if [ -f "$ROOT/tool/verify_platform_artifacts.py" ] && command -v python3 >/dev/null 2>&1; then
  python3 "$ROOT/tool/verify_platform_artifacts.py" --platform macos --path "$MOUNT/Exam Trainer.app"
  python3 "$ROOT/tool/verify_pdfium_notices.py" --macos-app "$MOUNT/Exam Trainer.app"
fi
hdiutil detach "$MOUNT" -quiet
echo "Built and verified $DMG"
