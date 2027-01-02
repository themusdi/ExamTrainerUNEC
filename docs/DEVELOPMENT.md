# Development and Build Guide

This guide is for contributors and maintainers. Users should follow [INSTALL.md](INSTALL.md).

## Runtime dependency audit

Exam Trainer's distributed application is in [`flutter/`](../flutter). Flutter and Dart compile
the application ahead of time; **Flutter, Dart and Python are not runtime requirements for
users**.

| Component | Runtime role | Bundled how |
|---|---|---|
| Flutter engine / app code | UI and application logic | Compiled into the release bundle (`libapp.so`, `libflutter_linux_gtk.so`, Windows runner or Apple frameworks) |
| PDFium | PDF rendering and text extraction | `libpdfium.so` / `pdfium.dll` / `PDFium.framework`; downloaded and verified by the `pdfium_dart` build hook, then packaged by Flutter |
| `pdfrx_pdfium_gate` | Process-wide PDFium gate | `libpdfrx_pdfium_gate.so` / `pdfrx_pdfium_gate.dll` / gate framework; built by Dart native assets |
| SQLite | Local database | `libsqlite3.so` / `sqlite3.dll` / sqlite3 framework; built by the `sqlite3` Dart native-assets hook and `sqlite3` package |
| Flutter assets | Fonts, UI, PDFium notices | `data/flutter_assets/` (or platform equivalent), declared in `pubspec.yaml` |
| GTK 3 / X11 / GL libraries | Linux desktop toolkit | System desktop runtime; declared as `.deb` dependencies and documented for AppImage |
| Windows DLLs / system libraries | Windows desktop runtime | Flutter/plugin/PDFium/SQLite DLLs are included in the bundle (`flutter_windows.dll`, `pdfium.dll`, `sqlite3.dll`, etc.); standard Windows libraries are OS-provided. A separate Microsoft VC++ redistributable is **not currently bundled**; verify its presence on a clean Windows machine and bundle the redistributable if required. |
| macOS/iOS system frameworks | Apple UI/runtime | Provided by macOS/iOS; Flutter framework embedded in the app bundle |

Development and test-only dependencies are not shipped in normal builds: Flutter SDK, Dart SDK,
`flutter_test`, `integration_test`, `flutter_lints`, `drift_dev`, `build_runner`, `test`, the
Python reference app, `requirements.txt` packages and CI verification scripts.

The root Python application (`main.py`, `ui/`, `database.py`, etc.) is kept as a reference
implementation and for cross-runtime database/filesystem tests. It is **not** part of the
Flutter installers and is not required at runtime. The Flutter app has no Python subprocess
dependency; `python_json.dart` only reproduces JSON formatting in Dart.

## Versioning

- Product version: `3.0.0`; Flutter build number: `3` (`pubspec.yaml` `version: 3.0.0+3`, above frozen RC1 build `2`).
- Stable `v3.0.0` is not published. Release tags, build-number rules, and the owner release
  procedure are in [RELEASE.md](RELEASE.md); signing credentials and verification are in
  [SIGNING.md](SIGNING.md).
- App display version: `AppConfig.appVersion` in `flutter/lib/core/config.dart`.
- Android `versionName`/`versionCode`, iOS/macOS bundle version and Windows runner version come
  from `pubspec.yaml`. Keep them in sync when bumping versions.
- Installer metadata: `flutter/packaging/windows/exam-trainer.iss`, Linux package script, and
  workflow `RELEASE_VERSION` / `APP_VERSION` values.
- Historical `v2.0.0-rc1` release and tag are immutable; do not modify them.

## Prerequisites

- Flutter 3.50.4 (Dart 3.14.4), pinned in `.github/workflows/flutter.yml`.
- A C/C++ native toolchain for Dart build hooks (clang on Linux/macOS, MSVC on Windows, NDK on
  Android). The hook downloads pinned PDFium (`chromium/8125`) and verifies its checksum; first
  builds need network access.
