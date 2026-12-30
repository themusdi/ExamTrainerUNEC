# Production Signing Requirements - Exam Trainer 3.0.0

Phase 0 signing-readiness audit. Audit date: 2026-12-30. This document defines what the
owner must prepare before production signing starts. It does not generate keys, request
credentials, change code, change signing identities, or publish a stable release.

## 1. Audit baseline

- Repository: `themusdi/ExamTrainerUNEC`.
- Branch audited: `main` at commit `df61e8155c4e1c09103dedd1deda8fa9d310ef43`.
- Local audit checkout has the same tree as `main`; no application files were changed.
- Current release: `v3.0.0-rc1`, release ID `502450679`, prerelease `true`, draft `false`.
- Tag target: `5da950d18cf561cdcff88530af1914d6220ee7cd`.
- No stable `v3.0.0` release exists.
- Current release assets (7): Windows installer, Linux AppImage, Linux `.deb`, macOS DMG,
  Android APK, unsigned iOS zip, and `SHA256SUMS.txt`.
- GitHub API reports 0 repository secrets. No branch protection data or rulesets were
  returned. Assume `main`, release branches, and tags are unprotected until configured.

### Current version and identity metadata

| Item | Current value | Source |
|---|---|---|
| Product version | `3.0.0` | `flutter/pubspec.yaml`, `flutter/lib/core/config.dart` |
| Build number | `2` (`3.0.0+2`) | `flutter/pubspec.yaml` |
| Android application ID / namespace | `com.examtrainer.examtrainer` | `flutter/android/app/build.gradle.kts` |
| Android version | `versionName 3.0.0`, `versionCode 2` | Derived from `flutter.versionName` / `flutter.versionCode` |
| Android minimum SDK | 24 | `flutter/android/app/build.gradle.kts`, docs |
| iOS bundle ID | `com.examtrainer.examtrainer` | `flutter/ios/Runner.xcodeproj/project.pbxproj` |
| iOS version / build | `3.0.0` / `2` | `Info.plist` + Flutter build settings |
| iOS deployment target | 15.0 | `project.pbxproj` |
| macOS bundle ID | `com.examtrainer.examtrainer` | `flutter/macos/Runner/Configs/AppInfo.xcconfig` |
| macOS app name / version / build | `Exam Trainer.app`, `3.0.0` / `2` | `Info.plist`, Flutter generated xcconfig |
| macOS deployment target | 12.0 | `project.pbxproj` |
| Windows executable | `exam_trainer.exe` | `flutter/windows/runner/Runner.rc` |
| Windows installer AppId | `{8D6B3C8E-5F4A-4B9D-9C2E-3F7A1B6C4D21}` | `flutter/packaging/windows/exam-trainer.iss` |
| Windows installer version metadata | `3.0.0.0` / `3.0.0` | `exam-trainer.iss` |
| Windows publisher metadata | `Exam Trainer` | `exam-trainer.iss`, `Runner.rc` |
| Linux package | `exam-trainer`, `amd64`, version `3.0.0-rc1` (Debian `3.0.0~rc1`) | `flutter/packaging/linux/build_linux_packages.sh` |

**Stable build-number action:** `3.0.0+2` is the same build number as `v3.0.0-rc1`.
Android `versionCode` and Apple `CFBundleVersion` must increase before a stable build is
uploaded or distributed as an update. Do not publish a stable build with build number 2.

## 2. Current signing state

| Platform | Current state | Production ready |
|---|---|---|
| Windows | Inno Setup installer is unsigned. No `SignTool` or certificate in the repository. | No |
| macOS | App is ad-hoc signed (`CODE_SIGN_IDENTITY = "-"`). Hardened Runtime is not enabled. DMG is not signed or notarized. | No |
| Android | Workflow supports four repository secrets, but none are configured. CI creates an ephemeral test key in `$RUNNER_TEMP`; APK is test-signed. | No |
| iOS | Build uses `--no-codesign` and is packaged as `ios-unsigned.zip`. No certificate, profile, archive export, or App Store validation. | No |
| Linux | AppImage and `.deb` are unsigned. `SHA256SUMS.txt` exists, but there is no GPG signature and no provenance attestation. | No |

Existing security documentation is limited to short sections in `docs/DEVELOPMENT.md`,
`docs/KNOWN_LIMITATIONS.md`, `docs/INSTALL.md`, and the README. There is no dedicated
signing/secret-handling policy, no `SECURITY.md`, and no backup or rotation procedure.
`.gitignore` ignores `*.jks`, `*.keystore`, `*.p12`, `*.pfx`, `key.properties`, and `.env`
files. It does not ignore `.mobileprovision`, `.cer`, `.p8`, `.pem`, `.gpg`, or `.asc`.

## 3. Platform-specific requirements

### 3.1 Windows

#### Certificate type

