# M10 Final Report - Platform hardening and release readiness

Date: 2026-12-27. Project: Exam Trainer 2.0.0+1 (Flutter rewrite in `flutter/`).
Scope: M10 of `FLUTTER_MIGRATION_PLAN.md`. No commit, push, publish or distribution was made.
The Python reference implementation was not changed; pre-existing worktree modifications
outside `flutter/` were left untouched.

Environment used for verification: Linux x64 VM, Flutter 3.50.4 / Dart 3.14.4, local Ubuntu
24.04 sysroot (`/tmp/m10sysroot`, clang 18.1.3, cmake 3.28.3, ninja 1.11.1, GTK/X11 dev and
runtime, EGL/llvmpipe, Xvfb), Android SDK platform 36, build-tools 36.0.0, NDK 28.2.13676358,
CMake 3.22.1, JDK 17 (`/tmp/m10android`). There is no MSVC, Xcode, macOS, signing key,
physical device or emulator in this environment.

## 1. Final feature-completion status

All planned Flutter milestones M0-M10 are implemented. No product feature or redesign was added
in M10.

| Area | Status | Evidence / notes |
|---|---|---|
| PDFium extraction, layout reconstruction, verbatim parser, fingerprints | Complete | M1 parity corpus (21 fixtures) and real UNEC baseline pass; see section 4 |
| PDF loader, Python-compatible gzip cache, QuestionBank previews/blocks/crops, bounded caches | Complete | M2 tests, Python cache both directions, 13 pixel-identical crops |
| SQLite/Drift schema, Python v1 compatibility, migrations/backup/recovery, library/session/revision/stats/export/settings services | Complete | M3 tests and M10 rerun; see section 5 |
| Design system, adaptive shell, dialogs, keyboard/focus framework, task strip | Complete | M4 tests and goldens |
| Home, Setup, import, snapshot guard/resume | Complete | M5 tests and goldens |
| Exam screen, six modes, timer, autosave, fullscreen setting, Back/leave flows | Complete | M6 tests and goldens |
| Results/Review, PDF/CSV/JSON/clipboard exports, History review | Complete | M7/M8 tests; PDF comparison in section 7 |
| Library, Revision, Bookmarks, History, Statistics, Settings, Help | Complete | M8/M9 tests and goldens |
| Desktop window management (size/minimum/clamp/center/fullscreen) | Complete in code | `WindowManagerService`; mocked window tests pass; real WM run not verified |
| Startup failure UI, portable mode, mobile PDF import copy, mobile export fallback, platform folder opening | Complete in code | M10 tests; real devices not exercised |
| Bundled symbol/emoji/math fonts for UI glyphs | Complete | Fonts/OFL assets bundled; golden font loader updated; Results tofu fixed |
| Release documentation, notices, release notes, final report | Complete | `flutter/README.md`, root `README.md`, `flutter/THIRD_PARTY_NOTICES.md`, `M10_RELEASE_NOTES.md`, this report |

Deliberate/documented behavior notes (not silent changes): mobile PDF import stores an
app-owned SHA-256 copy and relink re-copies; mobile "Open data folder" is unsupported and shows
the path; mobile export falls back to app storage when no save dialog exists (no share sheet);
startup failure shows `StartupErrorApp`; PDF report export is vector with Noto Sans only.

Test totals after M10: `flutter test` **623 passed, 2 skipped**, `flutter analyze` clean,
`dart format --output=none --set-exit-if-changed lib test integration_test tool` clean
(168 files checked, 0 changed in the final run). Correction (RC1 audit): the 2 skipped tests
were the two Python cross-runtime database tests (`Python virtualenv not available`), not the
1500-question test. The 1500-question test ran and passed because
`test/pdf_large/sample_1500.pdf` exists. A targeted rerun of
`test/data/database_migration_test.dart` with a temporary `.venv` passed 22/22. No existing
test was removed, disabled or weakened. Python reference suite: **39 tests OK**.

## 2. Platform-by-platform verification table

Status legend: **Built** = actual release build completed and artifact inspected; **Ran** =
executed; **Config only** = configuration/source reviewed, not built or executed; **Tests only**
= covered by Dart unit/widget tests, not by a real platform/device run; **Not verified** = no
local evidence.