- Linux build: `clang cmake ninja-build pkg-config libgtk-3-dev libx11-dev libxi-dev` (plus
  `dpkg-deb`, `curl` and `fuse`/extract support for packaging). CI uses Ubuntu 22.04 for the
  Linux release build.
- Windows build: Visual Studio 2022 C++ workload and Windows SDK; Inno Setup 6 for the installer.
- macOS build: Xcode, CocoaPods; deployment target 12.0. iOS: Xcode, CocoaPods; deployment
  target 15.0.
- Android: JDK 17, Android SDK platform 36, build-tools 36.0.0, NDK 28.2.13676358, CMake 3.22.1,
  `minSdk` 24.
- Python 3.12 and `requirements.txt` + `reportlab` are needed only for Python reference tests
  and verification tools.

## Build and test

From `flutter/`:

```sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test integration_test tool
flutter analyze
PYTHON=python EXAM_TRAINER_REQUIRE_PYTHON=1 flutter test
```

Some private-fixture tests skip with a message when their fixture is absent:

- `test/real_pdf/` needs the confidential real UNEC baseline (never committed).
- `test/pdf_large/` needs the gitignored 1500-question performance PDF.
- Public tests use synthetic fixtures such as `flutter/test/fixtures/pdf/sample_40.pdf`.

Python reference tests from the repository root:

```sh
python -m unittest discover -s tests -v
```

## Packaging commands

Run from `flutter/` after a release build for the current platform.

| Platform | Build | Package / sign |
|---|---|---|
| Linux | `flutter build linux --release` | `bash packaging/linux/build_linux_packages.sh <version>` → `dist/linux/*.AppImage` and `*.deb` |
| Windows | `flutter build windows --release` | `ISCC.exe /DMyVersion=<version> /DMyAppVersion=3.0.0 packaging\windows\exam-trainer.iss` → `dist/windows/*.exe`; set `/DMySignTool=...` to sign setup/uninstaller via `packaging/windows/sign.ps1` |
| macOS | `flutter build macos --release` | `bash packaging/macos/build_macos_dmg.sh <version>`; set `MACOS_SIGN_IDENTITY` and notary variables to sign/notarize/staple |
| iOS | `flutter build ios --release --no-codesign` | Validation: `bash packaging/ios/package_ios.sh <version>` → `dist/ios/*-unsigned.zip`. Signed release: `bash packaging/ios/build_ios_ipa.sh <version>` → `dist/ios/*-ios.ipa` |
| Android | `flutter build apk --release` / `flutter build appbundle --release` | `build/app/outputs/flutter-apk/app-release.apk`, `build/app/outputs/bundle/release/app-release.aab` |

Use `3.0.0-ci` for validation builds and the tag version (for example `3.0.0`) only in the signed
release workflow. Linux `packaging/linux/build_linux_packages.sh` downloads `appimagetool` from
the AppImageKit continuous release and verifies a pinned SHA-256 before running it, then builds a
Debian package with `dpkg-deb`. The package includes the app bundle, `exam-trainer.desktop`
launcher and 512px application icon. The macOS DMG script optionally signs nested code and the app
with Hardened Runtime, creates a DMG with an Applications shortcut, signs/notarizes/staples the
DMG, and mounts it read-only to verify the app, frameworks and notices. The DMG script detects
`universal` (x86_64 + arm64), `x64` or `arm64` from the main binary, checks every Mach-O in the
bundle with `tool/verify_macos_archs.sh`, and names the output
`exam-trainer-<version>-macos-<arch>.dmg`. CI release builds require a universal app.

Launch smoke tests:

- Linux: `bash tool/smoke_linux_package.sh <installed-or-extracted-exam_trainer-or-AppRun>`.
- macOS: `bash tool/smoke_macos_dmg.sh dist/macos/exam-trainer-<version>-macos-universal.dmg`
  (mount, copy out like an Applications install, launch, and confirm it stays running).
