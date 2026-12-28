# Release Blocker Register (RC1 audit)

Date: 2026-12-27; updated 2026-12-28 after the RC1 final verification phase. Scope: Release
Candidate 1 audit of the ExamTrainerUNEC Flutter migration (M0-M10), its resolution follow-up and
final verification. This register lists evidence-based issues. No user data was modified. The
latest per-blocker evidence is in `RC1_FINAL_VERIFICATION_REPORT.md`; `RC1_FIX_REPORT.md` records
the earlier resolution phase. The original audit text and earlier status tables are kept below
as history.

Status columns:

- **Current environment:** whether the required verification or fix can be completed in this
  Linux x64 VM with Flutter 3.50.4, Android SDK 36 and `/tmp/m10venv`.
- **Severity:** Critical = cannot distribute or high risk of data loss/legal non-compliance;
  High = release-blocking verification or signing gap; Medium = visible compatibility/quality
  gap; Low = documentation/UX gap.

## Summary

| ID | Priority area | Severity | Affected platform | Can be verified here? |
|---|---|---|---|---|
| RB-01 | PDFium third-party notices and licensing | Critical | All platforms shipping PDFium | Partially (can assemble/check files; legal review is external) |
| RB-02 | Python database upgrade and data preservation | High | Linux, Windows, macOS, Android, iOS | Partially (cross-runtime data test passes; real device upgrade/WAL fallback not verified) |
| RB-03 | Real UNEC PDF parser compatibility | High | All platforms (shared parser) | No (only one real PDF available) |
| RB-04 | Android physical-device verification | High | Android | No (no device/emulator) |
| RB-05 | Windows, macOS and iOS build verification | High | Windows, macOS, iOS | No (no MSVC/Xcode/macOS) |
| RB-06 | Linux GUI rendering verification | High | Linux | No as configured (VM has no OpenGL; Xvfb screenshot black) |
| RB-07 | PDF export compatibility | Medium | All platforms (shared exporter), mobile save paths | Partially (PDF artifacts/render comparison available) |
| RB-08 | Android release signing | High | Android | No (no release keystore) |
| RB-09 | M10 verification record accuracy | Medium | Documentation / QA process | Yes |
| RB-10 | Windows/macOS installers, Apple/Windows signing and store metadata | High | Windows, macOS, iOS | No (no credentials/macOS) |
| RB-11 | Mobile export and data-folder usability | Medium | Android, iOS | No (no device) |
| RB-12 | Desktop fullscreen, clipboard, and native picker verification | Medium | Windows, macOS, Linux | Partially (mocked/widget tests only) |
| RB-13 | Linux bundle portability and packaging | Medium | Linux | Partially (local sysroot build only) |

## RC1 final verification status (2026-12-28, latest)

This table supersedes the earlier resolution table for current status. Details, commands, logs,
screenshots and remaining owner actions are in `RC1_FINAL_VERIFICATION_REPORT.md`.