| Criterion | Windows | macOS | Linux | Android | iOS |
|---|---|---|---|---|---|
| Build configuration | Config only (CMake, Runner.rc, `exam_trainer.exe`, CI) | Config only (Xcode project, AppInfo, deployment 12.0, CI) | **Built** x64 release | **Built** release APK | Config only (Xcode project, deployment 15.0, CI, `--no-codesign`) |
| Actual build / run | Not built, not run | Not built, not run | Built; process launched under Xvfb (pixels not rendered) | Built APK; not installed/run | Not built, not run |
| PDFium integration | Download URL/pinned checksum verified; not packaged | Download URL/pinned checksum + XCFramework URL verified; not packaged | **Packaged + native tests pass** | **Packaged** in arm64-v8a, armeabi-v7a, x86_64; not run | XCFramework URL verified; not packaged |
| File import / export | `file_selector_windows` config; Tests only (fakes/mocked picker) | `file_selector_macos` config; sandbox user-selected RW; Tests only | `file_selector_linux` packaged; real picker/dialog not driven | App copy import + SHA-256 path code + Tests only; export fallback code + Tests only; real SAF picker not driven | App copy import code + Tests only; export falls back to app Documents (Files sharing enabled); real picker not driven |
| Data paths | `%APPDATA%\ExamTrainer`, portable/env override; Tests only | `~/Library/Application Support/ExamTrainer` (legacy `~/.local/share` fallback), sandbox; Tests only | **Runtime verified** fresh data dir with `exam_trainer.db`, `-wal`, `-shm`, `backups/`, `cache/`; desktop path tests pass | App support dir + `/ExamTrainer`, `pdfs/<sha256>.pdf`; Tests only | App support dir + `/ExamTrainer`, `pdfs/<sha256>.pdf`; Tests only |
| Permissions / sandbox | No manifest restrictions; no sandbox; not run | App Sandbox on, user-selected RW, JIT/network-server debug entitlements; native Swift not compiled | No sandbox; local runtime | Manifest only auto dynamic-receiver permission; no storage/internet permission; app-private copy | Info.plist Files sharing/in-place, no non-exempt encryption; not built |
| Fonts / Azerbaijani text | Bundled fonts present in assets; platform fonts fallback; Tests only | Bundled fonts; Tests only | Bundled fonts in bundle; golden rendering verified | Bundled fonts in APK; not run on device | Bundled fonts expected; not packaged locally |
| Clipboard | `SystemChannels.platform` mocked tests only | Mocked tests only | Mocked tests only | Mocked tests only | Mocked tests only |
| Window / fullscreen | `window_manager` + `screen_retriever` dependency/config; mocked tests; real WM not run | Same + native `openFolder` channel (Swift compiled? no); mocked tests | Plugin packaged; window geometry/clamp code tested; Xvfb created centered 1180x800 window; real F11/WM not verified | Mobile no-op service; not applicable to device | Mobile no-op service; not applicable |
| Lifecycle / snapshot recovery | Widget/unit tests with simulated lifecycle; not run | Same; not run | Same + runtime DB creation; not run on a real desktop session | Same; no device lifecycle run | Same; no device lifecycle run |
| Keyboard / touch / Back / responsive | Keyboard/responsive widget tests; real keyboard/OS shortcuts not run | Same; Cmd/Ctrl tests in widgets | Same; real keyboard/WM shortcuts not run | System Back widget tests; touch/responsive widget tests; real touch/Back not run | Same; real touch/Back/lifecycle not run |

Platform summary:

