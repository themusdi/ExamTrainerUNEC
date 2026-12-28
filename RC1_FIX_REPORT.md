# RC1 Fix Report - Release Blocker Resolution

Date: 2026-12-28. Scope: resolve or reduce the documented RC1 release blockers for Exam
Trainer 2.0.0+1 (Flutter migration). No new product features were added. No tests were deleted
or weakened. No existing user data was modified. No commit, push, publish or distribution was
made. The project is **not declared release-ready**; a separate final release audit is still
required.

The source register is `RELEASE_BLOCKERS.md`; the manual test script is
`RELEASE_QA_CHECKLIST.md`.

Build environment notes:

- The VM was reset during this phase. `/tmp` toolchains and the old build outputs were lost.
  They were recreated from the recorded setup steps: `/tmp/m10sysroot` (Ubuntu 24.04 packages),
  `/tmp/m10android` (JDK 17, Android SDK 36, build-tools 36.0.0, NDK 28.2.13676358, CMake 3.22.1)
  and Flutter 3.50.4. Flutter/Python packages were re-resolved from `pubspec.lock` and
  `requirements.txt`.
- Both release artifacts were rebuilt from the current source. Evidence files are in `/tmp`
  (`/tmp/rc1_*.log`, `/tmp/rc1_linux_home.png`) and may be cleared by a later VM reset; the
  commands and results are recorded below.

## Summary

| ID | Blocker | Original status | Final status |
|---|---|---|---|
| RB-01 | PDFium third-party notices and licensing | Failed (Critical) | **Resolved** (engineering; legal review remains an external step) |
| RB-02 | Python database upgrade and data preservation | High | **Partially resolved** |
| RB-03 | Real UNEC PDF parser compatibility | High | **Unresolved** |
| RB-04 | Android physical-device verification | High | **Unresolved** |
| RB-05 | Windows, macOS and iOS build verification | High | **Unresolved** (CI verification expanded, not run) |
| RB-06 | Linux GUI rendering verification | High | **Unresolved** |
| RB-07 | PDF export compatibility | Medium | **Partially resolved** |
| RB-08 | Android release signing | High | **Partially resolved** |
| RB-09 | M10 verification record accuracy | Medium | **Resolved** |
| RB-10 | Windows/macOS installers, Apple/Windows signing and store metadata | High | **Unresolved** |
| RB-11 | Mobile export and data-folder usability | Medium | **Unresolved** |
| RB-12 | Desktop fullscreen, clipboard and native picker verification | Medium | **Unresolved** |
| RB-13 | Linux bundle portability and packaging | Medium | **Unresolved** |

Additional check requested by the user:

- **Build metadata and application identifiers:** checked and consistent; no change was required.
  Android package `com.examtrainer.examtrainer`, versionName `2.0.0`, versionCode `1`,
  minSdk 24, target/compileSdk 36, label `Exam Trainer`, no `debuggable` flag; Linux application
  ID `com.examtrainer.examtrainer`, window title `Exam Trainer`, launcher `exam_trainer`,
  `version.json` version `2.0.0`, build `1`; iOS/macOS bundle ID
  `com.examtrainer.examtrainer`; Windows CompanyName/ProductName `Exam Trainer`, executable
  `exam_trainer.exe`; root pubspec version `2.0.0+1`.

## Complete checks run after the fixes

| Check | Result | Evidence |
|---|---|---|
| `flutter test` (full available suite, Python required) | **628 passed, 0 skipped, exit 0** in 2:35 | `/tmp/rc1_full_test.log` (`TEST_EXIT=0`) |
| `flutter analyze` | `No issues found!` | `/tmp/rc1_analyze.log` |
| `dart format --output=none --set-exit-if-changed lib test integration_test tool` | 168 files, 0 changed, exit 0 | `/tmp/rc1_format.log` |
| Python reference `unittest` | `Ran 39 tests in 10.328s`, `OK` | `/tmp/rc1_python_tests.log` (venv `/tmp/rc1venv`) |
| PDFium notice verification | PASS for repository, Linux bundle and Android APK | `python3 tool/verify_pdfium_notices.py --all` |
| Linux release build | exit 0; `build/linux/x64/release/bundle`, 41 MB | `/tmp/rc1_build_linux.log` |
| Android release build with `REQUIRE_RELEASE_SIGNING=1` and temporary test key | exit 0; APK 86,018,161 bytes | `/tmp/rc1_build_android.log` |