| ID | Current status | Evidence and remaining work |
|---|---|---|
| RB-01 | **Resolved** | Notices verified in repository, rebuilt Linux bundle and Android APK (22 files each); per-platform artifact/notice checks added to CI for all five targets. External legal review is still recommended. |
| RB-02 | **Partially Resolved** | 24/24 database tests pass, including Python fixture upgrade, backups, WAL fallback and corrupt snapshot handling. A real populated Python folder was upgraded in the running Linux GUI: `before-flutter` + `auto` backups, WAL, all rows/notes preserved, source PDF hash unchanged. Remaining: real-device upgrade, power-loss/mid-write test, backup-error visibility, manual restore UX, multi-instance writes. |
| RB-03 | **Requires Owner Action** | Only one real UNEC PDF exists (166 pages, 700 questions, iText 5.3.3, rotation 0, single column, two fonts). Audit found gaps for multi-column, fonts/sizes, rotated pages, unusual numbering, producer variety and empty/malformed/encrypted pages. At least 9 more real PDFs are required; exact sample table is in the final report and `RC1_FIX_REPORT.md`. |
| RB-04 | **Requires Owner Action** | No Android device/emulator here. Internal QA APK `RC1_ANDROID_QA/exam-trainer-2.0.0-rc1-test.apk` and `ANDROID_MANUAL_QA.md` are ready; no device result exists. |
| RB-05 | **Blocked by Environment** | No MSVC/Xcode/macOS and CI cannot be triggered without push. Workflow now verifies native libraries/artifacts/notices and Android certificate; YAML parsed, but Windows/macOS/iOS builds have not run. |
| RB-06 | **Resolved** | Real Linux GUI rendered under dummy Xorg + software GL + Openbox: first-run Help, empty/populated Home, History, Results review with real PDF content, F11/Escape fullscreen and real clipboard verified; screenshots in `rc1_verification_logs/screenshots/`. Native picker is blocked by the test sysroot and remains under RB-12. |
| RB-07 | **Partially Resolved** | Fallback fonts (symbols, math, emoji) verified by extraction and rendered-page review; image questions, wrong filter, ordering, Azerbaijani/symbol/emoji note tests pass (4/4). Flutter fixture report matches Python content/order/score on 4 A4 pages but layout/metadata differ; no pixel parity claim. Remaining: device save/viewer/print checks, exotic glyphs, page-break decision. |
| RB-08 | **Requires Owner Action** | QA APK is signed by a throwaway test key (not Android Debug, not production); signing guard works; CI secret wiring and debug-certificate failure check added. Production keystore secrets, AAB and install/upgrade test are still needed. |
| RB-09 | **Resolved** | Records corrected; full Flutter suite 629 passed, 0 skipped with Python required; analyzer and format clean. |
| RB-10 | **Requires Owner Action** | No Apple/Windows certificates, installers, notarization, store metadata or privacy declarations. Exact owner inputs are listed in the final report. |
| RB-11 | **Requires Owner Action** | No mobile device run. QA steps cover export destinations, files access and data-folder message; verify on Android/iOS. |
| RB-12 | **Partially Resolved** | Linux F11/Escape under Openbox and real X clipboard verified. Native GTK file picker fails in the stripped test sysroot (gdk-pixbuf loader error, environment limitation); Windows/macOS desktop integration not run. |
| RB-13 | **Partially Resolved** | Bundle rebuilt and verified; launcher/sqlite need GLIBC 2.34 and a GTK 3 desktop runtime (pdfium GLIBC 2.16, flutter GTK 2.18). Clean older-distro test and AppImage/.deb/Flatpak packaging remain. |

Verdict: **RC1 is ready for owner-led manual testing** on Linux desktop (built bundle) and
Android (internal test-signed APK with `ANDROID_MANUAL_QA.md`). It is **not release-ready**: CI
builds for Windows/macOS/iOS, physical devices, real UNEC corpus, production signing and
distribution metadata are still required.

## RC1 resolution status (2026-12-28, earlier phase)

The original evidence and required fixes below are kept as the audit record. Status after the
earlier resolution phase (details in `RC1_FIX_REPORT.md`; superseded by the latest table above):