- **Linux:** the only platform built and executed locally. Release bundle built with local
  sysroot; native PDFium/SQLite/window/plugin libraries and fonts packaged; process created the
  window and data folder. The VM's OpenGL/EGL stack failed (`Failed to create OpenGL context: No
  GL implementation is available`), so the screenshot is black; real-window pixels, F11/Escape
  under a window manager, `xdg-open`, real file dialogs and clipboard were not verified.
- **Android:** release APK built and inspected. Not installed or run. Real SAF document picker,
  app-storage copy, export locations, back gesture, lifecycle and keyboard/touch were not
  exercised. R-16 design is implemented and unit-tested; only one ABI was not split out (APK has
  three ABIs, 86.0 MB).
- **Windows:** configuration, runner metadata, CMake and plugin dependencies inspected; no build
  or run could be done. CI matrix has a `windows-latest` release build with artifact upload but
  was not executed here.
- **macOS:** Xcode project/AppInfo/entitlements and the Swift `openFolder` method channel were
  reviewed; Swift was not compiled. CI `macos-latest` build is configured, not executed. Apple
  signing/notarization are not configured.
- **iOS:** Info.plist, bundle id, deployment target 15.0, XCFramework provider and CI
  `--no-codesign` build are configured; nothing was packaged or run. No signing team, provisioning
  profile or App Store metadata exists.

## 3. Actual build results and artifacts

| Target | Command | Result | Artifact / evidence |
|---|---|---|---|
| Linux x64 | `flutter build linux --release` | **Success** (exit 0) | `flutter/build/linux/x64/release/bundle/` - 41 MB. Launcher 24 KB, `libapp.so` 9.2 MB, `libflutter_linux_gtk.so` 17 MB, `libpdfium.so` 7.7 MB, `libsqlite3.so` 1.8 MB, `libpdfrx_pdfium_gate.so` 17 KB, `libwindow_manager_plugin.so` 62 KB, `libscreen_retriever_linux_plugin.so` 24 KB, `libfile_selector_linux_plugin.so` 51 KB; all Noto fonts + OFL files; `NOTICES.Z` (103 KB gzip, contains licences for material_ui, drift, sqlite3, pdf, pdfium_dart, pdfium_flutter, file_selector, window_manager, screen_retriever, etc.). SHA-256 launcher: `de95497524de245e91f0241bc36d414483520974e9fca41f830acd2b92068bd4`. |
| Android | `flutter build apk --release` | **Success** (exit 0, Gradle 88.3 s) | `flutter/build/app/outputs/flutter-apk/app-release.apk`, 86.0 MB (82 MiB), SHA-256 `13d55cc533ed36fc50ad08e7d270a9f56f700aeff5cd6b8e9de97752d38a4fc5`. Package `com.examtrainer.examtrainer`, versionName 2.0.0, versionCode 1, minSdk 24, compile/targetSdk 36, label `Exam Trainer`, launcher activity `com.examtrainer.examtrainer.MainActivity`. ABIs arm64-v8a, armeabi-v7a, x86_64 each contain `libpdfium.so`, `libpdfrx_pdfium_gate.so`, `libsqlite3.so`, `libapp.so`/Flutter libraries. Contains `NOTICES.Z` (105,127 bytes) and all Noto fonts/OFL files. **Signer: `C=US, O=Android, CN=Android Debug`, SHA-256 `cd17f55f511ade752c22c6f8a5fa58c53ec35114947a7a27279316c1833f7455` - debug-signed, NOT publishable.** |
| Windows | `flutter build windows --release` | Not run | No MSVC in environment. CI configured (`windows-latest`, artifact `build/windows/x64/runner/Release/`). |
| macOS | `flutter build macos --release` | Not run | No Xcode/macOS. CI configured (`macos-latest`, artifact `.../Release/Exam Trainer.app/`). |
| iOS | `flutter build ios --release --no-codesign` | Not run | No Xcode/macOS. CI configured (`macos-latest`, artifact `build/ios/iphoneos/Runner.app/`). |

Reproducibility: `pubspec.lock` is committed (not modified manually except by `flutter pub get`
for the declared dependencies); Flutter version is pinned to 3.50.4 in CI; PDFium release
`chromium/8125` and its SHA-256 are pinned; Android Gradle resolves platform 36/build-tools
36.0.0/NDK 28.2.13676358/CMake 3.22.1. The local Linux build used the `/tmp/m10sysroot` system
packages rather than a clean documented Docker image; a clean-machine/older-glibc test remains
open.

CI (`.github/workflows/flutter.yml`): test job runs format (including `tool`), analyze and
`flutter test` on ubuntu with clang/cmake/ninja/GTK/X11 dev packages; build matrix (fail-fast
false) builds Linux, Windows, macOS, iOS (`--no-codesign`) and Android; each job verifies its
artifact exists (`if-no-files-found: error`), Linux additionally tests for `libpdfium.so`,
`libsqlite3.so`, `libpdfrx_pdfium_gate.so`, `libwindow_manager_plugin.so`; artifacts are
uploaded with 14-day retention. The workflow has not been run in this environment, so none of
its jobs can be reported as passing.

## 4. PDFium verification results

- **Binaries per platform:** the build hook downloads pinned
  `bblanchon/pdfium-binaries` release `chromium/8125`; HTTP 200 checks succeeded for win-x64,
  win-arm64, mac-arm64, mac-x64, linux-x64, android-arm64, android-arm, android-x64 (3-4 MB
  archives), and the iOS XCFramework
  (`PDFium-chromium-8125-20261029-150241.xcframework.zip`) URL returned HTTP 200. SHA-256
  integrity checks are implemented in the hook (`pdfium_archive_integrity.dart`); the local
  Linux/Android builds downloaded and used the pinned archives successfully. Linux and Android
  binaries were actually packaged and inspected; Windows/macOS/iOS were not packaged/executed.
- **Loading and rendering:** native Linux x64 tests load PDFium and pass the 21-fixture parity
  corpus, the permanent real UNEC reference (166 pages, 4,487 lines, 1,081 images, 5,555 items,
  700 questions, identical fingerprints, max coordinate difference <= 0.320 pt in M1), and the
  bank/crop reference (13 raw RGB crops across `sample_40`, `images_formulas`, `rotations`,
  `maxChannelDiff=0`). Rendering produced ink on all 166 pages of the real PDF in the M1 check.
  The 1500-question generated performance test ran and passed because its fixture
  (`test/pdf_large/sample_1500.pdf`) was present in this environment.
- **Text/fonts/Azerbaijani:** fixtures cover Azerbaijani, mixed base-14/Type0 fonts, unusual
  numbering, spacing/kerning/ligatures, form XObjects, 90/180/270-degree rotations and rotated
  text. The real UNEC PDF uses CID/Type0 Identity-H + ToUnicode and Type1 fonts, formulas,
  images and hyphenated line ends; text, order, options, image association and fingerprints
  match Python.
- **Images/crops:** 13 image/formula crops have identical dimensions and zero differing pixels
  against the unmodified Python `question_bank.Bank` (pypdfium2 5.16.0, scale 2.0) on Linux x64.
  Question blocks, inline formula overlap, option left-edge, junk filtering, missing-image
  placeholders and crop clamping are covered by tests.
- **Large PDFs/memory:** real 166-page PDF passes; bounded LRU caches (rendered pages max 4,
  loaded blocks max 150) and close/reopen behavior are unit-tested; the 1500-question benchmark
  ran and passed here; memory on low-end/physical devices is not measured.
- **Cache:** gzip parse cache uses Python's filename/structure (`<sha>.v1.json.gz`), Dart reads a
  Python-written cache, Python reads a Dart-written cache; atomic temp+rename writes, corrupt/
  invalid cache ignored and rebuilt, missing cache directory still works, cancellation does not
  write a cache. All covered by existing tests.
- **Encrypted/malformed/unsupported:** synthetic missing, non-PDF, damaged, encrypted and
  no-question PDFs produce friendly errors (encrypted uses a PDFium-specific message instead of
  Python's exception class name). Real encrypted/malformed PDFs outside the synthetic fixtures
  were not available.
- **Corpus limitation:** only one real UNEC PDF (`example/UNEC__1766473181.pdf`, 166 pages, 700
  questions) is present. Other producers, scanned PDFs, real encrypted/corrupt files and very
  large real exams remain unverified; synthetic fixtures do not replace that corpus.

## 5. Database compatibility and recovery results

- **Python v1 compatibility:** exact `SCHEMA_V1` DDL and `sqlite_master.sql` match the Python
  fixture; all rows from the real Python v1 database load; unversioned legacy database is
  accepted; unknown tables/rows are preserved. Dart writes settings/categories/PDFs/qstate and a
  Dart `VACUUM INTO` backup were read by the unmodified Python `Database` class; Dart read
  Python-written settings/qstate changes. Newer database versions are rejected with the exact
  Python message.
- **Migrations/backups:** schema version is 1 (the only Python schema), so a real v1 -> v2
  migration could not be run; the pre-upgrade backup branch is implemented and the newer-version
  and legacy-unversioned paths are tested. Backups use `VACUUM INTO`, keep the newest 15 by file
  time, write a daily `auto` backup only when `exams`/`qstate` have rows, write a one-time
  `before-flutter` backup on first open of a populated database, and write `before-clear-history`
  before clearing history. A Dart backup opened in Python preserved `user_version=1`, schema,
  four exams, five active qstate rows, settings and PDFs; pruning behavior is tested.
- **WAL/fallback:** open sets `PRAGMA foreign_keys=ON`, `busy_timeout=15000` and WAL, with
  fallback to DELETE and a warning on failure. Normal WAL was verified on Linux x64 and the
  runtime app created `exam_trainer.db-wal`/`-shm`. The fallback path is implemented and covered
  by unit/code paths, but a real WAL-unavailable filesystem (mobile/FAT32/network share) was not
  forced.
- **Interrupted writes/atomic operations:** exam + answers are inserted in one transaction;
  snapshot saves/clears and library cache/copy writes use temp+rename where applicable; corrupt/
  invalid snapshots produce a warning and are cleared; autosave on/off and explicit Pause/
  Discard/finish ordering are covered by controller/widget tests. No real OS kill/power-loss
  injection was performed.
- **Snapshots:** Python snapshot JSON compatibility, restore/pruning, `toState`/`fromState`,
  Python `Session` reference outputs and lifecycle-triggered saves are tested. Startup
  snapshot guard/resume/discard behavior is covered with widget tests.
- **Missing/moved PDFs:** missing source import reports a friendly error; on mobile, deleting the
  original picked file after import still leaves the app copy usable; desktop missing-PDF and
  moved-PDF relink, removed-PDF restore, stale reconciliation, relink clash checks, missing
  source image placeholders and `QuestionBank.close()` reopen behavior are tested. Relink on
  mobile re-copies into app storage.
- **Cache consistency:** parse cache is keyed by file SHA-256 + parser version, so changed files
  cannot reuse another file's parse; question image cache is per-bank LRU and invalidated by
  `cachedBank`/`forget`; live cache writes are atomic and corrupt caches are rebuilt.
- **Restart/upgrade:** Dart reopen tests and the Linux runtime process created a fresh database
  and folders correctly. Opening a populated Python user data folder inside the built Linux app
  on a real desktop, and upgrading it after real user activity, was not run; that remains a
  required release check. No destructive database change was made; a startup failure shows the
  error screen and does not overwrite user data.
- **Rollback:** the Flutter app writes the same v1 schema and data folder as Python; a
  `before-flutter` backup is written before first use of populated data; Python can open the
  database and backups unchanged. See `M10_RELEASE_NOTES.md`.

## 6. Python parity results

- **Python reference tests:** `39 tests OK` (unittest discovery) in `/tmp/m10venv` with
  Pillow, pypdfium2, pdfplumber, reportlab, pypdf and fonttools installed. The Python source
  files were not changed by M10.
- **Flutter suite:** 623 passed, 2 skipped; includes the M0-M9 parity/regression tests and 12
  new M10 tests. Static analysis clean, formatting clean. Correction (RC1 audit): the 2 skipped
  tests were the two Python cross-runtime database tests, not the 1500-question test; a
  targeted rerun with a temporary `.venv` passed 22/22.
- **PDF extraction/parser parity:** 21-fixture corpus and the real UNEC baseline pass (identical
  line text, items, questions, fingerprints; coordinate tolerance <= 1.0 pt; real max 0.320 pt).
  The 1500-question synthetic parity/performance test ran and passed (fixture present).
- **Bank/crop parity:** 13 crops, identical dimensions, 0 differing pixels vs Python.
- **Database/settings parity:** exact schema, legacy v1 DB and settings fixtures, Python reads
  Dart rows/backup and Dart reads Python rows; settings merge/defaults match.
- **Export/clipboard parity:** history/stats CSV byte equality with Python; bank JSON byte
  equality; results/clipboard text and Python session reference fixture match; exports/report
  content markers match (see section 7 for rendering differences).
- **Visual/golden QA:** goldens for Home, Setup, exam modes/images, Results, Statistics,
  Settings and design system were inspected at desktop and phone sizes (M4-M9 and M10). M10
  found missing symbol glyphs (`✔ ✘ ⚑ ★` etc.) in the Results golden; bundled Noto Sans Symbols,
  Symbols 2, Math and Noto Emoji were added with fallback, the golden font loader was updated to
  use them, and all 13 golden tests were regenerated and pass. The Results golden now renders
  check/cross/flag/star symbols instead of boxes. `＋` (fullwidth plus) still relies on system
  fallback. Real screenshots from a running app were not possible in this VM (see section 8).
- **Known non-parity/deviation:** PDF report layout is a vector re-layout (section 7); startup
  uses an error screen instead of Python's Tk dialog; mobile import copies PDFs; mobile folder
  open and share sheet are absent; error text for encrypted/damaged PDFs is PDFium-specific.

## 7. PDF export comparison

Generated from the same fixture (`flutter/test/fixtures/export/session_results.json`) with
Python `export.py` and Flutter `ReportPdfExporter` in M10; artifacts are in `/tmp/m10_artifacts/`
(`python_report.pdf`, `flutter_report.pdf`, rendered page PNGs, `compare.txt`).

| Property | Python report | Flutter report |
|---|---|---|
| Pages | 4 | 4 |
| MediaBox | 595.2 x 841.92 (A4) on all pages | 595.2 x 841.92 (A4) on all pages |
| File size | 513,188 bytes | 27,151 bytes |
| Rendering | Pillow raster pages; no embedded fonts or extractable text | Vector text with embedded `NotoSans-Regular` and `NotoSans-Bold` |
| Metadata | Title `python_report` (from report/Pillow path); creation/mod dates | Title `Exam results`; Producer `https://github.com/DavBfr/dart_pdf`; creation date |
| Suggested filename | `export.default_filename('exam-results','pdf')` -> `exam-results-YYYYMMDD-HHMM.pdf` | `defaultFilename('exam-results','pdf')` -> same pattern |
| Sections/order | Header, summary, score boxes, questions/options, notes, tags, footer | Same sections/order; tests assert marker order, notes, footers and score text |
| Azerbaijani glyphs | Raster text uses system font search at export time | Embedded Noto Sans Regular/Bold; extraction of Azerbaijani title verified by test |
| Images | Scaled raster images included | RGBA images encoded as PNG and placed in the report |