The full suite ran with `PYTHON=/usr/bin/python3` and `EXAM_TRAINER_REQUIRE_PYTHON=1`. The two
Python cross-runtime tests and the 1500-question tests all ran; no test was skipped.

---

## RB-01 - PDFium third-party notices and licensing

- **Original status:** Failed (Critical). No PDFium licence/third-party notices in the repository
  or artifacts.
- **Changes made:**
  - Identified the exact distribution: `bblanchon/pdfium-binaries` release tag `chromium/8125`,
    `PDFium 158.0.8125.0` (PDFium branch `chromium/8125`), release commitish
    `4bdb7acd45b39ef6a7fc2a5b4c83f0398e45c9a6`, published 2026-10-26; build flags in
    `args.gn.txt` (`pdf_enable_v8=false`, `pdf_enable_xfa=false`, release shared library).
    The app pins it through `pdfium_dart 0.4.5`.
  - Downloaded the exact release archives used by the build (`pdfium-linux-x64.tgz` SHA-256
    `e1c3ce6e...e7d6659`; `pdfium-android-arm.tgz` `ac4ac531...dbf7da`;
    `pdfium-android-arm64.tgz` `0495e571...f097b4`; `pdfium-android-x64.tgz`
    `bd68707f...354e41`). These archives contain the upstream-generated `licenses/` directory
    and top-level `LICENSE`.
  - Copied all notices unmodified (no text invented or reconstructed) into
    `flutter/third_party/pdfium/`: 21 licence files (union of Linux and Android: PDFium, FreeType,
    libjpeg-turbo, OpenJPEG, LCMS2, zlib, libpng, ICU, HarfBuzz, Abseil, Highway,
    simdutf, dragonbox, fast_float, AGG, LLVM libc; Android adds catapult, cpu_features,
    libunwind), `LICENSE.pdfium-binaries.txt` (MIT packaging licence), `VERSION.txt`,
    `args.gn.txt`, `README.md`, and `manifest.json` with archive/file SHA-256 values and
    per-platform file lists.
  - Copied the notices into Flutter assets at `flutter/assets/licenses/pdfium/` and declared
    `assets/licenses/pdfium/` in `flutter/pubspec.yaml`.
  - Added `flutter/tool/verify_pdfium_notices.py`. It checks the repository files against
    `manifest.json`, verifies byte equality of asset copies, and checks the notice assets inside
    Linux, Windows, macOS, iOS and Android artifacts.
  - Updated `.github/workflows/flutter.yml` so every build target runs the notice verification
    step before artifact upload.
  - Updated `flutter/THIRD_PARTY_NOTICES.md` with the exact distribution, notice location,
    attribution/redistribution obligations, and the existing external legal-review caveat.
- **Evidence:**
  - Repository notices PASS: 21 licence files + packaging licence.
  - Rebuilt Linux bundle PASS: `data/flutter_assets/assets/licenses/pdfium/` has 22 files
    (21 licences + `LICENSE.pdfium-binaries.txt`); launcher SHA-256
    `de95497524de245e91f0241bc36d414483520974e9fca41f830acd2b92068bd4`; bundle 41 MB.
  - Rebuilt Android APK PASS: 86,018,161 bytes, SHA-256
    `3be0409594658fc89a35c8440a88793ab34de5386403451fcdf4a8a3f08e0041`; APK contains
    `assets/flutter_assets/assets/licenses/pdfium/` with all 22 files, including `pdfium.txt`,
    `catapult.txt`, `cpu_features.txt`, `libunwind.txt`, `freetype.txt`, etc. The three ABIs still
    contain `libpdfium.so` (arm64 6,598,376 bytes).
  - `python3 tool/verify_pdfium_notices.py --all` returns PASS for repository, Linux and Android.
