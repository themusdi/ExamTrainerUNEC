# RC1 Audit Report - ExamTrainerUNEC Flutter migration

Date: 2026-12-27. Type: evidence-based final audit of M0-M10 for Release Candidate 1. No
features were added, no code was fixed, and no commit, push, publish or user-data change was
made. Findings are prioritized in `RELEASE_BLOCKERS.md`; the manual test script is
`RELEASE_QA_CHECKLIST.md`.

Audit environment: Linux x64 VM with Flutter 3.50.4 / Dart 3.14.4, local Ubuntu 24.04 sysroot,
Android SDK 36 / build-tools 36.0.0 / NDK 28.2.13676358 / JDK 17, `/tmp/m10venv` Python
environment. No MSVC, Xcode, macOS, physical device, emulator or release keystore.

## Overall verdict

**Not release-ready.** The implementation is feature-complete at code/test level and the Linux
and Android release artifacts match most M10 claims. Release blockers remain in licensing,
real-platform verification, signing, real-corpus coverage and documented test evidence.

No application-code regression was observed during this audit. The failed items below are
release-readiness/evidence failures; they are not claims that the app crashes.

## Phase 1 - Verification of M10 claims

Every major claim in `M10_FINAL_REPORT.md` was checked against source, artifacts, logs and
reruns.

