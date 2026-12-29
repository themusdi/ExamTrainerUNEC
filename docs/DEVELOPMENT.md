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

- Product version: `3.0.0`; Flutter build number: `2` (`pubspec.yaml` `version: 3.0.0+2`).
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

| Platform | Build | Package |
|---|---|---|
| Linux | `flutter build linux --release` | `bash packaging/linux/build_linux_packages.sh 3.0.0-rc1` → `dist/linux/*.AppImage` and `*.deb` |
| Windows | `flutter build windows --release` | `ISCC.exe /DMyVersion=3.0.0-rc1 /DMyAppVersion=3.0.0 packaging\windows\exam-trainer.iss` → `dist/windows/*.exe` |
| macOS | `flutter build macos --release` | `bash packaging/macos/build_macos_dmg.sh 3.0.0-rc1` → `dist/macos/*.dmg` |
| iOS | `flutter build ios --release --no-codesign` | `bash packaging/ios/package_ios.sh 3.0.0-rc1` → `dist/ios/*-unsigned.zip` |
| Android | `flutter build apk --release` | `build/app/outputs/flutter-apk/app-release.apk` |

Linux `packaging/linux/build_linux_packages.sh` downloads `appimagetool` (AppImageKit
continuous release) and builds a Debian package with `dpkg-deb`. The package includes the app
bundle, `exam-trainer.desktop` launcher and 512px application icon. The macOS DMG script creates
a DMG with an Applications shortcut and mounts it read-only to verify the app, frameworks and
notices. Linux launch smoke test:
`bash tool/smoke_linux_package.sh <installed-or-extracted-exam_trainer-or-AppRun>`.

Verification helpers:

- `python tool/verify_platform_artifacts.py --platform <linux|windows|macos|ios|android> --path <artifact>`
- `python tool/verify_pdfium_notices.py --all` or a platform-specific flag
- `flutter/tool/pdf_parity/` (legacy parity tooling; needs Python PDF libraries)

## Android signing

Never commit keystores or `android/key.properties`. For local release builds, copy
`flutter/android/key.properties.example` to `flutter/android/key.properties` or provide
`ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
`ANDROID_KEY_PASSWORD` and `REQUIRE_RELEASE_SIGNING=1`.

GitHub Actions reads repository secrets `ANDROID_KEYSTORE_BASE64` (base64 of the keystore),
`ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`. When present, the
APK is production-signed. Without them, CI generates an ephemeral test key in `$RUNNER_TEMP`
(not committed, not the Android Debug key) and marks the build test-only. Store uploads also
need an Android App Bundle (`flutter build appbundle --release`) and store metadata, which are
owner actions.

## Apple signing and notarization

The repository contains no Apple credentials or team IDs. macOS builds are distributed in an
unsigned/not-notarized DMG for testing. For public distribution, the owner must sign the app
with a Developer ID Application certificate, enable hardened runtime, notarize with Apple and
staple the ticket. iOS needs an Apple Distribution certificate, provisioning profile, team ID,
signed archive/IPA and App Store Connect upload. `flutter/packaging/ios/ExportOptions.plist.template`
is a template; fill it in a private location only. No App Store or notarization readiness is
claimed.

## Repository layout

- `flutter/lib/` - application code (app, core, pdf, data, services, controllers, ui).
- `flutter/test/`, `flutter/integration_test/` - automated tests and fixtures.
- `flutter/packaging/` - Linux, Windows, macOS and iOS packaging files/scripts.
- `flutter/third_party/pdfium/`, `flutter/assets/licenses/` - PDFium notices and manifest.
- `flutter/tool/` - artifact/notice verifiers and development parity/reference tools.
- `docs/` - user and maintainer documentation.
- Root Python files and `tests/` - reference implementation and cross-runtime reference tests;
  not part of the Flutter installers.
- `.github/workflows/flutter.yml` - Flutter test, platform build, packaging, verification and
  `v3.0.0-rc1` prerelease workflow. `.github/workflows/main.yml` - Python reference tests/builds.