- Windows: CI installs the Inno Setup package silently and starts the installed executable.
- Android/iOS: `flutter.yml` runs the Home -> Settings integration test plus a release APK
  launch on an Android emulator, and the Home -> Settings integration test on an iOS simulator.
  The iOS job uses Xcode 26.3 with the matching iOS 26.2 simulator runtime. Its integration
  step applies the upstream flutter/flutter#193142 tool patch
  (`tool/patch_flutter_ios_log_stream.py`) for the Flutter 3.50 simulator log-stream race,
  then builds, installs and launches the debug app through the Flutter test runner. Remove
  the patch step when `FLUTTER_VERSION` includes flutter/flutter#193142. A
  standalone `simctl launch` of a debug build exits without a debugger connection. These are
  emulator/simulator checks, not physical-device tests.

Verification helpers:

- `python tool/verify_platform_artifacts.py --platform <linux|windows|macos|ios|android> --path <artifact>`
- `bash tool/verify_macos_archs.sh "<Exam Trainer.app>" universal|x64|arm64`
- `python tool/verify_pdfium_notices.py --all` or a platform-specific flag
- `flutter/tool/pdf_parity/` (legacy parity tooling; needs Python PDF libraries)

## Android signing

Never commit keystores or `android/key.properties`. For local release builds, copy
`flutter/android/key.properties.example` to `flutter/android/key.properties` or provide
`ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
`ANDROID_KEY_PASSWORD` and `REQUIRE_RELEASE_SIGNING=1`.

The trusted release workflow reads environment secrets on the `release` environment:
`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
`ANDROID_KEY_PASSWORD`, and `ANDROID_CERT_SHA256`. It builds both APK and AAB and fails if the
signer certificate does not match the pinned SHA-256, which protects update compatibility.
Validation/PR builds (`flutter.yml`) have no secrets and always generate an ephemeral CI test key
in `$RUNNER_TEMP` (not committed, not the Android Debug key). Store upload and store metadata
remain owner actions.

## Apple signing and notarization

The repository contains no Apple credentials or team IDs. The signed release workflow is
implemented with environment secrets from [SIGNING.md](SIGNING.md):

- macOS: Developer ID Application `.p12`, App Store Connect notary API key; uses
  `packaging/macos/sign_macos_app.sh` and `packaging/macos/build_macos_dmg.sh` with Hardened
  Runtime, notarization, stapling, and Gatekeeper checks.
- iOS: Apple Distribution `.p12`, provisioning profile, and team ID; uses
  `packaging/ios/build_ios_ipa.sh` with manual signing and export method `app-store-connect`.

`flutter/packaging/ios/ExportOptions.plist.template` documents the export settings; fill copies
only in a private location. The repository has no signing credentials, and the signed workflow has
not run yet. The published `v3.0.0-rc1` macOS DMG and iOS zip remain unsigned.

## Repository layout

- `flutter/lib/` - application code (app, core, pdf, data, services, controllers, ui).
- `flutter/test/`, `flutter/integration_test/` - automated tests and fixtures.
- `flutter/packaging/` - Linux, Windows, macOS and iOS packaging files/scripts.
- `flutter/third_party/pdfium/`, `flutter/assets/licenses/` - PDFium notices and manifest.
- `flutter/tool/` - artifact/notice verifiers and development parity/reference tools.
- `docs/` - user and maintainer documentation.
- Root Python files and `tests/` - reference implementation and cross-runtime reference tests;
  not part of the Flutter installers.
- `.github/workflows/flutter.yml` - Flutter test, validation builds, packaging and verification;
  no secrets, no publishing. `.github/workflows/release.yml` - trusted, environment-gated signed
  release and publishing workflow. `.github/workflows/main.yml` - Python reference tests/builds.
  `.github/workflows/security.yml` - Gitleaks, OSV-Scanner and Bandit. `.github/workflows/codeql.yml`
  - CodeQL Python analysis. `.github/dependabot.yml` - weekly dependency updates.
- `docs/SECURITY.md` - security architecture, audit results, fixed issues, residual risks.
- `docs/SIGNING.md` - required credentials, environment setup, signing and verification.
- `docs/RELEASE.md` - versioning, release procedure, verification, recovery and backup.
- `docs/audit/` - historical Phase 0 audit baseline documents.