| ID | Final status | Short result |
|---|---|---|
| RB-01 | **Resolved** (engineering; legal review external) | Exact `chromium/8125` notices copied unmodified from the release archives; bundled as assets; repository, Linux bundle and APK verified; CI check added; obligations documented. |
| RB-02 | **Partially resolved** | Python path env/CI requirement fixed; real Python-created populated folder upgrade/backup/readback test added; WAL silent-fallback bug fixed and VFS test added. Built-GUI/device upgrade and real v1->v2 migration remain untested. |
| RB-03 | **Unresolved** | Only one real UNEC PDF available; exact additional sample plan documented in `RC1_FIX_REPORT.md`. |
| RB-04 | **Unresolved** | No Android device or emulator; checklist ready; no result simulated. |
| RB-05 | **Unresolved** | CI notice checks added for all targets; no Windows/macOS/iOS build or CI run here. |
| RB-06 | **Unresolved** | Rebuilt and reran under Xvfb/software EGL; Flutter still reports no OpenGL context and the 1280x900 screenshot is fully black. |
| RB-07 | **Partially resolved** | Symbol/math/emoji fallback fonts added to PDF export and tested with Azerbaijani text; device/exotic-glyph and page-break differences remain. |
| RB-08 | **Partially resolved** | `REQUIRE_RELEASE_SIGNING=1` and release signing path verified with a throwaway `/tmp` key (not Android Debug); CI secret wiring added; production keystore/AAB/upgrade path untested. |
| RB-09 | **Resolved** | M10 report, release notes and log corrected; full suite now 628 passed, 0 skipped with Python required. |
| RB-10 | **Unresolved** | No installers, Apple/Windows signing credentials or store metadata. |
| RB-11 | **Unresolved** | No mobile device observation; QA checklist steps remain. |
| RB-12 | **Unresolved** | No real desktop rendering, clipboard, fullscreen or native dialog run. |
| RB-13 | **Unresolved** | Rebuilt with the same local Ubuntu 24.04 sysroot; clean-distro test and packaging remain open. |

Build metadata and application identifiers were checked and are consistent (`com.examtrainer.examtrainer`,
version 2.0.0+1 across Android/Linux/iOS/macOS and Windows runner metadata). The project is still
**not release-ready**; see `RC1_FIX_REPORT.md` for the remaining items and the separate final audit
requirement.

---

## RB-01 - PDFium third-party notices and licensing

- **Severity:** Critical.
- **Affected platform:** All targets that ship PDFium (`libpdfium.so` on Linux/Android; PDFium
  XCFramework on macOS/iOS; Windows DLL in the future).
- **Affected functionality:** Legal distribution of the PDF engine and every build that contains
  it.
- **Evidence:**
  - The Linux bundle contains `lib/libpdfium.so` (7.7 MB) and the Android APK contains
    `lib/arm64-v8a/libpdfium.so` (6.6 MB), `lib/armeabi-v7a/libpdfium.so` (4.3 MB) and
    `lib/x86_64/libpdfium.so` (6.9 MB).
  - `flutter/assets/fonts/` contains only font OFL files (no PDFium licence).
  - `zcat NOTICES.Z | grep -ciE 'PDFium Authors|Benoit Blanchon|bblanchon'` returns `0` for both
    the Linux bundle and the Android APK. `NOTICES.Z` contains `pdfium_dart` and
    `pdfium_flutter` (MIT) but not the PDFium binary licence or its bundled third-party notices.
  - `flutter/THIRD_PARTY_NOTICES.md` itself states: "a complete PDFium LICENSE + third-party
    notice bundle has not been assembled into this repository."
  - `find . -iname '*pdfium*'` (excluding build output/cache) finds no PDFium licence text in the
    repository.
- **Reproduction steps:**
  1. Run `zcat flutter/build/linux/x64/release/bundle/data/flutter_assets/NOTICES.Z | grep -i pdfium`.
     Result: only `pdfium_dart` / `pdfium_flutter` package entries.
  2. Run `unzip -l flutter/build/app/outputs/flutter-apk/app-release.apk | grep -i pdfium`.
     Result: three PDFium shared libraries; no licence asset.
  3. Read `flutter/THIRD_PARTY_NOTICES.md` section "PDFium notice gap".
- **Required fix:** Add the PDFium `LICENSE` (BSD-3-Clause) and the third-party licence notices
  for the components inside the pinned `chromium/8125` PDFium binaries. Ship them in the bundle
  (assets/About or licence screen) and in the repository. Verify with a script that checks the
  notices are present in each artifact. Legal completeness of third-party notices needs a human
  review of the upstream PDFium source/notice set.
- **Can be verified in the current environment:** Partially. The packaging/check can be done and
  verified here; legal sufficiency cannot be proven here.

## RB-02 - Python database upgrade and data preservation

- **Severity:** High.
- **Affected platform:** All platforms (shared data layer); highest risk on desktop upgrades
  from an existing Python 2.0 data folder.