| M10 claim | Audit evidence | Status |
|---|---|---|
| All M0-M10 features are implemented | `flutter/lib` contains the documented screens/services; 52 test files and one integration test exist; no source change was made in this audit. Platform behavior on real devices/OSes remains unverified. | Verified at code/test level; platform runtime Not verified |
| `flutter test`: 623 passed, 2 skipped | `/tmp/m10_full_test.log` ends with `02:30 +623 ~2: All tests passed! EXIT:0`. **The report's explanation of the 2 skips is wrong:** log lines 407 and 410 show `Python virtualenv not available` for the two Python cross-runtime database tests. The 1500-question test ran because `flutter/test/pdf_large/sample_1500.pdf` exists (log lines 740+). A targeted rerun with temporary `.venv -> /tmp/m10venv` passed `test/data/database_migration_test.dart` 22/22. | Partially verified / evidence error (RB-09) |
| `flutter analyze` clean | Reran in this audit: `No issues found!` | Verified |
| Format check clean (168 files, 0 changed) | Reran: `Formatted 168 files (0 changed)`. | Verified |
| Python reference suite: 39 tests OK | Reran `/tmp/m10venv/bin/python -m unittest discover -s tests`: `Ran 39 tests in 11.585s OK`. | Verified |
| Linux x64 release bundle built; 41 MB; listed libraries, fonts and hash | Bundle exists: 41 MB, `exam_trainer` SHA-256 `de95497524de245e91f0241bc36d414483520974e9fca41f830acd2b92068bd4`; all listed libraries, fonts, OFL files, `NOTICES.Z` and `NativeAssetsManifest.json` are present. Launcher size 24 KB, `libapp.so` 9.2 MB, PDFium 7.7 MB, SQLite 1.8 MB. | Verified |
| Linux runtime created window and data folder; pixels not rendered | `/tmp/m10_artifacts/linux_home.png` is 1280x900 but completely black (mean RGB 0,0,0; extrema 0,0). The M10 log/report already says OpenGL failed. Window geometry/data creation claims remain supported by the M10 run evidence; no rendered GUI evidence exists. | Partially verified; GUI rendering Failed/Not verified (RB-06) |
| Android release APK built; 86.0 MB; package id, version, ABIs, libraries, NOTICES | APK exists (82 MiB / 86.0 MB), SHA-256 `13d55cc533ed36fc50ad08e7d270a9f56f700aeff5cd6b8e9de97752d38a4fc5`; `aapt` reports package `com.examtrainer.examtrainer`, versionName 2.0.0, versionCode 1, minSdk 24, target/compileSdk 36; arm64-v8a, armeabi-v7a and x86_64 each contain PDFium, gate, SQLite and Flutter/Dart libraries; `NOTICES.Z` (105,127 bytes) and fonts are present. | Verified |
| Android APK is debug-signed and not publishable | `apksigner verify --print-certs`: `CN=Android Debug`, SHA-256 `cd17f55f511ade752c22c6f8a5fa58c53ec35114947a7a27279316c1833f7455`; v2 signature valid; no `android:debuggable` flag in the manifest tree. | Verified; release signing Blocker RB-08 |
| Windows, macOS and iOS were not built/run; CI configured only | No `flutter/build/windows`, `flutter/build/macos`, `flutter/build/ios`; no CI run evidence; workflow YAML exists. | Verified as a limitation; Not verified for release (RB-05) |
| PDFium downloads/checksums pinned and platforms available | `pdfium_dart-0.4.5/lib/src/pdfium_archive_integrity.dart` pins release `chromium%2F8125` and 13 SHA-256 archive hashes; Linux and Android artifacts contain PDFium from the hook. This audit did not re-fetch the release URLs for other platforms (M10 reported HTTP 200 checks only). | Partially verified (Linux/Android packaged; other platform builds not run) |
| PDFium functional parity passes: 21 fixtures, real UNEC 166 pages/700 questions, 13 pixel-identical crops | 21 PDF fixtures exist in `test/fixtures/pdf`; real PDF `example/UNEC__1766473181.pdf` (8.9 MB) and its reference exist; recorded full-suite run passed all these tests, including the native Linux PDFium baseline. The 1500-question test ran and passed. Only one real PDF is available. | Verified on Linux x64; real-corpus coverage Partially verified (RB-03) |
| Database v1 compatibility, backups and recovery | Dart-side fixture/backup tests pass in the full run. The two direct Python interop tests were skipped in the recorded full run; targeted rerun with the temporary `.venv` passed 22/22. No real populated upgrade through the built app, no real v1->v2 migration exists, and WAL fallback on FAT32/device was not exercised. | Partially verified (RB-02) |
| PDF export comparison: 4 A4 pages both; content/order match; page breaks and metadata differ | `/tmp/m10_artifacts/` contains both PDFs, 8 rendered page PNGs and `compare.txt`: Python 4 pages 513,188 bytes, raster, Title `python_report`; Flutter 4 pages 27,151 bytes, vector NotoSans, Title `Exam results`; MediaBox 595.2x841.92. Report exporter loads only NotoSans Regular/Bold (no symbol/emoji fallback). Comparison uses one synthetic session fixture. | Partially verified (RB-07) |
| Goldens inspected; Results symbols fixed; 13 golden images | `flutter/test/ui/goldens/` has 13 PNGs; `test/ui/golden_fonts.dart` loads the bundled Noto text/symbol/math/emoji fonts; the M10 update regenerated the images and the Results golden shows check/cross/flag/star glyphs. No real app screenshots were available because of the VM OpenGL failure. | Partially verified |
| PDFium third-party notices/licence | `NOTICES.Z` has no PDFium Authors/PDFium binary licence entry (grep count 0 in both Linux bundle and APK); no PDFium licence text is in the repo; `THIRD_PARTY_NOTICES.md` documents the gap. | Failed for release (RB-01) |
| Project is not genuinely release-ready | Confirmed by this audit. | Verified |

### Status groups

**Verified**
- Python reference suite: 39/39 tests pass.
- Current `flutter analyze` and `dart format` checks pass.
- Linux release bundle and Android release APK exist with the reported sizes, hashes, IDs,
  versions, ABIs/libraries, font assets and `NOTICES.Z`.
- Android APK is validly signed with the Android Debug certificate (not a release key) and is
  not marked debuggable.
- The recorded full Flutter suite result (`623 passed, 2 skipped`, exit 0) exists.
- Cross-runtime Python/Dart database migration tests pass 22/22 when Python is made available.
- The 1500-question test fixture is present and the test ran in the recorded run.
- PDFium archive release/checksum file is pinned and Linux/Android PDFium binaries are packaged.
- No development-only Dart package is imported by `lib/` (runtime imports are only runtime
  packages; release artifact is not an app-debug build).

**Partially verified**
- Database compatibility/recovery: Dart tests and targeted Python interop pass; recorded full
  run skipped the interop tests; real populated-app upgrade, rollback and WAL fallback remain.
