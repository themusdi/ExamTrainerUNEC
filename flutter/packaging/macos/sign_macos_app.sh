#!/usr/bin/env bash
# Code-sign a macOS Flutter app bundle with Developer ID + Hardened Runtime.
# Usage: packaging/macos/sign_macos_app.sh <app> <identity> <entitlements>
set -euo pipefail

APP="${1:?usage: sign_macos_app.sh <app> <identity> <entitlements>}"
IDENTITY="${2:?identity required}"
ENTITLEMENTS="${3:?entitlements required}"

if [ ! -d "$APP" ]; then
  echo "App bundle not found: $APP" >&2
  exit 1
fi
if [ ! -f "$ENTITLEMENTS" ]; then
  echo "Entitlements not found: $ENTITLEMENTS" >&2
  exit 1
fi
if ! security find-identity -v -p codesigning | grep -Fq "$IDENTITY"; then
  echo "Code-signing identity not found in keychain: $IDENTITY" >&2
  exit 1
fi

sign_item() {
  codesign --force --options runtime --timestamp --sign "$IDENTITY" "$1"
}

# Sign nested code first, deepest paths first. Symlinks are skipped because
# their targets are signed separately.
if [ -d "$APP/Contents/Frameworks" ]; then
  while IFS= read -r item; do
    [ -z "$item" ] && continue
    sign_item "$item"
  done < <(find "$APP/Contents/Frameworks" -type f -name '*.dylib' -print | awk '{print length, $0}' | sort -rn | cut -d' ' -f2-)
  while IFS= read -r item; do
    [ -z "$item" ] && continue
    sign_item "$item"
  done < <(find "$APP/Contents/Frameworks" -type d -name '*.framework' -print | awk '{print length, $0}' | sort -rn | cut -d' ' -f2-)
fi

# Main executable/app last, with Hardened Runtime and least-privilege entitlements.
codesign --force --options runtime --timestamp --entitlements "$ENTITLEMENTS" --sign "$IDENTITY" "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"
echo "Signed and verified: $APP"