- **Tests performed:** `flutter build linux --release`; `flutter build apk --release`; notice
  verification script; full Flutter suite; Python reference suite.
- **Final status:** **Resolved** for repository, assets, artifacts and documentation. Legal
  sufficiency for a public store release is an external organizational review; no legal review
  was performed in this environment and no notice was reconstructed.

## RB-02 - Python database upgrade and data preservation

- **Original status:** High. Python interop tests skipped without `.venv`; no real populated-data
  upgrade test; WAL-unavailable fallback not exercised.
- **Changes made:**
  - `flutter/test/m3_test_utils.dart`: `pythonPath()` now checks `EXAM_TRAINER_PYTHON`, then
    `PYTHON`, then project/parent `.venv` with Windows `Scripts\python.exe` and Unix
    `bin/python`/`bin/python3`. Setting `EXAM_TRAINER_REQUIRE_PYTHON=1` turns a missing
    interpreter into a test failure instead of a skip.
  - `.github/workflows/flutter.yml`: test job sets up Python 3.12 and runs `flutter test` with
    `PYTHON=python` and `EXAM_TRAINER_REQUIRE_PYTHON=1`, so cross-runtime tests cannot skip
    silently in CI.
  - `flutter/lib/data/database.dart`: found and fixed a real WAL fallback bug. On a filesystem
    where WAL is unavailable, SQLite returns `delete` from `PRAGMA journal_mode=WAL` instead of
    throwing. The old code only caught exceptions and left `journalModeWarning` null. `open` now
    reads the returned journal mode, verifies `wal`, falls back to `DELETE` if needed, and records
    a clear warning when either mode fails. Added an optional `sqlite3` resolver parameter for
    testing.
  - Added tests in `flutter/test/data/database_migration_test.dart`:
    1. **End-to-end Python data folder upgrade:** a Python process creates a populated data
       folder with two real PDF files, two categories, two PDF rows, settings, question state
       (note with `✔`, favourite, difficult, marked, wrong counter, mistake list), one exam with
       three answers, and an unfinished session snapshot. Dart opens it with the production
       startup path (`AppDatabase.open` with cutover backup, then `autoBackup`). The test verifies
       every row/value, unchanged PDF bytes, WAL mode, exactly one `before-flutter` backup and one
       `auto` backup, no second `before-flutter` backup on reopen, and that Python can read both
       the live database and the backup with all data and `user_version=1` intact.
    2. **WAL-unavailable filesystem:** opens a DELETE-mode database copy through the
       `unix-dotfile` VFS (where WAL is unsupported). Verifies the warning is set, actual journal
       mode is `delete`, existing data is readable, writes succeed, a backup is created and
       readable, and the database remains usable.
- **Evidence:**
  - `flutter test test/data/database_migration_test.dart` passed **23/23** (including the new
    tests) during development; full suite passed 628 with 0 skipped (`/tmp/rc1_full_test.log`).
  - Full suite includes the two previously skipped Python tests with `PYTHON=/usr/bin/python3`.
  - Logs: `/tmp/rc1_full_test.log`, `/tmp/rc1_python_tests.log`.
- **Tests performed:** full Flutter suite; targeted database migration test; Python reference
  suite (39 OK); format/analyze.
- **Final status:** **Partially resolved.** The test runner/skip issue, WAL silent-fallback bug,
  real Python-created data-folder preservation and backup/readback are fixed and verified at the
  data/startup path level. Not verified: opening the populated folder through the rendered Linux
  GUI/Android/iOS device, a real schema v1→v2 migration (only v1 exists), and WAL fallback on a
  real FAT32/network/mobile filesystem.

