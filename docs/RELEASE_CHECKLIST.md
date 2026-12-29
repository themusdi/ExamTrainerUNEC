# Release Checklist and Signing Requirements

Current target: stable `v3.0.0`. Current testing prerelease: `v3.0.0-rc1`.
The historical `v2.0.0-rc1` release is immutable and must not be changed.

## Pre-release checklist

- [ ] Version metadata matches the intended release: `flutter/pubspec.yaml`
  (`version: 3.0.0+2` for this candidate), `flutter/lib/core/config.dart` (`appVersion`),
  installer metadata (`packaging/windows/exam-trainer.iss`), Linux package version and workflow
  `APP_VERSION` / `RELEASE_VERSION`.
- [ ] Run `dart format --output=none --set-exit-if-changed lib test integration_test tool`,
  `flutter analyze`, Flutter tests with Python required and Python reference tests.
- [ ] Build release bundles for Linux, Windows, macOS, iOS (`--no-codesign`) and Android.
- [ ] Run `verify_platform_artifacts.py` and `verify_pdfium_notices.py` on every artifact.
- [ ] Build and inspect the Windows `.exe` installer, Linux AppImage and `.deb`, macOS `.dmg`,
  Android APK and iOS unsigned zip.
- [ ] Verify `SHA256SUMS.txt` matches all attached release assets.
- [ ] Confirm no secrets, keystores, certificates, signing profiles, personal data or
  confidential PDFs are included in the repository or artifacts.
- [ ] Confirm user data is not bundled; installers, updates and uninstall preserve
  `%APPDATA%\ExamTrainer`, Linux `~/.local/share/ExamTrainer` / `$XDG_DATA_HOME/ExamTrainer`
  and macOS `~/Library/Application Support/ExamTrainer`.
- [ ] Publish as a prerelease (`--prerelease --latest=false`) on the branch release workflow.
  Do not publish stable `v3.0.0` automatically.

## Installer checks

### Windows

- CI builds `exam-trainer-<version>-windows-x64-setup.exe` with Inno Setup 6.
- Automated CI install test checks: silent install, installed exe/DLLs/data/notices, Start Menu
  shortcut, reinstall/update preserving a `%APPDATA%\ExamTrainer` marker, uninstaller removes
  app files, and uninstall preserves the marker.
- Manual clean-machine test still required for GUI launch, PDF import, first-launch help and
  uninstall from Settings. The installer does not bundle a separate Microsoft Visual C++
  redistributable; verify the VC++ runtime on a clean Windows machine and bundle the
  redistributable in the installer if it is missing.
- Authenticode signing is an owner action.

### Linux

- CI builds `exam-trainer-<version>-linux-x86_64.AppImage` and
  `exam-trainer_<version>_amd64.deb` on Ubuntu 22.04.
- CI extracts the `.deb` and AppImage, verifies `exam_trainer`, bundled libraries, notices,
  desktop entry and icon, and runs an Xvfb launch smoke that requires `exam_trainer.db` creation.
- Manual clean-distro GUI test remains for full exam flows, native file picker, Wayland/GPU and
  desktop menu integration. AppImage needs FUSE or `--appimage-extract-and-run`.
- `.deb` declares GTK/X11 dependencies; APT installs them if missing.

### macOS

- CI builds `exam-trainer-<version>-macos.dmg`, verifies the DMG, mounts it read-only, checks
  `Exam Trainer.app` frameworks/native libraries/notices and the Applications shortcut.
- The testing DMG is unsigned and **not notarized**. Owner actions:
  1. Apple Developer ID Application certificate.
  2. `codesign` the app with hardened runtime and entitlements.
  3. Build and sign the DMG.
  4. Submit for notarization (`notarytool`), staple the ticket and verify with Gatekeeper on a
     clean Mac.
- Do not claim notarization or Gatekeeper acceptance until those steps are complete.

### Android

- CI builds a release APK and fails if it is Android Debug-signed.
- Production signing secrets (repository Settings → Secrets and variables → Actions):
  `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
  `ANDROID_KEY_PASSWORD`. Never commit keys. Without secrets, CI creates an ephemeral test key;
  the APK is clearly marked test-signed and is not store-ready.
- Owner actions: create/upload keystore, configure secrets, build an `.aab` for Play, test a
  physical-device install, upgrade and data-preservation path, and complete store metadata.

### iOS

- CI builds `flutter build ios --release --no-codesign` and packages
  `exam-trainer-<version>-ios-unsigned.zip`. The zip is an unsigned build artifact, not
  installable on a device.
- Archive/signing workflow is prepared in `packaging/ios/` (`ExportOptions.plist.template`).
- Owner actions for TestFlight/App Store:
  1. Apple Developer account, team ID and App Store Connect app record.
  2. iOS Distribution certificate and provisioning profile stored in private keychain/CI
     secrets.
  3. Signed Xcode archive (`flutter build ipa --release`) exported with an App Store export
     options plist.
  4. Upload to App Store Connect/TestFlight, install on a physical device and test PDF import,
     file picker, export, lifecycle and data preservation.
- Do not claim App Store or TestFlight readiness without an actual signed build and device test.

## Stable v3.0.0 promotion criteria

Do not promote `v3.0.0` from prerelease until:

- [ ] Android production signing is configured and the APK/AAB is installed and tested on a
  physical device, including upgrade/data preservation.
- [ ] Windows installer is Authenticode-signed, its VC++ runtime availability is verified (or
  the redistributable is bundled), and it is manually tested on a clean Windows machine.
- [ ] macOS app is Developer ID signed and notarized, and tested on a clean Mac; iOS is signed
  and tested through TestFlight on a physical device or explicitly marked out of scope.
- [ ] Clean Linux desktop/distro install tests are complete for AppImage and `.deb`.
- [ ] Additional permitted real UNEC PDFs are tested for parser compatibility.
- [ ] Known limitations are reviewed and accepted by the owner; legal review of third-party
  notices is complete if required.
- [ ] Release assets have verified checksums and release notes list the actual signing state.

## Current known limitations

See [KNOWN_LIMITATIONS.md](KNOWN_LIMITATIONS.md). Key items: no real UNEC corpus beyond the
earlier single private baseline, no physical Android/iOS device runs, no production signing
credentials in the repository, unsigned/not-notarized macOS DMG and Windows installer, and
limited real-desktop GUI verification.
