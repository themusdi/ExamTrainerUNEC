# Exam Trainer (Flutter)

Cross-platform Flutter rewrite of Exam Trainer 2.0 for Windows, macOS, Linux, Android and iOS.
The Python application in the repository root remains the reference implementation.

Source-of-truth documents in the repository root:

- `FLUTTER_MIGRATION_PLAN.md`
- `FEATURE_INVENTORY.md`
- `RESPONSIVE_UI_SPEC.md`
- `DEPENDENCY_AND_TECHNICAL_RISK_REPORT.md`
- `FLUTTER_MIGRATION_LOG.md` (decisions and verification status per milestone)
- `M10_FINAL_REPORT.md` (final platform verification, build results and release verdict)
- `M10_RELEASE_NOTES.md` (install notes, verified/unverified list, known issues)

## Status

Milestones M0-M10 are implemented: PDFium extraction/parsing and cache, Drift/SQLite data layer
compatible with Python v1 databases, all screens (Home, Setup, Exam, Results/Review, PDF Library,
Revision, Bookmarks, History, Statistics, Settings, Help), PDF/CSV/JSON/clipboard exports,
desktop window management/fullscreen, mobile PDF import copies and startup error handling.

Release readiness is **not complete**: RC1 final verification confirmed Linux x64 GUI rendering
in a real window and rebuilt the Linux bundle and Android test-signed APK. Windows, macOS and
iOS builds and the CI matrix have not run in this environment; no physical device or emulator
was available; production signing and the full real UNEC corpus are not available. See
`../RC1_FINAL_VERIFICATION_REPORT.md` for the latest per-blocker evidence and
`../ANDROID_MANUAL_QA.md` for the Android test package. `M10_FINAL_REPORT.md` is the earlier
M10 record.

## Requirements

- Flutter 3.50.4 (Dart 3.14.4), as pinned in `.github/workflows/flutter.yml`.
- A C/C++ native toolchain for the `pdfium_dart` build hook (clang on Linux/macOS, MSVC on
  Windows, NDK on Android). The hook downloads the pinned PDFium build (`chromium/8125`) and
  verifies its SHA-256 checksum; builds need network access on the first run.
- Linux: `clang cmake ninja-build pkg-config libgtk-3-dev libx11-dev libxi-dev` (plus a normal
  GTK 3/X11 desktop runtime). The current local bundle requires **GLIBC 2.34** (launcher and
  bundled sqlite3); `libpdfium.so` needs GLIBC 2.16 and `libflutter_linux_gtk.so` needs 2.18.
- Windows: Visual Studio 2022 with the "Desktop development with C++" workload and the Windows
  SDK.
- macOS: Xcode with command-line tools and CocoaPods; deployment target 12.0.
- iOS: Xcode and CocoaPods; deployment target 15.0; an Apple signing team for device/release
  builds.
- Android: JDK 17, Android SDK platform 36, build-tools 36.0.0, NDK 28.2.13676358 and CMake
  3.22.1 (as resolved by the Flutter Gradle plugin). `compileSdk`/`targetSdk` are 36; `minSdk`
  is 24.

## Development and tests

    flutter pub get
    dart format --output=none --set-exit-if-changed lib test integration_test tool
    flutter analyze
    flutter test

The 1500-question performance test (`test/pdf/large_bank_performance_test.dart`) is skipped when
the gitignored `test/pdf_large/sample_1500.pdf` fixture is absent. In RC1 final verification the
full suite passed **629 tests, 0 skipped** with `PYTHON=/usr/bin/python3
EXAM_TRAINER_REQUIRE_PYTHON=1`; Python reference suite 39 OK. See
`../RC1_FINAL_VERIFICATION_REPORT.md` for exact commands and logs.

PDF parity tools (Python virtualenv with `pdfplumber`, `pdfminer`, `reportlab`, `pypdfium2`,
Pillow, plus a C compiler for the Dart side):

    .venv/bin/python flutter/tool/pdf_parity/make_fixtures.py
    .venv/bin/python flutter/tool/pdf_parity/dump_reference.py
    cd flutter && dart run tool/pdf_parity/dump_dart.dart
    cd .. && .venv/bin/python flutter/tool/pdf_parity/compare.py
    .venv/bin/python flutter/tool/pdf_parity/dump_bank_reference.py
    cd flutter && dart run tool/pdf_parity/compare_bank.dart
    .venv/bin/python flutter/tool/pdf_parity/make_fixtures.py --large
    cd flutter && dart run tool/pdf_parity/render_check.dart ../example/UNEC__1766473181.pdf