## RB-07 - PDF export compatibility

- **Original status:** Medium. Exporter loaded only NotoSans Regular/Bold, so symbols/emoji
  outside Noto Sans could render as boxes.
- **Changes made:**
  - `flutter/lib/services/export/report_pdf_exporter.dart` now loads the same bundled fallback
    fonts as the UI: NotoSansSymbols2, NotoSansSymbols, NotoEmoji, NotoSansMath, and passes them
    to `pw.ThemeData.withFont(fontFallback: ...)`. Azerbaijani text still uses NotoSans.
  - Added a regression test in `flutter/test/services/m10_report_export_test.dart` that exports a
    note containing `✔ ✘ ⚑ ★` and `∑ √ ≤`, checks that the symbol/math fallback fonts are embedded
    in the PDF and that `✔`, `★`, `∑` extract correctly. Existing report structure and
    Azerbaijani tests remain unchanged and pass.
- **Evidence:**
  - `flutter test test/services/m10_report_export_test.dart`: 3/3 passed.
  - Full suite: 628 passed, 0 skipped.
- **Tests performed:** targeted report export tests; full Flutter suite; analyze/format.
- **Final status:** **Partially resolved.** Symbol/math/emoji fallback and Azerbaijani extraction
  are fixed and tested on Linux x64. Not verified: real-session exports with images/formulas
  viewed on another platform, mobile save destinations, and screen-reader/print checks. The
  documented page-break and metadata differences from the Python Pillow report remain accepted
  differences unless the owner changes the layout.

## RB-08 - Android release signing

- **Original status:** High. Release build fell back to `android/app/debug` signing; no release
  keystore.
- **Changes made:**
  - Reviewed `flutter/android/app/build.gradle.kts`: it already supports `android/key.properties`
    or `ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
    `ANDROID_KEY_PASSWORD`, and throws when `REQUIRE_RELEASE_SIGNING=1` without a key. No source
    change was needed.
  - Added optional CI signing configuration in `.github/workflows/flutter.yml` for Android: if
    repository secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`,
    `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` are set, CI decodes the keystore to
    `$RUNNER_TEMP`, sets the four env vars and `REQUIRE_RELEASE_SIGNING=1`. Without secrets the
    internal CI artifact remains debug-signed and not publishable.
  - Created a throwaway keystore only in `/tmp/rc1-signing/test-release.jks` and several times
    built the release APK with `REQUIRE_RELEASE_SIGNING=1`.
- **Evidence:**
  - Build exit 0 (`/tmp/rc1_build_android.log`); APK 86,018,161 bytes; SHA-256
    `3be0409594658fc89a35c8440a88793ab34de5386403451fcdf4a8a3f08e0041`.
  - `apksigner verify --print-certs`: valid signature by `CN=Exam Trainer RC1 Test Key,
    O=Exam Trainer`, certificate SHA-256
    `327507781217d7b6ee557ab9b62a083621ea502170887a480dff838e50d5182b`; not the Android
    Debug certificate. Manifest has no `debuggable` flag.
  - `aapt dump badging`: package `com.examtrainer.examtrainer`, versionName `2.0.0`,
    versionCode `1`, minSdk 24, target/compileSdk 36, label `Exam Trainer`.
  - The throwaway keystore is in `/tmp` only and is not in the repository or workspace.
    **This test-signed APK must not be published.**
- **Tests performed:** release APK build with `REQUIRE_RELEASE_SIGNING=1`; signature
  verification; manifest/badging inspection; notice verification; full suite.
- **Final status:** **Partially resolved.** The signing configuration and guard were exercised
  with a throwaway key and the APK is no longer Android-Debug-signed. Not verified: production
  keystore ownership, Play Store upload keys, AAB build, and install/upgrade from an old debug or
  previous release build. CI signing path is configured but not executed.

## RB-09 - M10 verification record accuracy

- **Original status:** Medium. M10 documents claimed the 2 skipped tests were the 1500-question
  tests; the recorded log shows they were the two Python cross-runtime database tests.
