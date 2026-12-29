#!/usr/bin/env bash
# Package the unsigned iOS release build for CI artifacts and document signing.
# Usage: packaging/ios/package_ios.sh <release-version>
# Output: dist/ios/exam-trainer-<release-version>-ios-unsigned.zip
# The artifact is an unsigned build for inspection/archival only. It is not
# installable on a device and is not App Store/TestFlight ready. See
# docs/RELEASE_CHECKLIST.md for Apple signing and export requirements.
set -euo pipefail

VERSION="${1:?usage: package_ios.sh <release-version>}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
APP="${APP:-$ROOT/build/ios/iphoneos/Runner.app}"
OUT="${OUT:-$ROOT/dist/ios}"
ZIP="$OUT/exam-trainer-${VERSION}-ios-unsigned.zip"

if [ ! -d "$APP" ]; then
  echo "iOS app bundle not found at $APP" >&2
  exit 1
fi
if [ ! -f "$APP/Info.plist" ]; then
  echo "iOS Info.plist missing from $APP" >&2
  exit 1
fi

mkdir -p "$OUT"
rm -f "$ZIP"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"
unzip -l "$ZIP" | grep -q 'Runner.app/Frameworks/App.framework/flutter_assets/assets/licenses/pdfium/LICENSE.pdfium-binaries.txt'
echo "Packaged unsigned iOS build: $ZIP"
echo "NOT App Store/TestFlight ready: requires an Apple Developer certificate, provisioning profile, signed archive/IPA and App Store Connect upload."