- **Affected functionality:** Opening a populated Python v1 database, preserving PDFs/questions/
  notes/bookmarks/exams/settings, backup/rollback, and moving between Python and Flutter.
- **Evidence:**
  - Schema version is 1 only. A real v1 -> v2 migration does not exist, so the
    backup-before-upgrade branch is untested against real v2.
  - The recorded full test run (`/tmp/m10_full_test.log`, 623 passed, 2 skipped) says at lines
    407 and 410 `Python virtualenv not available` for the two cross-runtime tests:
    "Dart opens, modifies and writes a database that Python can read" and
    "Python appends to the fixture and Dart reads the change". Those are the 2 skipped tests.
    The large-bank test actually ran (it appears in the same log) because
    `flutter/test/pdf_large/sample_1500.pdf` exists.
  - Re-running `flutter test test/data/database_migration_test.dart` with a temporary
    `.venv -> /tmp/m10venv` symlink passed **22/22** tests, including both Python interop tests.
    The symlink was removed afterward. The test helper `pythonPath()` only checks the project
    `.venv`; it does not use an environment variable.
  - No test opens a populated Python-created data folder inside the **built** Linux app or on a
    device. Runtime verification only created a fresh WAL database.
  - WAL -> DELETE fallback is implemented in code but no forced WAL-unavailable filesystem
    (FAT32/mobile/network) was tested.
  - Android/iOS use new app-private data folders; existing users' Python desktop data migration
    to mobile was not tested and is not a supported transfer path by design.
- **Reproduction steps:**
  1. Inspect `/tmp/m10_full_test.log` lines 406-410.
  2. Run `cd flutter && flutter test test/data/database_migration_test.dart` without `.venv`:
     the two tests report "Python virtualenv not available".
  3. Create a temporary project `.venv` pointing at `/tmp/m10venv`, rerun the same test:
     all 22 pass.
  4. Check for a populated-data upgrade test of `main.dart`/built app: none exists.
- **Required fix:**
  - Make the Python path configurable (for example a `PYTHON` environment variable) or provision
    `.venv` in CI so the compatibility tests cannot silently skip.
  - Run the full suite with those tests active and correct the M10 record (RB-09).
  - Add an end-to-end upgrade test: copy a populated Python data folder (PDFs, qstate, exams,
    notes, categories, snapshots, settings), start the Flutter app using that copy, verify all
    rows and files are preserved, verify the `before-flutter` backup, then open the database and
    backup with Python again.
  - Exercise rollback and the WAL fallback on a filesystem/device where WAL cannot be used.
- **Can be verified in the current environment:** Partially. The cross-runtime database tests
  pass on Linux x64 with the temporary venv. Device/FAT32/WAL fallback and an upgrade through the
  GUI/built app cannot be fully verified here (no GUI rendering/device).

## RB-03 - Real UNEC PDF parser compatibility

- **Severity:** High.
- **Affected platform:** All platforms (shared Dart parser and PDFium extraction).
- **Affected functionality:** Importing, parsing, question extraction, images/formulas and
  fingerprints for real UNEC PDFs.
- **Evidence:**
  - Only one real PDF exists: `example/UNEC__1766473181.pdf` (8.9 MB, 166 pages, 700 questions).
    `test/real_pdf/UNEC__1766473181.reference.json.gz` is its permanent reference.
  - The other 21 fixtures in `flutter/test/fixtures/pdf/` are generated synthetic fixtures
    (`sample_40` plus rotation/crop/font/layout cases). The migration risk register R-01 calls
    for at least 10 real UNEC PDFs.
  - The real baseline test passes on Linux x64 (M10 log; report section 4), but other producers,
    fonts, scanned files, encrypted files and very large real exams are not covered by real
    data.
- **Reproduction steps:**
  1. Run `ls example/` and `find flutter/test/fixtures/pdf -name '*.pdf' | wc -l`.
     Result: one real UNEC PDF, 21 synthetic fixtures.
  2. Run `flutter test test/pdf/real_pdf_baseline_test.dart` (Linux x64); it passes for the one
     supplied PDF.
  3. Import any different real UNEC PDF: no reference comparison exists.