- Publicly trusted **Authenticode code-signing certificate**: OV or EV, issued to the
  publisher legal name. The certificate subject should match the installer publisher
  (`Exam Trainer` or the owner's registered legal name).
- The private key must be generated and held in hardware or a cloud signing service in
  line with current CA/Browser Forum requirements. Prefer a cloud signing service or a
  hardware token/HSM. Do not plan to store an exportable private key in the repository or
  plain GitHub secret unless the CA explicitly permits it.
- EV certificates give immediate SmartScreen reputation; OV certificates build reputation
  over time. SmartScreen reputation cannot be guaranteed by the repository.

#### Exact signing targets

Required:

1. `exam_trainer.exe` (Flutter Windows runner, embedded in the installer).
2. `exam-trainer-<version>-windows-x64-setup.exe` (the Inno Setup installer).
3. `unins000.exe` (the generated uninstaller, verified after installation).

Recommended policy for shipped binaries:

- Sign all first-party `.exe` and `.dll` files in `build/windows/x64/runner/Release/`
  before packaging.
- Decide whether to countersign third-party binaries (`pdfium.dll`,
  `pdfrx_pdfium_gate.dll`, `sqlite3.dll`, `flutter_windows.dll`, plugin DLLs). Check
  upstream licences and existing vendor signatures first. Do not overwrite a valid vendor
  signature without a documented decision.
- The installed tree must be verified after installation, not only the installer.

The current Inno Setup script has no `SignTool` directive and no explicit
`SignedUninstaller=yes`. Both are required in the stable packaging path.

#### Installer signing procedure

1. Sign `exam_trainer.exe` (and chosen DLLs) in the release bundle.
2. Build the installer with Inno Setup 6 (`ISCC.exe`).
3. Sign the installer with `signtool` using SHA-256 digest and RFC 3161 timestamping.
4. Configure Inno Setup to sign the uninstaller (`SignedUninstaller=yes`) and verify
   `unins000.exe` after a silent install. Do not place a certificate password in the
   committed `.iss` file; supply credentials through the protected CI environment or
   temporary certificate store.
5. Verify signatures on the installer, installed `exam_trainer.exe`, and uninstaller.
6. Signing must finish before `SHA256SUMS.txt` is generated and before any release upload.

Example signing options (use a certificate store, hardware token, or cloud signing tool
in place of file paths where required by the CA):

```powershell
signtool sign /fd SHA256 /tr $env:WINDOWS_TIMESTAMP_URL /td SHA256 `
  /sha1 $env:WINDOWS_CODESIGN_CERT_SHA1_THUMBPRINT `
  /d "Exam Trainer" <file.exe>
```

#### Timestamping requirements

- Use an RFC 3161 timestamp authority over HTTPS (for example the CA's timestamp URL or
  Microsoft's Authenticode timestamp service).
- Use SHA-256 for both file digest and timestamp digest (`/fd SHA256 /td SHA256`).
- Do not use SHA-1 or legacy non-RFC3161 `/t` timestamping.
- Timestamp every signed target. A missing timestamp makes the signature expire with the
  certificate and is not acceptable for release artifacts.

#### Verification commands

```powershell
signtool verify /pa /all /v .\exam-trainer-3.0.0-rc1-windows-x64-setup.exe
signtool verify /pa /all /v .\exam_trainer.exe
signtool verify /pa /all /v "$env:LOCALAPPDATA\Programs\Exam Trainer\unins000.exe"
Get-AuthenticodeSignature .\exam-trainer-3.0.0-rc1-windows-x64-setup.exe |
  Format-List Status, StatusMessage, SignerCertificate, TimeStamperCertificate
```

Expected: `Status` is `Valid`, signer subject matches the owner's certificate, and
`TimeStamperCertificate` is present. Also test on a clean Windows 10/11 x64 machine with
SmartScreen enabled. Verify the Windows VC++ runtime requirement separately; the current
installer does not bundle the redistributable.

### 3.2 macOS

#### Developer ID requirements

- Paid Apple Developer Program membership and team access.
- **Developer ID Application** certificate for direct distribution outside the Mac App
  Store. A Developer ID Installer certificate is not needed unless a `.pkg` is introduced;
  the current artifact is a `.dmg`.
- Exact bundle identifier: `com.examtrainer.examtrainer`.
- Set the team ID (`DEVELOPMENT_TEAM`) and use the Developer ID Application identity for
  Release builds instead of the current ad-hoc `CODE_SIGN_IDENTITY = "-"`.
- The existing Release project does not enable Hardened Runtime and has no Developer Team.

#### Hardened Runtime and entitlements

- Enable Hardened Runtime for the app and all embedded code (`ENABLE_HARDENED_RUNTIME=YES`
  in Xcode, and `--options runtime` when signing with `codesign`).
- Current Release entitlements (`flutter/macos/Runner/Release.entitlements`):
  - `com.apple.security.app-sandbox = true`
  - `com.apple.security.files.user-selected.read-write = true`
- Do not add `com.apple.security.get-task-allow` to Release.
- Do not use `com.apple.security.cs.disable-library-validation` as a workaround. Sign all
  embedded frameworks, dylibs, and helpers with the same team identity instead.
- `DebugProfile.entitlements` contains `allow-jit` and `network.server` for debug/profile;
  those must not leak into Release.
- **Data-path check before signing:** with App Sandbox enabled, macOS can redirect
  `HOME`/Application Support into the app container. Verify whether the actual path is
  `~/Library/Application Support/ExamTrainer` or the sandbox container path
  (`~/Library/Containers/com.examtrainer.examtrainer/Data/...`) on a real Mac. Do not
  silently change data locations or remove the sandbox in the signing phase; record the
  expected path and migration impact first.

#### App signing, DMG signing, notarization, and stapling

Sign inside-out, with a secure timestamp on every signature:

1. Sign all nested frameworks, dylibs, and helper executables with Developer ID
   Application, Hardened Runtime, and timestamp. Include Flutter frameworks, PDFium,
   SQLite, and the PDFium gate.
2. Sign `Exam Trainer.app` with the Release entitlements and Developer ID Application.
3. Create a zip of the signed app with `ditto -c -k --keepParent` and submit it to
   `notarytool`; staple the app ticket with `stapler`.
4. Build the DMG from the stapled app (`flutter/packaging/macos/build_macos_dmg.sh`).
5. Sign the DMG with Developer ID Application and timestamp.
6. Submit the DMG to `notarytool`; staple the DMG ticket with `stapler`.
7. Verify both the app and DMG before upload. Keep `v3.0.0-rc1` and its tag unchanged;
   this procedure applies to the future stable build.

Example commands (placeholders only; credentials stay in a temporary keychain or CI
environment):

```bash
codesign --force --options runtime --timestamp \
  --sign "$APPLE_DEVELOPER_ID_APPLICATION_IDENTITY" \
  --entitlements flutter/macos/Runner/Release.entitlements "Exam Trainer.app"
codesign --verify --deep --strict --verbose=4 "Exam Trainer.app"
codesign -dv --verbose=4 "Exam Trainer.app"

ditto -c -k --keepParent "Exam Trainer.app" build/ExamTrainer-app.zip
xcrun notarytool submit build/ExamTrainer-app.zip \
  --key "$APPLE_API_KEY_PATH" --key-id "$APPLE_API_KEY_ID" --issuer "$APPLE_API_ISSUER_ID" --wait
xcrun stapler staple "Exam Trainer.app"
xcrun stapler validate "Exam Trainer.app"

codesign --force --sign "$APPLE_DEVELOPER_ID_APPLICATION_IDENTITY" --timestamp \
  dist/macos/exam-trainer-3.0.0-rc1-macos.dmg
codesign --verify --verbose=4 dist/macos/exam-trainer-3.0.0-rc1-macos.dmg
xcrun notarytool submit dist/macos/exam-trainer-3.0.0-rc1-macos.dmg \
  --key "$APPLE_API_KEY_PATH" --key-id "$APPLE_API_KEY_ID" --issuer "$APPLE_API_ISSUER_ID" --wait
xcrun stapler staple dist/macos/exam-trainer-3.0.0-rc1-macos.dmg
xcrun stapler validate dist/macos/exam-trainer-3.0.0-rc1-macos.dmg
```

Signing nested code explicitly is preferred to `codesign --deep` for signing. If the
macOS packaging script creates the DMG before stapling, reorder it so the stapled app is
inside the DMG, then sign, notarize, and staple the DMG.

#### Gatekeeper verification

```bash
spctl --assess --type execute --verbose=4 "/Applications/Exam Trainer.app"
spctl --assess --type open --context context:primary-signature --verbose=4 \
  exam-trainer-3.0.0-rc1-macos.dmg
xcrun stapler validate "/Applications/Exam Trainer.app"
xcrun stapler validate exam-trainer-3.0.0-rc1-macos.dmg
```

Expected result: accepted, with source `Notarized Developer ID`. Test on a clean Mac after
downloading through a browser so the quarantine attribute is applied. **Do not disable
Gatekeeper, do not remove the quarantine attribute as a fix, and do not instruct users to
bypass security prompts.** The current unsigned DMG cannot pass these checks.

#### Current gaps and owner actions

- Acquire Apple Developer Program membership and create a Developer ID Application
  certificate; export a password-protected `.p12` for CI or use a secure keychain workflow.
- Create an App Store Connect team API key (Issuer ID, Key ID, `.p8`) or use an Apple ID
  with an app-specific password for `notarytool`.
- Add `DEVELOPMENT_TEAM`, Hardened Runtime, manual/appropriate signing settings, and the
  signing/notarization/stapling steps to the packaging path (future phase, not now).
- Verify the App Sandbox data path and the first-launch delay on a real Mac before stable
  release. See section 6.
- Keep the notarization keychain and certificate temporary in CI; delete both at job end.

### 3.3 Android

#### Required keystore format

- Java KeyStore (JKS) or PKCS#12 (`.jks`/`.keystore`). Prefer PKCS#12 for new keys.
- RSA key, at least 2048 bits (3072 recommended), key validity through at least
  2033-10-22; prefer 25 years or 10,000 days.
- One dedicated upload/release alias. Do not use the debug key or the ephemeral CI key.
- The Gradle build already accepts either `flutter/android/key.properties` or environment
  variables, and `REQUIRE_RELEASE_SIGNING=1` makes a missing keystore fail the build.
- Never commit the keystore, `key.properties`, or passwords. `.gitignore` already covers
  `*.jks`, `*.keystore`, `*.p12`, and `key.properties`.

#### Required alias and workflow variables

Repository secrets used by the current workflow (names must remain exact):

| Name | Expected format |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | Base64 of the complete JKS/PKCS#12 file, single line, no Markdown |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore password |
| `ANDROID_KEY_ALIAS` | Exact alias name inside the keystore |
| `ANDROID_KEY_PASSWORD` | Key password (may equal the store password for PKCS#12) |

Add for independent verification:

| Name | Expected format |
|---|---|
| `ANDROID_CERT_SHA256` | 64 lowercase hexadecimal characters: SHA-256 fingerprint of the release signing certificate (no colons) |

Local build variables already supported: `ANDROID_KEYSTORE_PATH`,
`ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`,
`REQUIRE_RELEASE_SIGNING=1`.

#### APK signing and verification

- Current workflow verifies only that the APK is not Android Debug-signed. It prints the
  certificate but does not compare the certificate fingerprint with a pinned expected
  value. Add a comparison with `ANDROID_CERT_SHA256` before the artifact is accepted.
- Build with `REQUIRE_RELEASE_SIGNING=1`; without configured production secrets, keep the
  ephemeral CI key only for test builds and never publish it as production.
- Verify the signed APK with the Android SDK build-tools `apksigner`:

```bash
apksigner verify --verbose --print-certs exam-trainer-3.0.0-rc1-android.apk
apksigner verify --min-sdk-version 24 --verbose exam-trainer-3.0.0-rc1-android.apk
```

Compare the printed `certificate SHA-256 digest` with `ANDROID_CERT_SHA256`. Also inspect
the keystore offline:

```bash
keytool -list -v -keystore upload-keystore.jks -alias upload
```

- **Google Play note:** new Play apps require an Android App Bundle (AAB), not only an APK.
  The current workflow builds only `flutter build apk --release`. For Play distribution,
  add `flutter build appbundle --release` and verify the AAB with `jarsigner -verify
  -verbose -certs` and Play Console/`bundletool`. If distributing sideloaded APKs only,
  state that channel explicitly.

#### Update compatibility requirements

- Application ID must stay `com.examtrainer.examtrainer`.
- Every future release must be signed with the same signing key (or a Play App Signing
  upload-key rotation/upgrade path) and use a strictly higher `versionCode`.
- Current build number is 2. Raise it before stable release.
- `v3.0.0-rc1` was test-signed with an ephemeral key. It cannot upgrade in place to the
  first production-signed build. Testers must uninstall it or use a clean install; document
  this in stable release notes.
- Enroll in Google Play App Signing if using Play. Keep the upload keystore safe; losing
  it may require a Play Console reset request. A sideloaded APK distribution has no store
  recovery path if the key is lost.

#### Secure backup requirements

- Back up the keystore, alias, and both passwords offline in encrypted storage.
- Keep at least two encrypted copies in separate physical/logical locations, plus a
  password-manager record for the passphrases.
- Store the keystore and its passwords separately; restrict access to the owner and one
  trusted custodian.
- Test restore on a separate machine before stable release.
- GitHub Actions secrets are deployment inputs, not backups. Do not upload the keystore
  as a workflow artifact. Record the certificate fingerprint and public certificate for
  verification. Rotate or revoke immediately if a key or password is exposed.

### 3.4 iOS

#### Distribution certificate and provisioning profile

- Paid Apple Developer Program membership and team access.
- **Apple Distribution** certificate (not Apple Development) with private key.
- App Store distribution provisioning profile for bundle ID `com.examtrainer.examtrainer`.
  The profile must match the certificate, team ID, and bundle ID.
- Current project uses the legacy `"CODE_SIGN_IDENTITY[sdk=iphoneos*]" = "iPhone Developer"`
  setting; Release archive signing must use the Apple Distribution identity and team.
- Export options template exists at `flutter/packaging/ios/ExportOptions.plist.template`
  (`method=app-store`, `signingStyle=automatic`, placeholder `teamID`). Fill a private copy
  only and never commit it. Confirm the export method supported by the pinned Xcode
  (newer Xcode may use `app-store-connect`; the template currently says `app-store`).
- Current iOS build is `flutter build ios --release --no-codesign` and packages an unsigned
  zip. This is not installable and not App Store ready.

#### Required secrets and variables

| Name | Expected format |
|---|---|
| `APPLE_DISTRIBUTION_CERT_P12_BASE64` | Base64 of password-protected `.p12` containing Apple Distribution certificate and private key |
| `APPLE_DISTRIBUTION_CERT_PASSWORD` | Password for that `.p12` |
| `APPLE_TEAM_ID` | 10-character Apple Developer team ID (non-secret variable preferred) |
| `IOS_PROVISIONING_PROFILE_BASE64` | Base64 of the `.mobileprovision` file |
| `IOS_PROVISIONING_PROFILE_NAME` | Exact profile name |
| `IOS_PROVISIONING_PROFILE_UUID` | Profile UUID (UUID string) |
| `APPLE_API_KEY_ID` | App Store Connect API key ID (same team API key may be used for notarization) |
| `APPLE_API_ISSUER_ID` | App Store Connect issuer ID (UUID) |
| `APPLE_API_PRIVATE_KEY_P8_BASE64` | Base64 of the `.p8` private key; downloadable once |

Non-secret variables: `IOS_BUNDLE_ID=com.examtrainer.examtrainer` and the chosen
`IOS_EXPORT_METHOD`. Keep all secret values outside the repository and release assets.

#### Archive and App Store validation

1. Set the team, signing identity, provisioning profile, and bundle ID in a private CI
   build or archive step.
2. Archive the Runner scheme for generic iOS device:

```bash
xcodebuild -workspace flutter/ios/Runner.xcworkspace -scheme Runner -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath build/ExamTrainer.xcarchive archive
```

3. Export a signed IPA using a private copy of `ExportOptions.plist`:

```bash
xcodebuild -exportArchive -archivePath build/ExamTrainer.xcarchive \
  -exportOptionsPlist /private/path/ExportOptions.plist -exportPath build/ipa
```

4. Verify the archive/IPA with `codesign --verify --deep --strict --verbose=4` on the
   embedded app, `security cms -D -i embedded.mobileprovision` for profile/bundle checks,
   and `plutil -p Payload/Runner.app/Info.plist` for version/build.
5. Validate and upload through Xcode Organizer (`Validate App` / `Distribute App`),
   Transporter, or an API-key-authenticated `xcodebuild` export with `destination=upload`.
   Do not rely on deprecated `xcrun altool`.
6. Complete App Store Connect metadata (privacy, support URL, screenshots, age rating,
   export compliance) and test on a physical device through TestFlight before claiming
   store readiness. `ITSAppUsesNonExemptEncryption` is currently `false` in `Info.plist`;
   confirm this remains accurate for the final app.

### 3.5 Linux

#### GPG signing

- No paid account is required. Create a dedicated release-signing GPG key offline, with a
  signing subkey and a documented rotation/expiry policy. Do not generate the permanent
  production key in this phase.
- Use a key with at least RSA 3072 bits or Ed25519/Ed448; protect the private key with a
  strong passphrase and keep an encrypted offline backup.
- Sign release artifacts and/or the checksum manifest. Recommended artifact set:
  - `exam-trainer-<version>-linux-x86_64.AppImage`
  - `exam-trainer_<version>_amd64.deb`
  - `SHA256SUMS.txt`
- Detached ASCII-armored signatures, published next to the artifacts (for example
  `exam-trainer-3.0.0-linux-x86_64.AppImage.asc`, `exam-trainer_3.0.0_amd64.deb.asc`,
  `SHA256SUMS.txt.asc`).
- Publish the public key and full fingerprint in the repository/release notes and a
  keyserver. Never publish the private key or passphrase.

Required secrets/variables:

| Name | Expected format |
|---|---|
| `LINUX_GPG_PRIVATE_KEY_BASE64` | Base64 of the ASCII-armored private key block (secret) |
| `LINUX_GPG_PASSPHRASE` | Private-key passphrase (secret) |
| `LINUX_GPG_KEY_ID` | Full 40-hex fingerprint or 16-hex long key ID (non-secret variable preferred) |
| `LINUX_GPG_PUBLIC_KEY_BASE64` | Base64 of the ASCII-armored public key (non-secret variable) |

Example signing/verification flow (passphrase supplied securely, never printed):

```bash
gpg --import public-key.asc
gpg --list-keys --fingerprint "$LINUX_GPG_KEY_ID"
gpg --batch --pinentry-mode loopback --passphrase-file "$GPG_PASSPHRASE_FILE" \
  --armor --detach-sign --local-user "$LINUX_GPG_KEY_ID" --output SHA256SUMS.txt.asc SHA256SUMS.txt
gpg --verify SHA256SUMS.txt.asc SHA256SUMS.txt
gpg --verify exam-trainer-3.0.0-linux-x86_64.AppImage.asc exam-trainer-3.0.0-linux-x86_64.AppImage
```

#### SHA-256 manifest

- Keep `SHA256SUMS.txt` covering every attached artifact, including the `.deb`.
- Generate checksums **after** the final signed artifacts are produced and before any
  publish step. For Linux, the manifest is necessarily signed after it is generated; the
  artifact signatures must already exist when checksums are computed.
- The release workflow currently computes checksums inside the publish job after
  downloading artifacts. Add an independent verification step before publish and do not
  regenerate artifacts after checksums are signed.
- Add checksum verification to release notes/install guide.

#### Artifact provenance and verification

- Add GitHub Actions build-provenance attestations for all release artifacts:

```yaml
permissions:
  contents: read
  id-token: write
  attestations: write
steps:
  - uses: actions/attest-build-provenance@v2
    with:
      subject-path: |
        dist/linux/exam-trainer-*.AppImage
        dist/linux/exam-trainer_*.deb
```

- Pin third-party actions to commit SHAs and pin/verify downloaded tools. The Linux
  packaging script currently downloads AppImageKit's rolling `continuous` `appimagetool`
  without a checksum; this weakens provenance and must be pinned and verified before
  stable.
- Verification commands for users:

```bash
sha256sum -c SHA256SUMS.txt
gpg --verify SHA256SUMS.txt.asc SHA256SUMS.txt
gh attestation verify exam-trainer-3.0.0-linux-x86_64.AppImage --repo themusdi/ExamTrainerUNEC
```

## 4. Secret and variable register

Store sensitive values under **Settings -> Secrets and variables -> Actions**, inside a
protected environment named `production-signing` (or equivalent) with required reviewers
and restricted deployment branches/tags. Never put values in files, issues, chat, release
notes, artifacts, or logs. Names and formats below contain no values.

| Platform | Name | Sensitive | Format / type |
|---|---|---|---|
| Shared/Windows | `WINDOWS_TIMESTAMP_URL` | No | Variable, RFC 3161 HTTPS URL |
| Windows | `WINDOWS_CODESIGN_PFX_BASE64` | Yes | Base64 `.pfx` if the CA permits exportable PFX; prefer HSM/cloud signing |
| Windows | `WINDOWS_CODESIGN_PFX_PASSWORD` | Yes | String |
| Windows | `WINDOWS_CODESIGN_CERT_SHA1_THUMBPRINT` | No | 40 hex characters |
| Windows | `WINDOWS_CODESIGN_CERT_SHA256` | No | 64 hex characters |
| Windows (only if Azure Trusted Signing) | `AZURE_TENANT_ID` | Yes/No | UUID |
| Windows (only if Azure Trusted Signing) | `AZURE_CLIENT_ID` | Yes/No | UUID |
| Windows (only if Azure Trusted Signing) | `AZURE_CLIENT_SECRET` | Yes | String; avoid if OIDC federation is available |
| Windows (only if Azure Trusted Signing) | `AZURE_TRUSTED_SIGNING_ENDPOINT` | No | HTTPS URL |
| Windows (only if Azure Trusted Signing) | `AZURE_TRUSTED_SIGNING_ACCOUNT_NAME` | No | String |
| Windows (only if Azure Trusted Signing) | `AZURE_TRUSTED_SIGNING_CERT_PROFILE_NAME` | No | String |
| Apple shared | `APPLE_TEAM_ID` | No | 10-character team ID |
| Apple shared | `APPLE_API_KEY_ID` | Yes | 10-character API key ID |
| Apple shared | `APPLE_API_ISSUER_ID` | Yes | UUID |
| Apple shared | `APPLE_API_PRIVATE_KEY_P8_BASE64` | Yes | Base64 PKCS#8 `.p8` key |
| macOS | `APPLE_DEVELOPER_ID_APPLICATION_CERT_P12_BASE64` | Yes | Base64 `.p12` with Developer ID Application cert and key |
| macOS | `APPLE_DEVELOPER_ID_APPLICATION_CERT_PASSWORD` | Yes | String |
| macOS | `APPLE_DEVELOPER_ID_APPLICATION_IDENTITY` | No | Exact certificate common name |
| macOS fallback (not preferred) | `APPLE_ID` | Yes | Apple ID email |
| macOS fallback (not preferred) | `APPLE_APP_SPECIFIC_PASSWORD` | Yes | App-specific password |
| iOS | `APPLE_DISTRIBUTION_CERT_P12_BASE64` | Yes | Base64 `.p12` with Apple Distribution cert and key |
| iOS | `APPLE_DISTRIBUTION_CERT_PASSWORD` | Yes | String |
| iOS | `IOS_PROVISIONING_PROFILE_BASE64` | Yes | Base64 `.mobileprovision` |
| iOS | `IOS_PROVISIONING_PROFILE_NAME` | Yes/No | Exact profile name |
| iOS | `IOS_PROVISIONING_PROFILE_UUID` | Yes/No | UUID |
| iOS | `IOS_BUNDLE_ID` | No | Variable, `com.examtrainer.examtrainer` |
| iOS | `IOS_EXPORT_METHOD` | No | Variable, Xcode-supported export method |
| Android | `ANDROID_KEYSTORE_BASE64` | Yes | Base64 JKS/PKCS#12 keystore |
| Android | `ANDROID_KEYSTORE_PASSWORD` | Yes | String |
| Android | `ANDROID_KEY_ALIAS` | Yes/No | Exact alias |
| Android | `ANDROID_KEY_PASSWORD` | Yes | String |
| Android | `ANDROID_CERT_SHA256` | No | 64 hex characters |
| Android (optional Play upload) | `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON_BASE64` | Yes | Base64 service-account JSON |
| Linux | `LINUX_GPG_PRIVATE_KEY_BASE64` | Yes | Base64 ASCII-armored private key |
| Linux | `LINUX_GPG_PASSPHRASE` | Yes | String |
| Linux | `LINUX_GPG_KEY_ID` | No | 40-hex fingerprint or 16-hex long ID |
| Linux | `LINUX_GPG_PUBLIC_KEY_BASE64` | No | Base64 ASCII-armored public key |

The names marked "fallback" are alternatives for notarization and do not replace the
preferred App Store Connect API key. The Azure names apply only if Azure Trusted Signing
is selected; otherwise use the certificate/HSM/cloud signing process supported by the CA.

## 5. Security workflow audit

Audited files: `.github/workflows/flutter.yml`, `.github/workflows/main.yml`,
`flutter/android/app/build.gradle.kts`, `flutter/packaging/**`, `.gitignore`, and the
GitHub repository metadata exposed by the API.

| Control | Status | Evidence and required change |
|---|---|---|
| Signing runs only on trusted release workflows | **Fail** | `flutter.yml` triggers on `push`, `pull_request`, and `workflow_dispatch` (lines 3-13). Android secret use is in the shared `build` job (lines 138-179). The publish job is limited to branch `release/2.0.0-rc1` (line 333), but signing is not. Move all signing to a dedicated release job/workflow guarded by a protected environment, trusted tag/branch, and owner approval. |
| Pull requests cannot access signing secrets | **Fail once secrets exist** | Fork PRs do not receive repository secrets by default, but same-repository PR branches do; `workflow_dispatch` can run on branches with write access. Do not reference signing secrets in `pull_request` runs. Require environment approval and restrict environment deployment to protected tags/branches. |
| Minimal GitHub token permissions | **Partial** | Top-level `contents: read` is good; release job raises `contents: write` and `actions: read` (lines 15-16, 336-338). Actions are pinned to major tags (`@v4`, `@v5`), not commit SHAs. Pin all actions to SHAs and keep write permissions only in the publish job. Add `id-token: write` and `attestations: write` only in the attestation job. |
| No secret values in logs or artifacts | **Pass for current state; must recheck after signing** | No repository secrets exist; Android base64/passwords are passed via env and not echoed. `apksigner --print-certs` prints public certificate data only. `$GITHUB_ENV` holds passwords for later steps; prefer step-scoped env where possible. Ensure future temporary keychains, `.p12`, `.p8`, keystores, GPG private keys, and passphrases are written only under `$RUNNER_TEMP`, never in artifacts, and are deleted on exit. Do not enable shell tracing around secret steps. |
| Signing happens before checksums | **Not implemented for production** | Android signing and its check happen before artifact upload, and `SHA256SUMS.txt` is generated later in the release job (line 391). Windows, macOS, iOS, and Linux have no production signing. Signing/notarization/stapling must finish before `sha256sum`; then sign the checksum manifest for Linux (manifest signature necessarily follows manifest generation). |
| Final signatures are independently verified | **Fail** | Android check in the build job only rejects `CN=Android Debug` (lines 187-196); it does not compare a pinned certificate fingerprint. No Windows, macOS, iOS, or Linux signature verification exists. The publish job computes checksums from downloaded artifacts without independent signature verification. Add an independent verification job/step before publish, using public keys/fingerprints stored separately from the signing job. |
| Protected branch/tag/environment | **Fail/missing** | API returned no branch protection data and no rulesets. Configure protection for `main`, release branches, and stable tags; restrict who can run release workflows and approve the environment. |
| Release integrity and immutability | **Needs change for stable** | The current release job refreshes existing `v3.0.0-rc1` assets with `--clobber` (lines 500-505) and hardcodes release version `3.0.0-rc1` and branch `release/2.0.0-rc1`. For stable, create a one-time stable workflow/tag path, verify tag commit equals built commit, and never mutate historical prereleases. |
| Supply-chain provenance | **Missing** | No artifact attestations. Linux downloads rolling AppImageKit `continuous` without checksum. Pin and verify tools; add provenance attestations for release artifacts. |

### Required signing order for stable release

1. Owner prepares credentials and backups outside the repository.
2. Protected environment approves a trusted release/tag build.
3. Build artifacts, then sign/notarize/stapling all binaries and installers.
4. Run independent signature/Gatekeeper/notarization verification.
5. Generate `SHA256SUMS.txt` from the final signed artifacts.
6. Sign `SHA256SUMS.txt` with GPG and publish public-key fingerprint.
7. Generate provenance attestations; verify them.
8. Upload all assets and signatures as a draft/stable candidate.
9. Owner explicitly approves publishing stable `v3.0.0`; do not publish automatically
   from a normal branch push.

## 6. macOS startup investigation

Reported symptom: the macOS app took approximately one hour before it opened. There is no
macOS launch log, crash report, or timing record in the repository, and CI does not launch
the macOS app. The reported one-hour value could not be confirmed from this Linux audit
environment. Gatekeeper/security must not be disabled to test it.

### Evidence gathered

| Possible source | Evidence | Assessment |
|---|---|---|
| CI runner queueing | Main run `52569389962`: macOS job created `17:01:35Z`, started `17:06:39Z` (5 min 04 s queue). Release run `52534545742`: created `13:54:11Z`, started `13:54:23Z` (12 s). PR #3 attempt 1: macOS/iOS jobs created `16:25:37Z`, ran no steps, cancelled `16:40:39Z` (15 min 02 s); attempt 2 started `16:45:57Z`. | CI queue can add minutes (and 15 min cancellation happened), but no one-hour queue was observed. CI queueing is separate from app launch on a user Mac and cannot explain a local first launch. |
| Build/package time | Release run: macOS Flutter build `13:56:11Z`-`14:00:12Z` (4 min 01 s); DMG step `14:00:13Z`-`14:00:29Z` (16 s); upload 3 s; release publish job 45 s. Main run: build 3 min 46 s, DMG 12 s. | Total build/package is minutes, not one hour. This is not app startup. |
| Download/extraction | Release DMG is 42,735,864 bytes. Downloaded on this VM in 474 ms; SHA-256 equals `1e7f8d32...a0e62` from the release. Source DMG script only creates, verifies, mounts read-only, checks contents, and detaches; it never opens the app. | Download was fast here; extraction on macOS was not measured (no macOS host). A 41 MB DMG does not explain an hour by itself, but local network/disk conditions must be measured. |
| Quarantine/Gatekeeper | Release notes and workflow explicitly state the DMG is unsigned and not notarized. `build_macos_dmg.sh` does not run `codesign`, `spctl`, or `notarytool`. Project Release uses ad-hoc `CODE_SIGN_IDENTITY = "-"`. | Gatekeeper checks apply and can block/alert, but an hour is not normal documented Gatekeeper behavior. No macOS `spctl`/Console evidence exists. Reproduce on a clean Mac without bypassing Gatekeeper. |
| PDFium initialization | `PdfiumEngine.ensureInitialized()`/`pdfium.getPdfium()` is called from PDF extraction/rendering paths (`flutter/lib/pdf/pdfium_engine.dart`, `pdfium_source.dart`), not from `main.dart`. | PDFium is not loaded during normal startup before the home screen. It can load later only if an import/legacy auto-import starts after the window opens. Excluded as primary cause for first launch. |
| Database initialization | `main.dart` awaits `AppDatabase.open`, `SettingsService.open`, legacy settings import, and `db.autoBackup()` before `runApp`. `AppDatabase.open` enables WAL/DELETE, has a 15 s `busy_timeout`, may run the one-time `before-flutter` backup, and `autoBackup` can run `VACUUM INTO` on an existing DB. | Local SQLite work can block the first frame and is the most plausible app-side delay for a large or locked database, or slow disk. A fresh empty DB is small (schema version 1); no one-hour evidence. Measure on the actual Mac. |
| Application startup itself | `main.dart` performs window-manager init, local DB/settings setup, and `runApp`; startup imports show no network client calls. Window show is tied to `window_manager` ready-to-show callback. | No network wait or heavy loop is evident. Cannot confirm the reported hour without real-Mac timing/logs; investigate flaky `window_manager`/WindowServer state and Gatekeeper logs on the Mac. |

### Real-Mac timing procedure required before stable signing

Run this on a clean Mac (macOS 12+) with the DMG downloaded through a browser, so normal
quarantine behavior applies. Do not disable Gatekeeper, do not remove
`com.apple.quarantine`, and do not use `xattr -d` as a workaround. Record wall-clock times
for each stage:

1. Download: record start/end from browser or `stat -f '%Sm'` on the downloaded file.
2. Quarantine: `xattr -p com.apple.quarantine exam-trainer-3.0.0-rc1-macos.dmg` (read only).
3. Mount/copy: time `hdiutil attach` (if testing mount separately) and Finder copy to
   `/Applications`; record file timestamps.
4. Launch: `time open "/Applications/Exam Trainer.app"`; note when the process starts
   (`pgrep -fl "Exam Trainer"`) and when the window is visible; run
   `ps -o etime,pid,command -p <pid>`.
5. Security logs: capture `spctl --assess --type execute --verbose=4` result and
   `log show --last 1h --predicate 'process == "syspolicyd" OR process == "XProtect" OR process == "amfid" OR process == "taskgated"'`.
   Check whether Gatekeeper, XProtect, or signature validation is waiting.
6. Database: record creation/modification times under the actual data folder and any
   `backups/` file; test with empty data and with a copy of existing data separately.
7. PDFium: before any PDF import, check loaded libraries (`lsof -p <pid> | grep -i pdfium`)
   and confirm the home screen appears before any PDF is opened.

The signing fix itself is expected to remove the quarantine/notarization warning, but it
does not justify ignoring a one-hour delay. Complete this measurement before claiming
stable macOS readiness.

## 7. What can be done without owner credentials

Can be prepared without certificates or paid accounts (future implementation phase):

- Restructure workflows: separate test/build from trusted signing/release; add protected
  environment gates; remove signing secrets from PR-triggered paths; restrict write
  permissions; pin actions to SHAs.
- Add signing/verification scripts, pinned fingerprint checks, checksum-order changes,
  artifact attestation permissions, and stable-tag verification using test fixtures or
  dry-run modes. Do not generate permanent production keys in this phase.
- Add Android AAB build path, version/build-number bump, and verification scaffolding.
- Pin and checksum-verify Linux `appimagetool`; publish public-key verification instructions.
- Add macOS startup timing instrumentation/logging and run the real-Mac procedure on an
  existing test build.
- Document secret setup, backup, rotation, and incident response; extend `.gitignore` to
  cover `.mobileprovision`, `.cer`, `.p8`, `.pem`, `.gpg`, and `.asc` as appropriate.
- Build and test with a throwaway/test certificate or self-signed key only in non-release
  jobs, clearly labeled non-production. Never use a test signature on a release asset.

## 8. What requires owner accounts, certificates, or keys

| Requirement | Owner action | Paid / external |
|---|---|---|
| macOS Developer ID + notarization | Join Apple Developer Program; create Developer ID Application cert; create App Store Connect API key; export `.p12`/`.p8`; store secrets | Paid Apple Developer Program |
| iOS distribution | Create Apple Distribution cert, App Store provisioning profile, App Store Connect app record; provide team/API credentials | Paid Apple Developer Program |
| Windows Authenticode | Buy OV/EV code-signing cert or cloud signing subscription; satisfy identity/org validation; use HSM/cloud key | Paid public CA / cloud signing |
| Android production key | Generate or obtain upload keystore; set alias/passwords; enroll Play App Signing if using Play; back up offline | Keystore generation is free; Google Play Console has a fee if Play distribution is used |
| Linux GPG | Generate an offline release key, protect passphrase, publish public key/fingerprint, back up | Free; owner must create/control key |
| GitHub release controls | Configure protected environment, branch/tag protection, required approvals, action SHA pins, OIDC/attestation permissions | GitHub settings (private/public repo plan may affect available protection features) |
| macOS startup evidence | Provide a real Mac, download with quarantine, run timing/log collection | Hardware/owner time |

## 9. Exact owner actions and priorities

### Priority 0 - required before any production signing

1. Confirm the stable version/build bump (for example `3.0.0+3` or higher) and create a
   new stable release branch/tag path; do not publish stable from the old
   `release/2.0.0-rc1` branch or mutate `v3.0.0-rc1`.
2. Configure a protected GitHub environment `production-signing` with required reviewers,
   restricted deployment branches/tags, and no access from pull requests. Protect `main`
   and stable tags. Move signing out of the PR-triggered build path.
3. Obtain Apple Developer Program membership; create Developer ID Application and Apple
   Distribution certificates, App Store provisioning profile, and App Store Connect API
   key. Save credentials outside the repository and set the exact Apple secret names.
4. Obtain a Windows OV/EV code-signing certificate or cloud signing access. Decide
   between PFX/HSM and cloud signing; set the exact Windows secret names and timestamp URL.
5. Create and back up the Android upload keystore; set the four existing Android secrets
   plus `ANDROID_CERT_SHA256`; raise `versionCode`; add the AAB build path if using Play.
6. Create an offline Linux GPG release key, publish its fingerprint, and set the Linux
   secret/variable names. Add provenance attestations and pin third-party actions/tools.
7. Add independent verification before publishing: pinned Android certificate, Windows
   `signtool verify`, macOS `codesign`/`spctl`/notarization/`stapler` checks, iOS archive/IPA
   checks, Linux GPG and checksum checks, and attestation verification.
8. Change the release workflow so signatures are created before checksums, then sign the
   Linux manifest, and publish only from an explicitly approved stable run.
9. Run the real-Mac startup timing/log procedure and resolve or document any cause before
   stable release. Do not weaken Gatekeeper.

### Priority 1 - quality and release safety

10. Complete clean-machine Windows install/uninstall/update and SmartScreen checks;
    verify or bundle the VC++ redistributable.
11. Complete physical Android/iOS device install, file picker, save/share, and upgrade
    checks. Document that RC1 test-signed APKs cannot upgrade to production.
12. Complete clean-Mac DMG drag-install, first launch, Gatekeeper acceptance, and data
    path/upgrade checks. Verify sandbox data location and update/backup behavior.
13. Verify Linux packages on a clean supported distribution and confirm user verification
    instructions (checksums, GPG, attestations).
14. Update release notes and documentation with exact signing identity, verification
    steps, and known limitations. Do not claim notarization/store readiness until verified.

## 10. Secure backup recommendations

- **Apple certificates and `.p8`:** keep encrypted offline backups of `.p12`, profile,
  and `.p8` with separate passphrases in a password manager; note `.p8` can be downloaded
  only once, so back it up immediately. Keep App Store Connect API keys scoped to the
  minimum role and rotate/revoke when staff or automation changes.
- **Android keystore:** two encrypted offline copies in separate locations; store alias,
  store password, key password, and `ANDROID_CERT_SHA256` separately; test a restore
  before release. Prefer Play App Signing for recovery. Never store the keystore only in
  GitHub secrets.
- **Windows code-signing key:** prefer non-exportable HSM/cloud key with the CA; if an
  exportable PFX is permitted, keep encrypted offline backups and store the password
  separately. Record certificate thumbprints, expiry date, and CA renewal process.
- **GPG:** offline primary key with a signing subkey; encrypted offline backup of secret
  key and revocation certificate; store passphrase separately; publish revocation/rotation
  plan and public key fingerprint.
- **CI hygiene:** use protected environment secrets, not repository-wide secrets; clean
  temporary keychains/keystores/cert files in an `always()` cleanup step; never print
  secrets or run shell tracing around signing; restrict who can approve/deploy. Treat all
  credentials as non-recoverable from logs; revoke and rotate on any suspected exposure.
- **Documentation:** keep a private inventory (not in the repository) of owners, expiry
  dates, fingerprints, backup locations, restore test dates, and rotation status.

## 11. Remaining blockers and priorities

| Priority | Blocker | Status |
|---|---|---|
| P0 | No production signing credentials configured; GitHub reports 0 secrets | Open |
| P0 | Signing secrets would be exposed to non-release/PR-triggered paths; no protected environment or observed branch protection/rulesets | Open |
| P0 | Windows installer and executables unsigned; no `SignTool`/uninstaller signing | Open |
| P0 | macOS app ad-hoc signed; no Developer ID, Hardened Runtime, DMG signing, notarization, or stapling | Open |
| P0 | Android production keystore absent; CI uses ephemeral test key; no pinned fingerprint verification; no AAB path | Open |
| P0 | iOS unsigned zip only; no certificate/profile/archive/export/validation | Open |
| P0 | Linux packages and `SHA256SUMS.txt` unsigned; no GPG or provenance attestations | Open |
| P0 | Release workflow computes checksums without independent signature verification before publish; release can clobber `v3.0.0-rc1` | Open |
| P0 | Build number `2` equals RC1; stable needs a higher build number | Open |
| P0 | macOS one-hour startup report unverified; no real-Mac timing/log evidence | Open |
| P1 | Windows VC++ runtime/clean-machine validation; Android/iOS physical device and upgrade tests; clean-Mac GUI checks; wider real PDF corpus and legal review | Open |
| P1 | Pin actions/tools to verified SHAs/checksums; add provenance attestations | Open |

**Bottom line:** Phase 0 has identified the exact credential, workflow, artifact, and
evidence gaps. Do not start production signing or publish stable `v3.0.0` until the P0
items are complete and the owner explicitly authorizes the stable release.