- PDFium functional parity: strong Linux x64 evidence (21 fixtures, one real PDF, crops/cache/
  errors); no other real PDFs and no Windows/macOS/iOS PDFium runtime.
- PDF report export: content/order/scores match on one synthetic fixture; page breaks/metadata
  differ; no real-session/device/mobile-save/font-edge comparison.
- Visual QA: goldens exist and cover desktop/phone layouts; no real rendered app window.
- Linux runtime: process/window/data creation only; GUI pixels failed.
- PDFium platform availability: checksums/artifacts for Linux/Android confirmed; other platform
  download claims not re-fetched and no artifacts built.

**Not verified**
- Windows, macOS and iOS builds, runtime, signing/notarization and store metadata.
- Android physical-device/emulator behavior (SAF picker, app copy, Back, lifecycle, clipboard,
  touch, save/export destinations, memory/performance).
- Real desktop fullscreen under a WM, native file dialogs, clipboard and open-folder behavior.
- Mobile export discoverability/share flow and iOS Files behavior.
- Real-corpus parser compatibility beyond one UNEC PDF.
- WAL -> DELETE fallback on a WAL-unavailable filesystem and a populated Python-data upgrade
  inside the built app.
- Clean-machine/older-Linux compatibility of the Linux bundle.

**Failed**
- PDFium third-party notice/licence bundle is incomplete (RB-01).
- Linux GUI rendering in this environment (black screenshot; no OpenGL) (RB-06).
- Android release distribution criterion: APK is debug-signed, not a release artifact (RB-08).
- Accuracy of the M10 documentation for skipped tests (RB-09).

## Phase 2 - Release blocker register

Created `RELEASE_BLOCKERS.md` with 13 evidence-based entries:

1. RB-01 PDFium third-party notices and licensing - Critical.
2. RB-02 Python database upgrade and data preservation - High.
3. RB-03 Real UNEC PDF parser compatibility - High.
4. RB-04 Android physical-device verification - High.
5. RB-05 Windows, macOS and iOS build verification - High.
6. RB-06 Linux GUI rendering verification - High.
7. RB-07 PDF export compatibility - Medium.
8. RB-08 Android release signing - High.
9. RB-09 M10 verification record accuracy - Medium.
10. RB-10 Windows/macOS installers, signing and store metadata - High.
11. RB-11 Mobile export and data-folder usability - Medium.
12. RB-12 Desktop fullscreen, clipboard and native picker verification - Medium.
13. RB-13 Linux bundle portability and packaging - Medium.

Each entry includes severity, affected platform/functionality, evidence, reproduction steps,
required fix, and whether it can be verified in this environment.

## Phase 3 - Test artifact verification

### Linux bundle (`flutter/build/linux/x64/release/bundle/`)

- Size: 41 MB. Launcher: `exam_trainer`, 24 KB, SHA-256
  `de95497524de245e91f0241bc36d414483520974e9fca41f830acd2b92068bd4`.
- Native libraries in `lib/`:
  - `libapp.so` 9.2 MB
  - `libflutter_linux_gtk.so` 17 MB
  - `libpdfium.so` 7.7 MB
  - `libsqlite3.so` 1.8 MB
  - `libpdfrx_pdfium_gate.so` 17 KB
  - `libwindow_manager_plugin.so` 62 KB
  - `libscreen_retriever_linux_plugin.so` 24 KB
  - `libfile_selector_linux_plugin.so` 51 KB
- `data/flutter_assets/NativeAssetsManifest.json` maps sqlite3, the PDFium gate and PDFium to
  the bundled shared libraries.
- `data/flutter_assets/version.json`: `{"app_name":"exam_trainer","version":"2.0.0",
  "build_number":"1","package_name":"exam_trainer"}`.
- Fonts and OFL files: Noto Sans Regular/Bold, Noto Sans Symbols, Noto Sans Symbols 2,
  Noto Sans Math, Noto Emoji and four OFL text files are present.
- `data/flutter_assets/NOTICES.Z` is gzip (103 KB), contains package licence entries including
  material_ui, drift, sqlite3, pdf, pdfium_dart, pdfium_flutter, file_selector, window_manager
  and screen_retriever. It does **not** contain a PDFium Authors/PDFium binary licence entry.
