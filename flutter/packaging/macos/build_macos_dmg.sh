#!/usr/bin/env bash
# Build and verify the macOS disk image from the Flutter release app bundle.
# Usage: packaging/macos/build_macos_dmg.sh <release-version>
# Output: dist/macos/exam-trainer-<release-version>-macos-<arch>.dmg
# The architecture suffix is detected from the main binary (universal, x64 or
# arm64) and every Mach-O in the bundle is checked before packaging. The token
# lets the update checker offer only a compatible installer.
#
# Optional signed/notarized release flow:
#   MACOS_SIGN_IDENTITY="Developer ID Application: ..." (required with MACOS_REQUIRE_SIGNING=1)
#   MACOS_NOTARIZE=1 plus MACOS_NOTARY_KEY_PATH, MACOS_NOTARY_KEY_ID, MACOS_NOTARY_ISSUER_ID
set -euo pipefail

VERSION="${1:?usage: build_macos_dmg.sh <release-version>}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
APP="${APP:-$ROOT/build/macos/Build/Products/Release/Exam Trainer.app}"
OUT="${OUT:-$ROOT/dist/macos}"
MAIN_BIN="$APP/Contents/MacOS/Exam Trainer"
SIGN_IDENTITY="${MACOS_SIGN_IDENTITY:-}"
REQUIRE_SIGNING="${MACOS_REQUIRE_SIGNING:-0}"
NOTARIZE="${MACOS_NOTARIZE:-0}"

if [ ! -d "$APP" ]; then
  echo "macOS app bundle not found at $APP" >&2
  exit 1
fi
if [ ! -f "$MAIN_BIN" ]; then
  echo "macOS app executable not found at $MAIN_BIN" >&2
  exit 1
fi
if ! command -v lipo >/dev/null 2>&1; then
  echo "lipo is required to verify macOS architectures" >&2
  exit 1
fi
MAIN_ARCHS="$(lipo -archs "$MAIN_BIN")"
if printf ' %s ' "$MAIN_ARCHS" | grep -q ' x86_64 ' && printf ' %s ' "$MAIN_ARCHS" | grep -q ' arm64 '; then
  ARCH_TOKEN="universal"
elif printf ' %s ' "$MAIN_ARCHS" | grep -q ' x86_64 '; then
  ARCH_TOKEN="x64"
elif printf ' %s ' "$MAIN_ARCHS" | grep -q ' arm64 '; then
  ARCH_TOKEN="arm64"
else
  echo "Unsupported macOS architectures from lipo: $MAIN_ARCHS" >&2
  exit 1
fi
bash "$ROOT/tool/verify_macos_archs.sh" "$APP" "$ARCH_TOKEN"
DMG="$OUT/exam-trainer-${VERSION}-macos-${ARCH_TOKEN}.dmg"
if [ "$REQUIRE_SIGNING" = "1" ] && [ -z "$SIGN_IDENTITY" ]; then
  echo "MACOS_REQUIRE_SIGNING=1 but MACOS_SIGN_IDENTITY is not set." >&2
  exit 1
fi
if [ -n "$SIGN_IDENTITY" ]; then
  bash "$ROOT/packaging/macos/sign_macos_app.sh" "$APP" "$SIGN_IDENTITY" "$ROOT/macos/Runner/Release.entitlements"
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

if [ -n "$SIGN_IDENTITY" ]; then
  codesign --force --timestamp --sign "$SIGN_IDENTITY" "$DMG"
  codesign --verify --verbose=2 "$DMG"
fi

if [ "$NOTARIZE" = "1" ]; then
  if [ -z "$SIGN_IDENTITY" ]; then
    echo "MACOS_NOTARIZE=1 requires a signed app (MACOS_SIGN_IDENTITY)." >&2
    exit 1
  fi
  : "${MACOS_NOTARY_KEY_PATH:?MACOS_NOTARY_KEY_PATH is required for notarization}"
  : "${MACOS_NOTARY_KEY_ID:?MACOS_NOTARY_KEY_ID is required for notarization}"
  : "${MACOS_NOTARY_ISSUER_ID:?MACOS_NOTARY_ISSUER_ID is required for notarization}"
  if [ ! -f "$MACOS_NOTARY_KEY_PATH" ]; then
    echo "Notary API key not found at $MACOS_NOTARY_KEY_PATH" >&2
    exit 1
  fi
  xcrun notarytool submit "$DMG" \
    --key "$MACOS_NOTARY_KEY_PATH" \
    --key-id "$MACOS_NOTARY_KEY_ID" \
    --issuer "$MACOS_NOTARY_ISSUER_ID" \
    --wait
  xcrun stapler staple "$DMG"
  xcrun stapler validate "$DMG"
fi

# Mount read-only and verify the app bundle inside the DMG.
hdiutil attach "$DMG" -nobrowse -readonly -mountpoint "$MOUNT" -quiet
test -d "$MOUNT/Exam Trainer.app"
test -L "$MOUNT/Applications"
if [ -n "$SIGN_IDENTITY" ]; then
  codesign --verify --deep --strict --verbose=2 "$MOUNT/Exam Trainer.app"
fi
if [ "$NOTARIZE" = "1" ]; then
  spctl --assess --type execute --verbose=4 "$MOUNT/Exam Trainer.app"
fi
if [ -f "$ROOT/tool/verify_platform_artifacts.py" ] && command -v python3 >/dev/null 2>&1; then
  python3 "$ROOT/tool/verify_platform_artifacts.py" --platform macos --path "$MOUNT/Exam Trainer.app"
  python3 "$ROOT/tool/verify_pdfium_notices.py" --macos-app "$MOUNT/Exam Trainer.app"
fi
hdiutil detach "$MOUNT" -quiet
echo "Built and verified $DMG"