Rendered pages 1-4 of both reports were inspected side by side. Content, ordering, scores
(5/14 correct, 35.7 %, Correct/Wrong/Unanswered), option text, notes and tags match. Differences:

- **Page breaks:** Flutter page 1 ends after question 4 option C; Python page 1 also includes
  option D. Flutter places question 14's header/stem at the bottom of page 3 with its image and
  options on page 4; Python places question 14 entirely on page 4. Both reports split at least
  one question across pages (Python page 2 splits question 9's header/stem from its options), so
  orphan headers are not unique to Flutter, but the exact breaks differ.
- **Appearance:** raster Pillow rendering vs vector Flutter layout/typography; fonts, anti-
  aliasing and spacing are not identical. No pixel-parity claim is made.
- **Metadata:** Title/Producer/CreationDate differ; both use the same suggested filename
  pattern.
- **Fonts:** Flutter embeds Noto Sans Regular/Bold, so Azerbaijani text extracts correctly.
  Notes/question text containing symbols/emoji outside Noto Sans may render as boxes because
  the PDF exporter does not use the new UI fallback fonts. Python's Pillow report can also miss
  rare glyphs depending on the system font.
- **Unavoidable/known differences:** vector re-layout (not a port of Pillow pixel drawing),
  different page-break algorithm, metadata differences, and PDF text extraction dropping
  zero-width spaces (tests compare space-stripped text).

## 8. Physical-device tests performed

**None.** No physical Android/iOS device, emulator, iOS simulator, Windows machine or Mac was
available. The only runtime launch was the Linux x64 release bundle under Xvfb on this VM:

- Process started and created an `Exam Trainer` window at 1180x800, centered at +50+50 on a
  1280x900 display.
- Data was created under `/tmp/m10_appdata/ExamTrainer/` (`exam_trainer.db`, `-wal`, `-shm`,
  `backups/`, `cache/`).
- Rendering failed in the VM (`Failed to create OpenGL context: No GL implementation is
  available`); the captured screenshot is black (3 KB), so no real-window visual, keyboard,
  touch, clipboard, file dialog, fullscreen or WM interaction was verified.

Therefore real-device pickers, system clipboard, Android Back, iOS lifecycle/backgrounding,
touch targets/scroll, share/save destinations, fullscreen transitions, external displays and
performance on low-end hardware remain unverified.

## 9. Remaining known issues

Release blockers (must be closed before a public release):

1. **Windows, macOS and iOS are unbuilt and unrun.** Only configuration, CI definitions and
   shared Dart tests exist for them. The CI matrix has not been executed in this environment.
2. **Android signing is debug-only.** The locally built APK uses the Android Debug certificate;
   no release keystore is available. `REQUIRE_RELEASE_SIGNING=1` must be set with a real
   keystore for publication.
3. **No physical-device/emulator QA.** Touch, Android system Back, iOS lifecycle, real
   pickers, real clipboard, fullscreen under a window manager, share/save destinations, soft
   keyboard/insets and accessibility/screen-reader passes were not performed.
4. **Apple/Windows distribution credentials and metadata are absent.** macOS/iOS signing teams,
   provisioning profiles, notarization/App Store metadata, Windows Authenticode signing and
   store listings/screenshots are not configured.
5. **Real corpus coverage is limited to one UNEC PDF.** Other real UNEC PDFs, producers/fonts,
   scanned or encrypted files, and very large real PDFs are unverified; synthetic fixtures do
   not replace them.
6. **PDFium third-party notices are incomplete.** PDFium and its bundled third-party components
   need their full licence/notice texts added to the distributed notices before store release
   (`flutter/THIRD_PARTY_NOTICES.md`).
7. **Real-window Linux runtime pixels and WM behavior are unverified** (VM has no OpenGL; Xvfb
   run created the window/data only).

Non-blocking or carry-forward issues:

8. Mobile exports have no share sheet; when no platform save dialog exists they are written to
   the Android app-specific external files directory or iOS app Documents (Files app). Android/
   iOS "Open data folder" is unsupported and shows the path/message.
9. PDF report export is a vector re-layout: page breaks and metadata differ from Python, and
   symbols/emoji outside Noto Sans in notes/question text can show boxes.
10. `＋` (fullwidth plus) in the Add PDF label relies on system font fallback; other UI
    symbols/emoji are bundled.
11. WAL -> DELETE fallback on mobile/FAT32/network storage, and a real populated user-data
    upgrade inside the built app on a device, were not exercised. No real v1 -> v2 migration
    exists because only schema v1 exists.
12. Desktop fullscreen (F11/Escape/auto-fullscreen) is verified by mocked window-service tests,
    not end-to-end under a real window manager.
13. Linux release bundle was built with a local Ubuntu 24.04 sysroot; clean-machine/older-glibc
    compatibility and packaging (.deb/AppImage) were not verified. No Windows installer or
    macOS DMG/notarized app was produced.
14. macOS runner Swift `openFolder` channel and `NSWorkspace` call were reviewed but not
    compiled; iOS `UIFileSharingEnabled` behavior in the Files app was not observed on a device.
15. Test environment limitations: the 1500-question performance tests need the gitignored
    generated fixture `test/pdf_large/sample_1500.pdf` (present and passing here). The two Python
    cross-runtime database tests skip when no Python interpreter is available; RC1 added
    `EXAM_TRAINER_PYTHON`/`PYTHON` and `EXAM_TRAINER_REQUIRE_PYTHON=1` so CI cannot skip them.
    Real rendering/performance on low-end hardware is unmeasured.

## 10. Exact instructions for building each platform

Prerequisites are listed in `flutter/README.md`. Run all Flutter commands from `flutter/`.
Flutter 3.50.4 (Dart 3.14.4), `flutter pub get`, a C/C++ toolchain for the `pdfium_dart` hook
and network access on the first build (to download pinned PDFium and verify SHA-256) are
required. Common test commands:

    flutter pub get
    dart format --output=none --set-exit-if-changed lib test integration_test tool
    flutter analyze
    flutter test

Build commands and outputs:

- **Linux (verified locally):**

      # Ubuntu/Debian packages: clang cmake ninja-build pkg-config libgtk-3-dev libx11-dev libxi-dev
      flutter build linux --release
      # Output: build/linux/x64/release/bundle/exam_trainer (with lib/ and data/)

- **Windows (not run locally; run on Windows with VS 2022 C++ Desktop workload):**

      flutter build windows --release
      # Output: build\windows\x64\runner\Release\exam_trainer.exe (with DLLs and data\)
      # No signing configuration; add Authenticode signing for distribution.

- **macOS (not run locally; run on macOS with Xcode + CocoaPods):**

      flutter build macos --release
      # Output: build/macos/Build/Products/Release/Exam Trainer.app
      # Select a signing team / Developer ID certificate and notarize for outside-App-Store distribution.

- **iOS (not run locally; run on macOS with Xcode + CocoaPods):**

      flutter build ios --release --no-codesign   # unsigned CI verification build
      # Output: build/ios/iphoneos/Runner.app
      # For a device/archive build open ios/Runner.xcworkspace, set the signing team and bundle id
      # com.examtrainer.examtrainer, then archive/export; no signing credentials are in the repo.

- **Android (verified locally as a debug-signed release APK):**

      # JDK 17, Android SDK platform 36, build-tools 36.0.0, NDK 28.2.13676358, CMake 3.22.1
      flutter build apk --release
      # Output: build/app/outputs/flutter-apk/app-release.apk
      # Publishable signing: copy android/key.properties.example to android/key.properties and fill
      # storeFile, storePassword, keyAlias, keyPassword (gitignored), or set ANDROID_KEYSTORE_PATH,
      # ANDROID_KEYSTORE_PASSWORD, ANDROID_KEY_ALIAS, ANDROID_KEY_PASSWORD; optionally REQUIRE_RELEASE_SIGNING=1.
      flutter build appbundle --release   # store upload (AAB)
      # Without a keystore the release build is debug-signed and NOT publishable.

- **CI:** `.github/workflows/flutter.yml` runs the test job and the five-platform build matrix
  (Linux, Windows, macOS, iOS `--no-codesign`, Android) on GitHub Actions. It has not been
  executed here. For Android CI signing, configure repository secrets/env vars for the keystore
  and set `REQUIRE_RELEASE_SIGNING=1`.

- **Python reference (unchanged):**

      python -m unittest discover -s tests -v
      # needs requirements.txt plus reportlab; 39 tests OK in the local venv.

- **PDF parity tools:** see `flutter/README.md` "Development and tests" for the exact
  `tool/pdf_parity` commands (fixture generation, Python reference dumps, Dart dumps, bank/crop
  comparison, large fixture generation and real-PDF render check).

## 11. Release-readiness verdict

**The project is not yet genuinely release-ready.** It is feature-complete against the Python
reference, the full Flutter suite passes at M10 (623 passed, 2 skipped; the 2 skips were the
Python cross-runtime database tests, later rerun 22/22 during the RC1 audit), analysis/formatting are clean,
Python reference tests pass (39 OK), and Linux x64 and Android release builds succeed locally
with the expected native libraries, fonts and notices. The Linux bundle also created its window
and database at runtime. However, the release is blocked by unverified Windows/macOS/iOS builds
and runtime, an unexecuted CI matrix, a debug-signed Android APK (no release keystore), no
physical-device/emulator testing, missing Apple/Windows signing/notarization/store metadata, a
single-real-PDF corpus, incomplete PDFium third-party notices, and the inability to verify real
rendered pixels/fullscreen on this VM. The current artifacts are suitable for internal testing
and for validating the CI/platform matrix, not for public distribution.

Closing the blockers in section 9 (especially a real CI run on all five OS targets, signed
Android/Apple/Windows builds, device QA on Android/iOS, PDFium notices, and a wider real UNEC
corpus) is required before changing this verdict to release-ready.