- **Changes made:**
  - Corrected `M10_FINAL_REPORT.md` (lines 39-45, 128, 140-141, 204-209, 324) to name the Python
    cross-runtime tests, record the 22/22 targeted rerun, and state that the 1500-question test
    ran and passed because `test/pdf_large/sample_1500.pdf` exists.
  - Corrected `M10_RELEASE_NOTES.md` and the M10 section of `FLUTTER_MIGRATION_LOG.md` with the
    same facts.
  - Made the Python path configurable/required as described in RB-02, and updated CI to run all
    tests with Python available.
- **Evidence:** corrected text in the three files; current full run has 628 passed, 0 skipped
  (`/tmp/rc1_full_test.log`); targeted Python tests pass.
- **Tests performed:** full Flutter suite; Python reference suite; analyze/format.
- **Final status:** **Resolved.**

## RB-03 - Real UNEC PDF parser compatibility

- **Original status:** High, Unresolved. Only one real PDF was available.
- **Changes made:** none to product code. Documented the exact additional sample set and coverage
  procedure below.
- **Evidence:** repository has `example/UNEC__1766473181.pdf` only; `flutter/test/fixtures/pdf/`
  has 21 synthetic fixtures; no new real PDFs were available in this environment.
- **Tests performed:** none new for real PDFs; existing synthetic/real-baseline tests still pass
  in the full suite.
- **Final status:** **Unresolved.** See "Real UNEC PDF sample requirements" below.

## RB-04 - Android physical-device verification

- **Original status:** High, Unresolved. No device or emulator.
- **Changes made:** none to product code; manual instructions are in `RELEASE_QA_CHECKLIST.md`
  (Android bullet updated to describe test-key/debug signing). No device result was simulated.
- **Evidence:** no Android device or emulator was available; only APK build and static/artifact checks.
- **Tests performed:** none on hardware.
- **Final status:** **Unresolved.**

## RB-05 - Windows, macOS and iOS build verification

- **Original status:** High, Unresolved. No local builds and CI not executed.
- **Changes made:**
  - `.github/workflows/flutter.yml` now runs `tool/verify_pdfium_notices.py` for Linux, Windows,
    macOS, iOS and Android artifacts in the build matrix, in addition to the existing build and
    upload steps.
  - Added Python setup and required cross-runtime tests to the CI test job.
  - Added optional Android signing secret wiring.
  - No Windows/macOS/iOS build was possible in this Linux VM; no result was simulated.
- **Evidence:** workflow YAML reviewed; no CI run evidence exists in this environment; no
  `flutter/build/windows`, `flutter/build/macos`, `flutter/build/ios` directories.
- **Tests performed:** none for those targets locally.
- **Final status:** **Unresolved** (CI verification is configured but not executed; Swift runner
  code remains uncompiled).

## RB-06 - Linux GUI rendering verification

- **Original status:** High, Unresolved. Xvfb screenshot was black; OpenGL failed.
- **Changes made:** none to product code. Rebuilt the Linux bundle and tried again with the
  restored Xvfb/software EGL stack (`LIBGL_ALWAYS_SOFTWARE=1`, Mesa llvmpipe, working Xvfb
  display 1280x900 via a path fix for `xkbcomp`; `eglinfo` shows the X11 EGL platform using
  llvmpipe).
- **Evidence:** the rebuilt app still logs `Failed to create OpenGL context: No GL implementation
  is available`; `/tmp/rc1_linux_home.png` is 1280x900 but fully black (sampled mean RGB
  0,0,0, max 0). The app did create the data folder (`exam_trainer.db`, `-wal`, `-shm`,
  `backups/`, `cache/`). No rendered GUI was observed.
- **Tests performed:** release build; launch under Xvfb; screenshot check; full suite.
- **Final status:** **Unresolved** in this VM. Needs a desktop session with working GL/GTK.

## RB-10 - Windows/macOS installers, Apple/Windows signing and store metadata