The real UNEC PDF and its derived reference dump are not redistributed in the public release
branch. Place a permitted copy at `example/UNEC__1766473181.pdf` and its reference under
`flutter/test/real_pdf/` if you need the real-PDF baseline test; otherwise that test is skipped
with a clear message. Use `flutter/test/fixtures/pdf/sample_40.pdf` for public testing.

Python reference tests: `python -m unittest discover -s tests -v` with `requirements.txt` and
`reportlab` installed.

## Builds

Run from `flutter/`:

    flutter build linux --release
    flutter build windows --release
    flutter build macos --release
    flutter build ios --release --no-codesign
    flutter build apk --release

Expected outputs:

| Platform | Output |
|---|---|
| Linux | `build/linux/x64/release/bundle/exam_trainer` with `lib/` and `data/` |
| Windows | `build/windows/x64/runner/Release/exam_trainer.exe` with DLLs and `data/` |
| macOS | `build/macos/Build/Products/Release/Exam Trainer.app` |
| iOS | `build/ios/iphoneos/Runner.app` (unsigned when `--no-codesign` is used) |
| Android | `build/app/outputs/flutter-apk/app-release.apk` |

### Android release signing

Without a keystore the release APK is signed with the Android debug certificate and is **not
publishable**. Provide either `android/key.properties` (copy
`android/key.properties.example`; the file is gitignored) or the environment variables
`ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
`ANDROID_KEY_PASSWORD`. Set `REQUIRE_RELEASE_SIGNING=1` in CI/release jobs to fail the build
when no keystore is configured. The GitHub workflow reads optional repository secrets
`ANDROID_KEYSTORE_BASE64` (base64 of the keystore file), `ANDROID_KEYSTORE_PASSWORD`,
`ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`; when present it requires release signing and
fails if `apksigner` reports `CN=Android Debug`. Without those secrets the CI APK is test-only.
For store uploads use an Android App Bundle:

    flutter build appbundle --release

The RC1 internal QA APK in `../RC1_ANDROID_QA/` is signed with a throwaway test key (not the
Android Debug certificate, not production). Do not publish it; see `../ANDROID_MANUAL_QA.md`.

### Apple signing and notarization

macOS and iOS release builds need an Apple Developer team, signing certificates/profiles and
(for distribution outside the App Store) notarization. The repository does not contain
credentials or team IDs. macOS runs in the App Sandbox with user-selected read/write file
access and a runner method channel for opening the data folder in Finder. On iOS,
`UIFileSharingEnabled` and `LSSupportsOpeningDocumentsInPlace` expose the app Documents folder
in the Files app.

### Windows signing

No code-signing configuration is included. An unsigned `exam_trainer.exe` triggers SmartScreen
until it is signed with an Authenticode certificate.

## Platform behavior notes

- **Desktop data folder:** `%APPDATA%\ExamTrainer` (Windows), `~/Library/Application
  Support/ExamTrainer` (macOS, or `~/.local/share/ExamTrainer` if only that exists),
  `$XDG_DATA_HOME/ExamTrainer` or `~/.local/share/ExamTrainer` (Linux). `EXAM_TRAINER_DATA`
  overrides it; `portable.flag` next to the executable stores data in `./data`. The database is
  `exam_trainer.db` (SQLite, WAL with DELETE fallback), with `cache/`, `backups/` and `pdfs/`.
  The same locations as the Python application are used so existing data is opened in place
  (a one-time `before-flutter` backup is written for a populated database).
- **Mobile data folder:** the path_provider application-support directory plus `/ExamTrainer`
  (app files directory on Android, `Library/Application Support` on iOS), with `cache/`,
  `backups/` and `pdfs/`.
- **Mobile PDF import:** Android/iOS content pickers return temporary URIs, so a picked PDF is
  copied atomically to `<data>/pdfs/<sha256>.pdf`; the original display name is kept. Desktop
  keeps referencing the selected file path. Locate/relink on mobile re-copies the picked PDF
  into app storage.
- **Mobile exports:** the platform save dialog is used where `file_selector` supports it. When
  it is unavailable, exports fall back to the Android app-specific external files directory or
  the iOS app Documents folder (visible in the Files app). There is no share sheet.
- **Open data folder:** Linux uses `xdg-open`, Windows uses `explorer.exe`, macOS uses the
  runner's `NSWorkspace` method channel. Android/iOS show the path and a clear unsupported
  message because the folder is app-private.
- **Window:** desktop starts at 1180x800 (minimum 600x480), clamped to the primary display work
  area and centered; F11/fullscreen uses `window_manager` 0.5.1 and `screen_retriever` 0.2.x.
  Mobile fullscreen toggles are no-ops.
- **Startup failure:** if the data folder/database cannot be opened, the app shows a
  "The data could not be opened." screen with details and states that files were not changed,
  instead of starting with an empty library.
- **Fonts:** Noto Sans Regular/Bold bundle Azerbaijani glyphs; Noto Sans Symbols, Noto Sans
  Symbols 2, Noto Sans Math and Noto Emoji provide fallback for UI symbols and emoji. PDF
  report export embeds Noto Sans Regular/Bold plus Noto Sans Symbols/Symbols 2, NotoEmoji and
  NotoSansMath as fallback; Azerbaijani text, symbols, math and emoji in notes are covered by
  tests and rendered-page review (see `../RC1_FINAL_VERIFICATION_REPORT.md`).

## Verification status

Verified locally in this environment (RC1 final verification, 2026-12-28):

- Full Flutter test suite (629 passed, 0 skipped, Python required), `flutter analyze` clean,
  `dart format` 168 files 0 changed; Python reference suite 39 tests OK.
- Linux x64 release build rebuilt; native libraries and 22 PDFium/licence notice files verified;
  real rendered GUI observed under dummy Xorg + software OpenGL + Openbox (first-run Help, empty
  and populated Home, History, Results review with real PDF content, F11/Escape under Openbox,
  real X clipboard). The native GTK file picker is blocked by the test sysroot's gdk-pixbuf.
- Android release APK rebuilt (86,018,161 bytes, SHA-256
  `3be0409594658fc89a35c8440a88793ab34de5386403451fcdf4a8a3f08e0041`) with a throwaway test
  key; package `com.examtrainer.examtrainer` 2.0.0 (1), minSdk 24, target 36; libraries in
  `arm64-v8a`/`armeabi-v7a`/`x86_64` and 22 notices verified. Not installed on a device.
- PDF export fallback fonts verified by extraction and rendered-page review; Flutter vs Python
  fixture report compared (4 A4 pages each, same content/order/score; layout and metadata
  differ; no pixel parity claimed).
- Python database upgrade on a real populated folder in the running Linux GUI (backups, WAL,
  rows/notes preserved, source PDF hash unchanged).
- PDFium binaries for Windows x64/arm64, macOS x64/arm64, Linux x64, Android arm64/armv7/x64
  and the iOS XCFramework were checked as downloadable with the pinned release; only Linux x64
  and Android were actually packaged and run here.

Not verified locally (requires other OS/toolchains, signing credentials or physical devices):

- Windows, macOS and iOS builds and the CI matrix (workflow updated; not executed here).
- Real devices/emulators: system pickers, touch/keyboard, Android system Back, iOS lifecycle,
  share/save destinations, large real PDFs on device.
- Native file picker and normal GPU/Wayland/clean-distro desktop behavior on Linux; Windows and
  macOS desktop integration.
- Production signing (Android keystore/AAB, Apple/Windows certificates), installers,
  notarization, store metadata, device data-folder upgrade, and the wider real UNEC PDF corpus
  (one real PDF is available).

See `../RC1_FINAL_VERIFICATION_REPORT.md`, `../ANDROID_MANUAL_QA.md` and `THIRD_PARTY_NOTICES.md`.
`M10_FINAL_REPORT.md` remains the earlier M10 record.

## Layout

- `lib/app/` - application state, routing, root widget, startup error screen.
- `lib/core/` - configuration, data paths, formatters and lightweight error types.
- `lib/pdf/` - PDFium extraction/rendering, verbatim parser, loader/cache and `QuestionBank`.
- `lib/data/` - Drift database, models, DAOs and repositories.
- `lib/services/` - library, sessions, revision, stats, exports, settings, platform, window,
  file-save and task services.
- `lib/controllers/` - screen and flow controllers.
- `lib/ui/theme/`, `lib/ui/widgets/`, `lib/ui/shell/`, `lib/ui/dialogs/`, `lib/ui/screens/` -
  design system, adaptive shell and screens.
- `test/` - unit, widget, golden and PDF parity tests; `integration_test/` - integration tests;
  `tool/` - reference generators and parity tools.
- `assets/fonts/` - bundled fonts and their OFL licence texts.