- `ldd` in the base environment reports GTK/Pango/Cairo/GLib libraries "not found" because they
  are in the local `/tmp/m10sysroot`; the bundle expects a GTK 3 desktop runtime on the target
  system. This is a clean-machine/portability check item (RB-13), not a missing bundled plugin.

### Android APK (`flutter/build/app/outputs/flutter-apk/app-release.apk`)

- Size: 86.0 MB (82 MiB); SHA-256
  `13d55cc533ed36fc50ad08e7d270a9f56f700aeff5cd6b8e9de97752d38a4fc5`.
- `aapt dump badging`: package `com.examtrainer.examtrainer`, versionCode 1, versionName 2.0.0,
  minSdk 24, targetSdk 36, compileSdk 36, label `Exam Trainer`.
- Permissions: only the auto-generated `com.examtrainer.examtrainer.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`;
  no internet, storage or camera permission.
- ABIs and native libraries (each ABI has all four):
  - arm64-v8a: `libpdfium.so` 6,598,376; gate 8,968; `libsqlite3.so` 1,762,768; plus `libapp.so`, `libdartjni.so`, `libflutter.so`.
  - armeabi-v7a: `libpdfium.so` 4,324,288; gate 6,180; `libsqlite3.so` 1,735,492; plus Flutter/Dart libraries.
  - x86_64: `libpdfium.so` 6,886,848; gate 8,456; `libsqlite3.so` 1,752,616; plus Flutter/Dart libraries.
- Assets: `NOTICES.Z` 105,127 bytes, all Noto font and OFL files present.
- Manifest tree has no `android:debuggable` flag. `apksigner verify` shows a valid v2 signature
  by one signer: `CN=Android Debug`, certificate SHA-256
  `cd17f55f511ade752c22c6f8a5fa58c53ec35114947a7a27279316c1833f7455` - debug signing, clearly
  not a release key.
- Development-only dependencies: `lib/` imports only runtime packages (flutter, material_ui,
  path, pdfium_flutter, pdf, path_provider, file_selector, ffi, drift, crypto,
  window_manager, screen_retriever) and `pubspec.yaml` keeps test/build tools under
  `dev_dependencies`. No dev-only package is imported by `lib/`. The Flutter `NOTICES.Z` still
  lists licence text for dev packages (for example drift_dev) because Flutter collects package
  notices; this is licence text, not proof of a runtime dependency. No development-only runtime
  requirement was found in the artifacts.

## Phase 4 - Manual QA checklist

Created `RELEASE_QA_CHECKLIST.md` with sections A-P and 109 concrete cases: first launch, PDF
import, exam setup, all six modes, autosave/recovery, results/review, library/bookmarks,
revision, history, statistics, settings, help, PDF export, database migration, restart/data
recovery, desktop/mobile platform integration and a sign-off page. It includes data-safety
instructions (use a disposable test data folder; never test on real user data) and what
evidence to capture.

## Key audit conclusions

- The M10 artifacts (Linux bundle, Android APK) are real and match the reported sizes, hashes,
  identifiers, versions, ABIs and libraries.
- The M10 report is mostly honest about limitations, but its claim that the 2 skipped tests
  were the large-bank tests is incorrect. The full recorded run did not execute the Python
  cross-runtime database tests; a targeted rerun with a temporary virtualenv passed them.
- Licensing (PDFium third-party notices) is a Critical release blocker.
- The highest engineering-verification gaps are the absence of Windows/macOS/iOS builds and CI
  execution, no physical Android/iOS testing, no working Linux GUI rendering in this VM, no
  real-corpus validation beyond one PDF, and debug-only Android signing.
- No release readiness is claimed. Close the Critical/High items in `RELEASE_BLOCKERS.md` with
  evidence before RC2/release.

## Files created/updated by this audit

- `RELEASE_BLOCKERS.md` (new)
- `RELEASE_QA_CHECKLIST.md` (new)
- `RC1_AUDIT_REPORT.md` (new)
- `FLUTTER_MIGRATION_LOG.md` (RC1 audit section appended)

No application source, test, build configuration or existing user data was changed. A temporary
`.venv` symlink to `/tmp/m10venv` was created only to run the targeted database tests and was
removed immediately afterward. No commit or push was made.