- **Original status:** High, Unresolved. No credentials, installers or store metadata.
- **Changes made:** none possible; CI signing hooks added only for Android. Manual distribution
  steps remain in `flutter/README.md` and `M10_FINAL_REPORT.md`.
- **Evidence:** no certificates, provisioning profiles, MSI/DMG, notarization or store listings.
- **Tests performed:** none.
- **Final status:** **Unresolved.**

## RB-11 - Mobile export and data-folder usability

- **Original status:** Medium, Unresolved. No device observation.
- **Changes made:** none to product code; QA checklist sections M and P retain exact steps for
  finding exported files and opening data folders. No device result was simulated.
- **Evidence:** no Android/iOS device or simulator; existing unit/widget tests unchanged.
- **Tests performed:** none on device.
- **Final status:** **Unresolved.**

## RB-12 - Desktop fullscreen, clipboard and native picker verification

- **Original status:** Medium, Unresolved. Mocked tests only.
- **Changes made:** none to product code; manual cases remain in `RELEASE_QA_CHECKLIST.md`
  section P. No real desktop GUI rendering was available (RB-06).
- **Evidence:** no real F11/Escape, clipboard, native dialog or file-manager run on Windows,
  macOS or Linux desktop.
- **Tests performed:** existing mocked/widget tests pass in the full suite; no new real-desktop
  tests.
- **Final status:** **Unresolved.**

## RB-13 - Linux bundle portability and packaging

- **Original status:** Medium, Unresolved. Build used a local Ubuntu 24.04 sysroot; no clean
  distro test or package format.
- **Changes made:** none to packaging. Rebuilt the 41 MB bundle with the same local sysroot;
  verified bundled notices and hashes.
- **Evidence:** bundle exists; no clean-machine/older-glibc test; no AppImage/.deb/Flatpak.
- **Tests performed:** release build; notice verification; full suite.
- **Final status:** **Unresolved.**

---

## Environment-dependent verification and manual plan

### What CI can verify (configured, not yet executed here)

The expanded `.github/workflows/flutter.yml` can verify:

- Formatting, analysis, and the full Flutter test suite on Ubuntu, with Python 3.12 present and
  the cross-runtime database tests required (`EXAM_TRAINER_REQUIRE_PYTHON=1`).
- Release builds and packaging for Linux x64, Windows x64, macOS, iOS (`--no-codesign`) and
  Android across the five-target matrix.
- Presence of the bundled PDFium notice assets in every built artifact via
  `tool/verify_pdfium_notices.py` (Linux bundle, Windows folder, macOS `.app`, iOS `.app`, APK).
- Linux native library presence (`libpdfium.so`, `libsqlite3.so`,
  `libpdfrx_pdfium_gate.so`, `libwindow_manager_plugin.so`) and artifact upload.
- Optional Android release signing when repository secrets are configured; otherwise the CI APK
  is debug-signed and remains internal-only.

CI cannot verify: real rendered UI, window manager/fullscreen behavior, native file pickers,
clipboard, Android Back/lifecycle, physical-device touch/performance/memory, real mobile save
destinations, Windows Authenticode/macOS Gatekeeper/notarization, App Store/Play upload, or
real UNEC corpus quality. Those need the manual checklist on real machines/devices.

### Manual test instructions for unavailable hardware

- **Windows x64:** on a Windows machine with Visual Studio 2022 C++ workload, run
  `flutter build windows --release` in `flutter/` (or download the `exam-trainer-windows` CI
  artifact). Run sections A-P of `RELEASE_QA_CHECKLIST.md`, with emphasis on P1-P3 (fullscreen,
  shortcuts, native dialogs/open-folder), C:-data path `%APPDATA%\ExamTrainer`, and section N
  with a copied Python data folder. Record Pass/Fail/Blocked with screenshots and paths.
