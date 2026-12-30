#!/usr/bin/env bash
# Build a signed, export-ready iOS IPA (TestFlight/App Store preparation).
# Usage: IOS_TEAM_ID=... IOS_PROFILE_NAME=... packaging/ios/build_ios_ipa.sh <release-version>
# Requires a distribution certificate and provisioning profile installed by CI.
# Env: IOS_BUNDLE_ID (default com.examtrainer.examtrainer),
#      IOS_EXPORT_METHOD (default app-store-connect), IOS_SIGN_IDENTITY (default "Apple Distribution").
set -euo pipefail

VERSION="${1:?usage: build_ios_ipa.sh <release-version>}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUT="${OUT:-$ROOT/dist/ios}"
IPA="$OUT/exam-trainer-${VERSION}-ios.ipa"
TEAM_ID="${IOS_TEAM_ID:?IOS_TEAM_ID is required}"
PROFILE_NAME="${IOS_PROFILE_NAME:?IOS_PROFILE_NAME is required}"
BUNDLE_ID="${IOS_BUNDLE_ID:-com.examtrainer.examtrainer}"
EXPORT_METHOD="${IOS_EXPORT_METHOD:-app-store-connect}"
SIGN_IDENTITY="${IOS_SIGN_IDENTITY:-Apple Distribution}"

cd "$ROOT"
flutter build ios --release --config-only

WORK="$(mktemp -d)"
cleanup() { rm -rf "$WORK"; }
trap cleanup EXIT
ARCHIVE="$WORK/Runner.xcarchive"
EXPORT_DIR="$WORK/export"
PLIST="$WORK/ExportOptions.plist"

cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>${EXPORT_METHOD}</string>
  <key>destination</key><string>export</string>
  <key>teamID</key><string>${TEAM_ID}</string>
  <key>signingStyle</key><string>manual</string>
  <key>signingCertificate</key><string>${SIGN_IDENTITY}</string>
  <key>provisioningProfiles</key>
  <dict><key>${BUNDLE_ID}</key><string>${PROFILE_NAME}</string></dict>
  <key>uploadSymbols</key><true/>
  <key>compileBitcode</key><false/>
  <key>manageAppVersionAndBuildNumber</key><false/>
</dict>
</plist>
EOF

xcodebuild \
  -workspace ios/Runner.xcworkspace \
  -scheme Runner \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE" \
  CODE_SIGN_STYLE=Manual \
  DEVELOPMENT_TEAM="$TEAM_ID" \
  CODE_SIGN_IDENTITY="$SIGN_IDENTITY" \
  "CODE_SIGN_IDENTITY[sdk=iphoneos*]=$SIGN_IDENTITY" \
  PROVISIONING_PROFILE_SPECIFIER="$PROFILE_NAME" \
  archive

xcodebuild \
  -exportArchive \
  -archivePath "$ARCHIVE" \
  -exportOptionsPlist "$PLIST" \
  -exportPath "$EXPORT_DIR"

BUILT_IPA="$(find "$EXPORT_DIR" -maxdepth 1 -name '*.ipa' -type f | head -1)"
if [ -z "$BUILT_IPA" ]; then
  echo "No IPA was exported from the archive." >&2
  exit 1
fi

mkdir -p "$OUT"
rm -f "$IPA"
cp "$BUILT_IPA" "$IPA"

UNPACK="$WORK/unpack"
mkdir -p "$UNPACK"
unzip -q "$IPA" -d "$UNPACK"
APP="$UNPACK/Payload/Runner.app"
test -d "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"
test -f "$APP/embedded.mobileprovision"
security cms -D -i "$APP/embedded.mobileprovision" > "$WORK/embedded.plist"
EMBEDDED_TEAM="$(plutil -extract TeamIdentifier.0 raw "$WORK/embedded.plist")"
[ "$EMBEDDED_TEAM" = "$TEAM_ID" ] || { echo "Embedded profile team mismatch" >&2; exit 1; }
if [[ "$EXPORT_METHOD" == app-store* ]]; then
  if plutil -extract Entitlements.get-task-allow raw "$WORK/embedded.plist" 2>/dev/null | grep -qi true; then
    echo "App Store export must not carry a development (get-task-allow) profile." >&2
    exit 1
  fi
fi
codesign -d --entitlements :- "$APP" > "$WORK/entitlements.plist" 2>/dev/null || true
if [ -s "$WORK/entitlements.plist" ] && ! grep -q "$TEAM_ID" "$WORK/entitlements.plist"; then
  echo "Signed entitlements do not belong to team $TEAM_ID" >&2
  exit 1
fi

echo "Built and verified signed iOS IPA: $IPA"
echo "Upload to TestFlight/App Store Connect with Xcode Organizer or Transporter using the owner's Apple account."