- **Required fix:** Obtain a representative set of real UNEC PDFs (at least the R-01 target of
  10, covering different producers/fonts/layouts/scanned/encrypted files), generate Python
  reference dumps with the unmodified parser, compare Flutter output and rendering, and record
  the limits. Do not use synthetic fixtures as a substitute for this corpus.
- **Can be verified in the current environment:** No. The environment has only one real PDF.

## RB-04 - Android physical-device verification

- **Severity:** High.
- **Affected platform:** Android (phones/tablets; all supported ABIs).
- **Affected functionality:** First launch, SAF document picker, app-storage PDF copy, export
  destinations, system Back, lifecycle/backgrounding, clipboard, touch/keyboard, fullscreen
  setting, performance and memory.
- **Evidence:**
  - No Android device or emulator is available in the environment. The APK was built and
    inspected only; it was not installed or run.
  - The APK is signed with `CN=Android Debug` (see RB-08).
  - Real file picker, save destination, clipboard, sharing, Back gesture, lifecycle save/resume
    and UI rendering are covered only by Dart unit/widget tests with fakes or mocks.
- **Reproduction steps:**
  1. Compare `build/app/outputs/flutter-apk/app-release.apk` existence with the lack of any
     installation/run log (`adb`, emulator or device evidence).
  2. Inspect `test/services/m10_platform_hardening_test.dart` and `test/services/import_service_test.dart`:
     they inject fake pickers/platform paths; no device test exists.
- **Required fix:** Install a signed release candidate on at least one physical Android device
  (and an emulator/other ABI if possible). Run `RELEASE_QA_CHECKLIST.md` on it. Capture results
  per device/Android version. Verify SAF copy of PDFs, USB/file-manager access to exports,
  system Back during an exam, background/foreground snapshot save, clipboard, and large PDF
  memory/performance.
- **Can be verified in the current environment:** No.

## RB-05 - Windows, macOS and iOS build verification

- **Severity:** High.
- **Affected platform:** Windows, macOS, iOS.
- **Affected functionality:** The entire application on these platforms, including native
  plugins, PDFium, data paths, sandbox and window behavior.
- **Evidence:**
  - There are no `flutter/build/windows`, `flutter/build/macos` or `flutter/build/ios`
    directories. No release build was produced for these targets here.
  - The environment has no MSVC, Xcode or macOS. `.github/workflows/flutter.yml` defines the
    five-target matrix and artifact upload, but the workflow has not been run.
  - macOS `MainFlutterWindow.swift` adds the `exam_trainer/platform` `openFolder` method channel
    using `flutterViewController.engine.binaryMessenger` and `NSWorkspace.shared.open`; this
    Swift code was never compiled.
  - Windows/macOS/iOS plugin registration and native PDFium packaging are unverified in an
    actual build.
- **Reproduction steps:**
  1. Run `ls flutter/build/windows flutter/build/macos flutter/build/ios`: none exist.
  2. Check CI runs/artifacts for this worktree: none were executed here; only workflow YAML is
     present.
  3. Read `M10_FINAL_REPORT.md` section 3: all three rows say "Not run".
- **Required fix:** Run the CI workflow (or local builds on those OSes) for Windows x64, macOS
  and iOS (`--no-codesign` for the unsigned verification build). Inspect the resulting
  executables/app bundles, native PDFium libraries and metadata, then smoke-test them on real
  machines/simulator. Compile and exercise the macOS Swift channel. Configure and verify
  signing/notarization separately (RB-10).
- **Can be verified in the current environment:** No.

## RB-06 - Linux GUI rendering verification

- **Severity:** High.
- **Affected platform:** Linux x64 (built bundle).
- **Affected functionality:** Real rendered UI, visual layout, dialogs, charts, icons, PDF viewer
  images, fullscreen under a window manager, clipboard, native file picker.