- **macOS:** on a Mac with Xcode/CocoaPods, run `flutter build macos --release` (or CI artifact).
  Smoke-test the unsigned/developer build, the Swift `openFolder` channel, app sandbox pickers,
  `~/Library/Application Support/ExamTrainer`, and sections A-P. Signing/notarization needs an
  Apple team and Developer ID; mark those cases Blocked until credentials exist.
- **iOS:** on a Mac with Xcode, run `flutter build ios --release --no-codesign` (or CI artifact)
  for build verification. Device/simulator behavior needs an iOS device/simulator plus a team
  and provisioning profile; run sections A-P that apply (no desktop F11/native dialogs), check
  Files app export location, lifecycle/backgrounding and rotation. Do not mark pass without an
  observed device run.
- **Android physical device:** enable USB debugging, `adb install -r
  flutter/build/app/outputs/flutter-apk/app-release.apk` (use a test-signed/debug build only for
  internal testing; never publish the throwaway-key APK). Run sections A-P, especially B7/B8
  (SAF import copy and large PDF), E5/E6 (Back and backgrounding), M5/P6 (export discovery),
  C/D/F/G/H/I/J/K/L responsiveness, and record device model, Android version, ABI, timing and
  memory observations. A second emulator/ABI device is recommended.
- **Linux desktop:** run `flutter/build/linux/x64/release/bundle/exam_trainer` with
  `EXAM_TRAINER_DATA=/tmp/qa_data` on a desktop session with working OpenGL (or a documented
  Wayland/X11 setup). Run sections A-P including F11/Escape, native dialogs, clipboard,
  `xdg-open` and fonts. This VM could not render pixels; do not treat the Xvfb window creation as
  a visual pass.

### Real UNEC PDF sample requirements

Current coverage: one real PDF (`example/UNEC__1766473181.pdf`, 166 pages, 700 questions, 8.9 MB)
plus 21 synthetic fixtures. R-01 calls for at least 10 real UNEC PDFs in total. At least **9
additional real, non-synthetic PDFs** are needed, chosen to cover these categories (at least one
per category, more where available):

| Category | Minimum sample coverage |
|---|---|
| Different producer/export tool | Word/Google Docs/LaTeX/InDesign or scanned export; different PDF writer versions |
| Fonts/text | Different embedded/subset/Type0/CID fonts, ligatures, Azerbaijani (`ə ğ ı İ ö ş ü ç`) and unusual punctuation; at least one with hyphenated line ends and one with rotated text |
| Layout | Two-column or mixed layout, tables/formulas, crop/media boxes, 90/180/270-degree rotated pages, unusual question/option numbering |
| Images/formulas | Inline images, image-based formulas, missing/placeholder image handling |
| Scanned or image-only PDF | One scanned exam (text may be absent or OCR-based) and one ordinary PDF with no questions |
| Encrypted/damaged | One password-protected PDF and, if available, one truncated/corrupt PDF (use copies; never test on originals) |
| Size/scale | One very large real exam (for example >300 pages or >1500 questions) and one very small exam |
| Duplicate/renamed | Same content under a different filename and a different content with the same filename |

For each new PDF: record file name, SHA-256, page count, producer/font summary and expected
question count; run the unmodified Python parser to produce the reference dump (lines, items,
questions, options, images, fingerprints) and cache; run the same file through the Dart parser
and compare text/order/options/fingerprints and rendered image crops; add the fixture and a
repeatable parity test under `flutter/test/` (with a documented size limit for the repository);
record any accepted differences. Do not use synthetic fixtures as a substitute, and obtain
permission before redistributing real exam content. Until these samples exist, RB-03 stays
Unresolved.

## Final statement

This phase resolved the Critical licensing/notice blocker and the test-evidence blocker,
partially resolved the Python data/WAL, PDF export fallback and Android signing items, and
documented the CI/manual path for platform and corpus gaps. The project is **still not
release-ready**: RB-03 to RB-06, RB-10 to RB-13, and production signing/device verification
remain open. A separate final release audit must re-check the status before any distribution.