- **Evidence:**
  - The release bundle launches under Xvfb, creates the `Exam Trainer` window at 1180x800
    centered on 1280x900, and creates the data folder with `exam_trainer.db`, `-wal`, `-shm`,
    `backups/` and `cache/`.
  - The app log reports `Failed to create OpenGL context: No GL implementation is available`.
  - `/tmp/m10_artifacts/linux_home.png` (1280x900) has mean RGB `[0.0, 0.0, 0.0]` and extrema
    `(0,0)` for every channel - the image is completely black.
  - All UI visual QA used Flutter golden images (13 PNG files) and widget tests, not a running
    app window. Goldens are renderer-generated and cannot verify real GTK/OpenGL/window manager
    behavior.
- **Reproduction steps:**
  1. Run the bundle on a desktop with working OpenGL or inspect the Xvfb log/screenshot:
     `python -c` with Pillow shows all pixels are zero.
  2. Start the bundle on a normal Linux desktop and try F11, Escape, light/dark theme and resizing.
- **Required fix:** Run the Linux release bundle on a real Linux desktop session with working
  OpenGL (or fix the test VM's EGL/llvmpipe setup). Execute the manual checklist for rendering,
  fullscreen under a window manager, native file picker, clipboard, fonts/Azerbaijani text and
  PDF image display. Record distro/GPU/driver details.
- **Can be verified in the current environment:** No as configured. The VM's GL stack failed;
  only window geometry and data creation were observed.

## RB-07 - PDF export compatibility

- **Severity:** Medium.
- **Affected platform:** All platforms (shared exporter); mobile save paths.
- **Affected functionality:** Results PDF export from Results/History.
- **Evidence:**
  - Both reports from `test/fixtures/export/session_results.json` are 4 A4 pages and have matching
    content/order/sections/scores/notes/options, but differ in layout:
    Flutter page 1 ends after question 4 option C; Python page 1 includes option D. Flutter puts
    question 14 header/stem at the bottom of page 3 with its image/options on page 4; Python puts
    question 14 entirely on page 4. Python page 2 also splits question 9.
  - Python report: 513,188 bytes, raster (no embedded fonts/extractable text), Title
    `python_report`. Flutter report: 27,151 bytes, vector NotoSans-Regular/Bold, Title
    `Exam results`, Producer `dart_pdf`. Metadata differs.
  - `flutter/lib/services/export/report_pdf_exporter.dart` loads only
    `NotoSans-Regular.ttf` and `NotoSans-Bold.ttf` (no symbol/emoji fallback). Notes or question
    text with symbols outside Noto Sans can render as boxes in the exported report.
  - Comparison uses one synthetic session fixture only; no real session export was opened on a
    device or printed/viewed in a PDF viewer on another platform.
- **Reproduction steps:**
  1. Inspect `/tmp/m10_artifacts/compare.txt` and rendered page PNGs (`python_report_p1..4.png`,
     `flutter_report_p1..4.png`).
  2. Open both PDFs in a PDF viewer and compare page breaks.
  3. Export a result with a note containing `✔`, `⚑` or an emoji and inspect the PDF.
  4. Export on Android/iOS to confirm where the file lands.
- **Required fix:** Decide whether the page-break differences are accepted or adjust the layout;
  add the bundled symbol/emoji fonts as fallback to the report; verify Azerbaijani and unusual
  glyphs in notes; test real session exports with images/formulas and on device save paths.
  Document the accepted differences. Do not claim pixel parity with Pillow.
- **Can be verified in the current environment:** Partially. PDF generation and side-by-side
  rendered comparison are available; real-device save and exotic-glyph cases are not verified.

## RB-08 - Android release signing

- **Severity:** High.
- **Affected platform:** Android.
- **Affected functionality:** Installing/publishing a production APK/AAB and future upgrades.
- **Evidence:**
  - `flutter/android/app/build.gradle.kts` falls back to `signingConfigs.getByName("debug")`
    when no keystore is configured.
  - `apksigner verify --print-certs` reports `Signer #1 certificate DN: C=US, O=Android,
    CN=Android Debug`, SHA-256
    `cd17f55f511ade752c22c6f8a5fa58c53ec35114947a7a27279316c1833f7455`.
  - No `android/key.properties` or release keystore exists in the environment. The
    `REQUIRE_RELEASE_SIGNING=1` guard is implemented but was not exercised with a real keystore.
- **Reproduction steps:**
  1. Run `source /tmp/m10env_android.sh && /tmp/m10android/sdk/build-tools/36.0.0/apksigner verify --print-certs flutter/build/app/outputs/flutter-apk/app-release.apk`.
  2. Check for `flutter/android/key.properties`: absent.
- **Required fix:** Create a release keystore outside the repository, configure
  `android/key.properties` or `ANDROID_KEYSTORE_*` variables, build with
  `REQUIRE_RELEASE_SIGNING=1`, verify the certificate is not `Android Debug`, build an AAB for
  store upload, and test an install/upgrade path signed with the release key.
- **Can be verified in the current environment:** No (no release keystore; the guard/field logic
  can be reviewed but not proven with real credentials).

## RB-09 - M10 verification record accuracy

- **Severity:** Medium.
- **Affected platform:** Documentation/QA process (not application runtime).
- **Affected functionality:** Trustworthiness of the release evidence.
- **Evidence:**
  - `M10_FINAL_REPORT.md` (lines 41-42), `FLUTTER_MIGRATION_LOG.md` (lines 1026-1027 and 1055)
    and `M10_RELEASE_NOTES.md` say the 2 skipped tests were the 1500-question performance test
    and its companion.
  - `/tmp/m10_full_test.log` lines 407-410 show the skipped tests were the two Python
    cross-runtime database tests (`Python virtualenv not available`). The 1500-question test
    appears in the same log and ran because `flutter/test/pdf_large/sample_1500.pdf` exists.
  - A clean targeted run without a project `.venv` reproduces the skip; with a temporary
    `.venv -> /tmp/m10venv`, `flutter test test/data/database_migration_test.dart` passes 22/22.
- **Reproduction steps:**
  1. Run `grep -nE 'virtualenv|1500-question' /tmp/m10_full_test.log`.
  2. Run the database migration test with and without a project `.venv`.
- **Required fix:** Correct the M10 report, log and release notes to name the actual skipped
  tests and report the targeted rerun result. Make the test helper use an explicit Python path
  so CI runs the tests; then rerun and record the full suite. Do not hide skips.
- **Can be verified in the current environment:** Yes.

## RB-10 - Windows/macOS installers, Apple/Windows signing and store metadata

- **Severity:** High.
- **Affected platform:** Windows, macOS, iOS.
- **Affected functionality:** Distribution, Gatekeeper/SmartScreen trust, App Store/Play Store
  submission and privacy declarations.
- **Evidence:**
  - No Windows installer (MSI/EXE packaging), macOS DMG, notarized app or iOS archive exists.
  - No signing certificates/teams/provisioning profiles are in the repository or environment.
  - No store listings, screenshots, privacy policy or platform privacy declarations
    (for example Apple privacy manifest) were found; M10 release notes list them as not prepared.
- **Reproduction steps:** Inspect repository for signing configs/metadata; check `flutter/build`
  for only Linux/Android outputs; review `M10_RELEASE_NOTES.md` known issue 11.
- **Required fix:** Prepare signing and notarization for macOS, Authenticode for Windows, an iOS
  archive with a team/profile, installers, store metadata/screenshots and required privacy
  declarations. Verify Gatekeeper/SmartScreen/App Store validation on the target OSes.
- **Can be verified in the current environment:** No.

## RB-11 - Mobile export and data-folder usability

- **Severity:** Medium.
- **Affected platform:** Android, iOS.
- **Affected functionality:** Finding exported PDF/CSV/JSON files; opening app data folder;
  sharing results.
- **Evidence:**
  - When `file_selector` has no save dialog, Android writes exports to the app-specific external
    files directory (`getExternalStorageDirectory()`), iOS writes to the app Documents folder.
    There is no share sheet (`M10_RELEASE_NOTES.md` known issue 6; `file_save_service.dart`).
  - Android/iOS "Open data folder" throws `UnsupportedError`; Settings shows the path and
    message.
  - iOS `UIFileSharingEnabled`/`LSSupportsOpeningDocumentsInPlace` are set, so Documents is
    visible in the Files app; Android app-specific external storage may not appear in common
    file managers without USB/file-manager access.
  - No device observation of where files appear or whether users can open them.
- **Reproduction steps:** On a device, use Settings -> Open data folder; export results/CSV/JSON
  and try to find/open/share the file from the system file manager. Static evidence:
  `lib/services/file_save_service.dart`, `lib/services/platform_service.dart`.
- **Required fix:** Validate the real save flow on Android/iOS. Decide whether a share/save-to-
  Files action is required for release; at minimum document the destination in the UI and QA
  checklist. Test with file managers and USB access.
- **Can be verified in the current environment:** No.

## RB-12 - Desktop fullscreen, clipboard, and native picker verification

- **Severity:** Medium.
- **Affected platform:** Windows, macOS, Linux.
- **Affected functionality:** Fullscreen F11/Escape/auto-fullscreen, clipboard copy buttons,
  native open/save file dialogs, window minimum/clamp/center.
- **Evidence:**
  - `WindowManagerService` and `NoopWindowService` behavior is tested through Dart tests with
    mocked method channels; Linux bundle launches but rendering fails (RB-06), so real F11/Escape
    under a WM was not observed.
  - Clipboard tests mock `SystemChannels.platform`; no real clipboard read/write was exercised.
  - `file_selector` save/open dialogs and `PlatformService.openFolder` (xdg-open, explorer,
    NSWorkspace) are tested with fakes or not executed on the actual desktop.
- **Reproduction steps:** Run the platform integration cases in `RELEASE_QA_CHECKLIST.md` on
  Windows, macOS and a real Linux desktop.
- **Required fix:** Complete the desktop manual matrix on real desktops, including F11, Escape,
  exam auto-fullscreen, clipboard buttons, save/open dialogs, data-folder open and window resize.
- **Can be verified in the current environment:** Partially (logic/widget tests only; no real
  desktop rendering/OS dialog verification).

## RB-13 - Linux bundle portability and packaging

- **Severity:** Medium.
- **Affected platform:** Linux x64.
- **Affected functionality:** Running the bundle on clean/older Linux distributions; installation.
- **Evidence:**
  - The build used a local Ubuntu 24.04 sysroot under `/tmp/m10sysroot`, not a documented clean
    container or oldest-supported-distro image.
  - `ldd` on the launcher in the base environment reports GTK/Pango/Cairo/GLib libraries "not
    found" because they exist only in the local sysroot; the bundle requires a desktop GTK 3
    runtime on the target system. No AppImage, .deb or Flatpak package was produced.
  - Only Ubuntu 24.04 sysroot libraries were used; glibc compatibility with older distros was
    not tested.
- **Reproduction steps:** Inspect `flutter/build/linux/x64/release/bundle/lib` and run `ldd`
  without the sysroot environment; inspect build documentation/CI for the Linux image.
- **Required fix:** Build/test the bundle on the oldest supported Linux distro or a documented
  container; list runtime dependencies (GTK 3, X11); test on a clean machine; decide whether a
  package format is needed for release.
- **Can be verified in the current environment:** Partially (the bundle exists; clean-machine
  testing is not available here).

---

## Suggested fix order (for planning only; no fixes applied)

1. RB-01 PDFium notices/licensing and RB-09 evidence correction (documentation/packaging work
   that can start immediately).
2. RB-02 database upgrade E2E and test-runner environment; RB-05 and RB-08 platform builds and
   signing/CI execution.
3. RB-04, RB-06, RB-12 device/desktop execution using `RELEASE_QA_CHECKLIST.md`.
4. RB-03 real corpus expansion, RB-07 export fixes, RB-10 store/signing package, RB-11 mobile
   save UX, RB-13 Linux packaging.

Release verdict remains **not release-ready** until all Critical/High blockers are closed with
evidence.
