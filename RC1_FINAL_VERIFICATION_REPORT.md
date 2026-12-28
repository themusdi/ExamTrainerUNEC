# RC1 Final Verification Report

Date: 2026-12-28
Scope: ExamTrainerUNEC Flutter migration, RC1 final verification phase.
Worktree: `/workspace/chats/955d2d74766072b03b64e402`, branch
`freebuff/955d2d74766072b03b64e402` (no commit, push or publish was made).

This phase did not add features or redesign the app. Existing functionality was preserved. No
existing test was weakened or removed, and no user data was modified. The Python reference
application and its data were not changed. For the public release branch, the local QA package
directory `RC1_ANDROID_QA/` and the confidential real UNEC PDF and derived reference are not
committed; the CI-built test APK is attached to the GitHub prerelease instead.

## 1. Goal and verdict

**Is RC1 ready for owner-led manual testing?** **Yes, for the two locally runnable targets:**

- **Linux x64 desktop:** the release bundle was rebuilt, rendered in a real X server with a
  software OpenGL driver and an Openbox window manager, and exercised with the seeded Python
  data folder. First-run Help, empty/populated Home, History, Results review with real PDF
  content, F11/Escape fullscreen and the real X clipboard were observed. See section 3 and
  `rc1_verification_logs/screenshots/`.
- **Android internal test package:** a fresh release APK was built, signed with a throwaway
  test key (not the Android Debug certificate, not a production key), verified for native
  libraries/notices and copied to `RC1_ANDROID_QA/`. `ANDROID_MANUAL_QA.md` gives the manual
  test plan. It was **not installed or run on a device**.

**Is RC1 release-ready?** **No.** Windows, macOS and iOS builds are configured in CI but not
executed; physical Android/iOS testing is not done; only one real UNEC PDF exists; production
signing, installers and store metadata are missing; native file picker on the test VM is blocked
by the stripped sysroot; clean-distro Linux packaging is not verified.

## 2. Blocker status summary

Only the allowed statuses are used.

| Blocker | Current status | Short reason |
|---|---|---|
| RB-01 PDFium notices and licensing | **Resolved** | Engineering work complete; repository, Linux bundle and APK notices pass; CI checks are wired for all five targets. External legal review is still recommended. |
| RB-02 Python database upgrade and data preservation | **Partially Resolved** | Automatically tested, and a real populated Python folder was opened/upgraded in the running Linux GUI with backups and Python readback. Real-device upgrade and real power-loss cases remain. |
| RB-03 Real UNEC PDF parser compatibility | **Requires Owner Action** | Only one real PDF is available. Exact additional sample requirements are in section 4. |
| RB-04 Android physical-device verification | **Requires Owner Action** | No device or emulator exists here. Test package and steps are ready. |
| RB-05 Windows, macOS and iOS build verification | **Blocked by Environment** | No MSVC/Xcode/macOS, and this phase cannot push/trigger CI. Workflow and artifact checks are ready. |
| RB-06 Linux GUI rendering verification | **Resolved** | Real rendered window, dialogs, screens and PDF content were observed under dummy Xorg + Openbox + software GL. Scope note: native picker is tracked under RB-12 and blocked by the sysroot. |
| RB-07 PDF export compatibility | **Partially Resolved** | Symbol/math/emoji fallback is embedded and verified, including extraction and visual review; multi-session/filter/image tests pass. Device save, third-party viewers and page-break acceptance remain. |
| RB-08 Android release signing | **Requires Owner Action** | Signing path works with a throwaway key and the APK is not debug-signed. Production keystore, AAB and upgrade path need owner credentials. |
| RB-09 M10 verification record accuracy | **Resolved** | Records corrected in the prior phase and rechecked; full suite now 629 passed, 0 skipped with Python required. |
| RB-10 Windows/macOS installers, Apple/Windows signing and store metadata | **Requires Owner Action** | No certificates, installers, notarization or store metadata exist. |
| RB-11 Mobile export and data-folder usability | **Requires Owner Action** | Needs a real Android/iOS device run; steps are in the Android QA guide and checklist section M/P. |
| RB-12 Desktop fullscreen, clipboard and native picker verification | **Partially Resolved** | Linux F11/Escape under Openbox and real X clipboard verified; native GTK picker is blocked by the test sysroot; Windows/macOS desktops unverified. |
| RB-13 Linux bundle portability and packaging | **Partially Resolved** | Bundle builds and packages correctly; launcher/sqlite need glibc 2.34 and GTK 3 runtime. Clean older-distro test and package format remain. |

## 2.1 Per-blocker verification record

Each entry gives the five required fields. Evidence details are in the sections that follow.

### RB-01 - PDFium third-party notices and licensing

- **Current status:** Resolved (engineering; legal review is external).
- **Evidence:** 21 upstream licence files plus the packaging licence (22 files) are present in
the repository, the Linux bundle and the APK; `verify_pdfium_notices.py` passes for all three.
- **Changes made:** Earlier phase added unmodified notices, manifest and verifier. This phase
added per-platform artifact/notice verification to the CI build matrix.
- **Test results:** `verify_pdfium_notices.py --linux-bundle ...` PASS;
`verify_pdfium_notices.py --apk ...` PASS; new artifact verifier PASS for Linux and Android;
CI YAML parsed. Windows/macOS/iOS notice checks are configured but not exercised locally.
- **Remaining requirements:** External legal review if the owner requires it; run CI to
confirm notice checks in Windows/macOS/iOS build artifacts.

### RB-02 - Python database upgrade and data preservation

- **Current status:** Partially Resolved.
- **Evidence:** 24 targeted database tests pass; a real populated Python folder was opened and
upgraded in the running Linux GUI, producing `before-flutter` and `auto` backups, WAL mode,
all rows/notes preserved and unchanged source PDF hash. Details in section 6.
- **Changes made:** No product code change in this phase; database tests were re-run and the
GUI upgrade was exercised. Earlier phase fixed WAL fallback and added the E2E Python upgrade test.
- **Test results:** Full suite 629 passed, 0 skipped; database tests 24/24; Python suite 39 OK;
GUI upgrade verified with Python readback.
- **Remaining requirements:** Device data-folder upgrade (RB-04/RB-11); real power-loss or
mid-write corruption test; visible warning when backups fail; documented/implemented restore
flow beyond manual copy; multi-instance write testing.

### RB-03 - Real UNEC PDF parser compatibility

- **Current status:** Requires Owner Action.
- **Evidence:** Only `example/UNEC__1766473181.pdf` is real. Audit in section 4 measures 166
pages, 700 questions, 5,555 items, 1,081 images, two fonts, all rotation 0, single column, and
page 166 with no text. Coverage gaps are listed per requested category.
- **Changes made:** Added `flutter/tool/audit_real_pdf_coverage.py` and the sample requirement
table; no parser change was needed for the supplied real baseline (baseline test passes).
- **Test results:** Audit script completed and matched the recorded reference SHA-256; real
baseline test passes in the full suite; no additional real PDF could be tested.
- **Remaining requirements:** Owner must supply at least 9 additional real UNEC PDFs covering
different producers, multi-column layouts, fonts/sizes, rotated/cropped pages, unusual
numbering, scanned/empty/malformed/encrypted documents and a very large exam; generate Python
references and add parity tests.

### RB-04 - Android physical-device verification

- **Current status:** Requires Owner Action.
- **Evidence:** No device or emulator exists in this environment; the APK was verified only as
a package and was not installed. `ANDROID_MANUAL_QA.md` and `RELEASE_QA_CHECKLIST.md` contain
the test steps.
- **Changes made:** Built a fresh internal test-signed APK, verified its checksum/libraries/
notices, added `RC1_ANDROID_QA/` and wrote `ANDROID_MANUAL_QA.md`.
- **Test results:** Package/artifact/signing checks PASS; no device run was performed, so no
runtime result is claimed.
- **Remaining requirements:** Install the test APK on a disposable physical device and run
`ANDROID_MANUAL_QA.md` (import/SAF, six modes, autosave/interruption/recovery, results/history/
bookmarks/revision/settings, export/file access, Back and background behavior, rotation and
large PDF). Record device/OS/ABI and Pass/Fail/Blocked evidence.

### RB-05 - Windows, macOS and iOS build verification

- **Current status:** Blocked by Environment.
- **Evidence:** Local commands failed before building: Windows exit 1 (host unsupported), macOS
iOS exit 64 (`--release` unavailable on this Linux Flutter host); no artifacts exist. CI matrix
is configured but no CI run exists. See section 5 and `unsupported_platform_builds.log`.
- **Changes made:** Updated the workflow with Python setup, per-platform native/artifact
verification and Android certificate verification; added `verify_platform_artifacts.py`.
- **Test results:** Linux and Android artifact checks PASS; CI YAML parses; Windows/macOS/iOS
builds and their verifier paths were not exercised.
- **Remaining requirements:** Push/trigger the workflow or build on Windows/macOS/Xcode;
fix any platform packaging path mismatch; inspect PDFium libraries, notices, Swift runner code
and metadata; smoke-test each built app on the matching OS. Build success alone is not runtime
verification.

### RB-06 - Linux GUI rendering verification

- **Current status:** Resolved.
- **Evidence:** Real rendered screenshots under dummy Xorg + software OpenGL + Openbox:
first-run Help, empty/populated Home, History, Results review with real PDF content, F11/Escape
fullscreen, and real X clipboard. Paths are in section 10.
- **Changes made:** No product code change; the test environment's GL/Xorg setup was restored
and used to run the release bundle.
- **Test results:** Rendered pixel content observed and screenshots saved; window title/geometry
and fullscreen state checked with window-manager tools; clipboard text read with `xclip`.
- **Remaining requirements:** None for rendering in this test environment. Native file picker
is still blocked by the sysroot (RB-12); a normal GPU/Wayland/clean-distro desktop check is
recommended (RB-13).

### RB-07 - PDF export compatibility

- **Current status:** Partially Resolved.
- **Evidence:** Export tests 4/4 pass; fallback fonts are embedded and extracted; rendered
multi-question PDF page shows Azerbaijani, symbol/math/emoji notes, images and filtered order;
Flutter vs Python fixture reports both have 4 A4 pages with matching score/content/order.
Differences: raster vs vector, metadata, page breaks. See section 7.
- **Changes made:** Added the multi-question/filter/image/fallback export test; no exporter code
change in this phase (fallback fonts were added in the resolution phase).
- **Test results:** `m10_report_export_test.dart` 4/4; full suite 629 passed; rendered PDFs and
PNGs saved under `rc1_verification_logs/exports/`.
- **Remaining requirements:** Decide acceptance of page-break differences; test real-device
save destination and third-party viewer/print; test real UNEC session export; check more
exotic glyphs. No pixel parity is claimed.

### RB-08 - Android release signing

- **Current status:** Requires Owner Action.
- **Evidence:** QA APK signer is `CN=Exam Trainer RC1 Test Key, O=Exam Trainer`, not
`CN=Android Debug`; signing guard works with throwaway key outside the repo. No production
keystore exists; no key/password is tracked or included in the QA package.
- **Changes made:** Rebuilt the test-signed APK with `REQUIRE_RELEASE_SIGNING=1`; added CI
secret wiring and an Android certificate step that rejects Debug when secrets are configured.
- **Test results:** `apksigner verify --print-certs` PASS; artifact verification PASS; full
suite PASS. Production signing was not tested because no authorized credentials exist.
- **Remaining requirements:** Owner must provide Android production keystore secrets
(`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
`ANDROID_KEY_PASSWORD`), build an AAB with `flutter build appbundle --release`, keep the
keystore backed up, and test clean install/upgrade signed with the production key. Never
publish the throwaway-key QA APK.

### RB-09 - M10 verification record accuracy

- **Current status:** Resolved.
- **Evidence:** M10 report/release notes/log corrected in the prior phase; this phase records
new counts (629 passed, 0 skipped) and logs in `rc1_verification_logs/`.
- **Changes made:** Updated migration log and README status to link this phase's report and
exact test counts; no test was skipped or removed.
- **Test results:** Full suite 629 passed, 0 skipped with Python required; Python suite 39 OK;
format/analyze clean.
- **Remaining requirements:** None for record accuracy; future phases must keep counts/logs
updated.

### RB-10 - Windows/macOS installers, Apple/Windows signing and store metadata

- **Current status:** Requires Owner Action.
- **Evidence:** No certificates, provisioning profiles, notarization, MSI/DMG, privacy
manifest/listings or store metadata exist in the repository or environment.
- **Changes made:** Documented exact owner inputs in section 9; no installer or signing work
could be performed without credentials/OS toolchains.
- **Test results:** None possible here; no platform artifact exists.
- **Remaining requirements:** Apple Developer team/certificates/provisioning profiles/
notarization; Windows Authenticode certificate and installer; store listings/screenshots/
privacy declarations; CI signing/notarization jobs; verify Gatekeeper/SmartScreen/store
validation on target systems.

### RB-11 - Mobile export and data-folder usability

- **Current status:** Requires Owner Action.
- **Evidence:** Static behavior is documented: mobile fallback exports go to Android
app-specific external files or iOS Documents; there is no share sheet; Open data folder shows a
message on mobile. No device run exists.
- **Changes made:** Added Android export/file-access steps (G-01 to G-07) and mobile data-folder
steps to `ANDROID_MANUAL_QA.md`; no product code change.
- **Test results:** Existing unit/widget tests pass in the full suite; no device observation.
- **Remaining requirements:** Run export/share/file-manager checks on Android and iOS; decide
whether a share/save-to-Files action is required; record exact paths.

### RB-12 - Desktop fullscreen, clipboard and native picker verification

- **Current status:** Partially Resolved.
- **Evidence:** Linux: F11 set fullscreen state and Escape restored 1180x800; real X clipboard
returned `1,2` and summary text. Native GTK picker crashed in the stripped sysroot
(gdk-pixbuf `Unrecognized image file format`); Windows/macOS not run.
- **Changes made:** No product code change; tested the existing window-manager and clipboard
behavior in the real Linux window.
- **Test results:** Linux fullscreen/Escape and clipboard PASS; native picker Blocked by test
sysroot; existing mocked/widget tests pass; Windows/macOS desktop checks not performed.
- **Remaining requirements:** Test native open/save dialogs, `xdg-open`/Finder/Explorer,
fullscreen, clipboard and auto-fullscreen on real Linux, Windows and macOS desktops.

### RB-13 - Linux bundle portability and packaging

- **Current status:** Partially Resolved.
- **Evidence:** Release bundle rebuilt and verified; launcher/sqlite need GLIBC 2.34, PDFium
2.16 and Flutter GTK 2.18; bundle requires a GTK 3/X11 desktop runtime. Built on a local Ubuntu
24.04 sysroot; no AppImage/.deb/Flatpak.
- **Changes made:** Rebuilt the bundle, verified libraries/notices and documented runtime
requirements and limitations in section 10 and `flutter/README.md`.
- **Test results:** Linux build exit 0; artifact/notice verification PASS; GUI run under dummy
Xorg/Openbox PASS; no clean-machine or older-distro test.
- **Remaining requirements:** Test on the oldest supported Linux distro with GTK 3/X11; decide
whether AppImage/.deb/Flatpak packaging is needed; verify GPU/Wayland desktops.

## 3. Environment and verification inputs

- Flutter 3.50.4 / Dart 3.14.4, pinned in `.github/workflows/flutter.yml`.
- Ubuntu 24.04 workspace with restored local sysroot `/tmp/m10sysroot`; installed GTK/X11
  runtime libraries come from that sysroot.
- Linux GUI: dummy Xorg display `:92` with restored sysroot GLX/swrast (`libglx.so`,
  `swrast_dri.so`, dummy video driver and an xkb path shim), Openbox window manager
  (`Clearlooks-3.4` theme), `LIBGL_ALWAYS_SOFTWARE=1`, `GDK_BACKEND=x11`. The app rendered
  through Impeller's OpenGL ES surface. Screenshots: `rc1_verification_logs/screenshots/`.
- Android: JDK 17, Android SDK platform/build-tools 36.0.0, NDK/CMake per Flutter config.
- Python cross-runtime environment: `/tmp/rc1venv` with project requirements, `reportlab`,
  `pypdf`, `pypdfium2`, `fonttools`, `pyyaml` (verification only).
- No physical Android/iOS device, no MSVC, no Xcode/macOS, no production signing credentials,
  and no additional real UNEC PDFs were available.
- All logs and artifacts from this phase are in `rc1_verification_logs/`; the QA APK is in
  `RC1_ANDROID_QA/`.

## 4. PDF parser verification (RB-03)

Audit tool: `flutter/tool/audit_real_pdf_coverage.py` (new).
Output: `rc1_verification_logs/real_pdf_coverage_audit.txt`.
Baseline: `example/UNEC__1766473181.pdf`, SHA-256
`a047616e00fcfc6544d4446c6c3906e20b95535deaf6cffedfd678bfb972a162` (9,234,236 bytes), the
only real UNEC PDF in the repository. The other 21 fixtures are synthetic.

### Measured baseline

| Item | Result |
|---|---|
| Pages / questions / items | 166 / 700 / 5,555 |
| Text lines / images | 4,487 / 1,081 |
| Page size / boxes | 595x842 pt on all pages; MediaBox and CropBox origin (0,0) on all pages |
| Rotated pages | 0 (all pages rotation 0) |
| PDF producer | iText 5.3.3 (AGPL version), unencrypted |
| Fonts | `/TJGBTI+TimesNewRomanPSMT` on 166 pages; `/Times-Bold` on 165 pages |
| Line heights in reference | 10.0 pt on 4,486 lines; 8.0 pt on 1 line |
| Azerbaijani lines | 2,280 lines contain `ə ğ ı İ ö ş ü ç` |
| Symbol/bullet lines | 3,499 lines contain `•`, `√` and similar marks |
| Question numbers | 1..700, no missing, no duplicates |
| Option counts | 4 options on 2 questions; 5 options on 698 questions |
| Image items in questions | 140 stem images and 941 option images |
| Pages without text / without images | 1 page without text (page 166, 1 image only); 8 pages without images |
| Single-column check | 0 pages with 3 or more lines starting at x > 300 pt |

### Coverage against requested categories

| Category | Current coverage | Gap |
|---|---|---|
| Multi-column layouts | Not covered | Baseline is single-column. |
| Different fonts and sizes | Not covered | Only Times New Roman/Bold subset and 8/10 pt line heights from one producer. |
| Azerbaijani characters | Partly covered | Many real Azerbaijani lines, but only one font/producer. |
| Images and diagrams | Partly covered | 158 pages contain images, including image items inside stems/options; no real scanned page or varied real image source. |
| Unusual numbering | Partly covered | Simple contiguous 1..700 and 4/5 options only; no prefixed/roman/duplicate/out-of-order numbering. |
| Rotated pages | Not covered | All pages have rotation 0 and the same box. |
| Large documents | Partly covered | 166 pages / 700 questions / 8.9 MB; no real >300-page or >1500-question exam. |
| Empty or malformed pages | Partly covered | Page 166 has zero text lines and one image; no blank page, truncated file, encrypted file or malformed page in the real set. |
| Different producer/export tool | Not covered | One iText producer only. |

No additional real PDFs were available, so no real-world parser evidence was fabricated. The
exact minimum sample plan is below.

### Exact sample requirements for owner action

R-01 asks for at least 10 real UNEC PDFs. At least **9 additional real, non-synthetic PDFs** are
needed. Choose files that cover each row; one file may cover more than one category.

| Sample need | Minimum requirement |
|---|---|
| Different producer | At least two other producers/export paths (for example Word, Google Docs, LaTeX, InDesign or a scanner). |
| Multi-column/mixed layout | At least one two-column or mixed-column exam, and one with tables/formulas. |
| Fonts/sizes/script | At least one with different embedded/subset/Type0/CID fonts and mixed font sizes; keep Azerbaijani text and unusual punctuation. |
| Rotated/cropped pages | At least one with 90/180/270-degree pages and/or non-zero MediaBox/CropBox origin. |
| Image-heavy/scanned | At least one scanned/image-only exam; one with diagrams/formulas and inline images; one PDF with no questions. |
| Numbering variants | At least one with unusual numbering, for example sections, prefixes, repeated numbers or gaps. |
| Large and small | One real exam above 300 pages or above 1500 questions, and one very small exam (1-5 questions). |
| Encrypted/damaged | One password-protected PDF and, if available, one truncated/corrupt copy. Use copies only. |
| Duplicate/renamed | Same content under a new filename and different content with the same filename. |

For each new file record: filename, SHA-256, page count, producer/font summary, expected question
count; generate a Python reference dump with the unmodified parser; run the Flutter parser and
compare text, order, options, fingerprints and image crops; add a repeatable parity test and
record accepted differences. Obtain permission before redistributing real exam content.

## 5. CI platform builds (RB-05)

Workflow: `.github/workflows/flutter.yml` (existing file, updated in this phase). It has a test
job on `ubuntu-latest` and a five-target build matrix. This phase cannot push the branch or run
`workflow_dispatch`; **no CI job was executed**. A parsed YAML check passed and the workflow steps
were reviewed. Local attempts of the unsupported target commands were saved in
`rc1_verification_logs/unsupported_platform_builds.log`; both failed before producing any
artifact (see table). These are environment failures, not evidence of a code defect.

### Commands and results

| Platform | CI runner | Exact release build command | Result in this phase |
|---|---|---|---|
| Linux x64 | `ubuntu-latest` | `flutter build linux --release` | **Built locally, exit 0** (`rc1_verification_logs/linux_build.log`); runtime GUI checked (section 3); clean-distro/GPU runtime not checked. |
| Android | `ubuntu-latest` | `flutter build apk --release` | **Built locally, exit 0** (`android_build.log`) with test key; runtime not checked (no device). |
| Windows x64 | `windows-latest` | `flutter build windows --release` | **Failed on this Linux host, exit 1:** `"build windows" only supported on Windows hosts.` CI not triggered; configuration only. |
| macOS | `macos-latest` | `flutter build macos --release` | **Failed on this Linux host, exit 64:** `Could not find an option named "--release"` (macOS target not available here). CI not triggered; Swift `openFolder` runner code remains uncompiled. |
| iOS | `macos-latest` | `flutter build ios --release --no-codesign` | **Failed on this Linux host, exit 64:** `Could not find an option named "--release"` (iOS target not available here). CI not triggered. |

Build success is not runtime verification. Even a successful Windows/macOS/iOS CI build would
need a real machine/simulator smoke test before those platforms are verified.

### CI changes made

- Added `flutter/tool/verify_platform_artifacts.py` and a build step that runs it for every
  target. It checks the app bundle/launcher, native libraries (PDFium, the PDFium gate,
  sqlite3), Flutter frameworks on Apple bundles, ABIs on Android, and the bundled
  `assets/licenses/pdfium` notice directory.
- Added `actions/setup-python@v5` to build jobs and made all verification commands use
  `python` consistently.
- Added an Android certificate check with `apksigner verify --print-certs`:
  - when Android signing secrets are configured, a `CN=Android Debug` certificate fails the job;
  - when no keystore secret is configured, the job prints that the APK is test-only and must not
    be published.
- Kept the existing per-target `verify_pdfium_notices.py` step, artifact upload, Linux toolchain
  setup, Python-required test job and optional signing secret wiring.
- Local checks of the new script: Linux bundle PASS, Android APK PASS; record present in
  `rc1_verification_logs/artifact_verification.txt`.
- Windows/macOS/iOS verification paths in the script are **not yet exercised by a real build**;
  run the workflow and fix any path/name mismatch found there.

### Artifact and notice verification for local builds

| Target | Artifact | Native libraries | Notices | Result |
|---|---|---|---|---|
| Linux | `flutter/build/linux/x64/release/bundle/` (about 41 MB) | `libpdfium.so`, `libsqlite3.so`, `libpdfrx_pdfium_gate.so`, GTK plugin libraries present | 22 files under `data/flutter_assets/assets/licenses/pdfium/` | PASS |
| Android | `flutter/build/app/outputs/flutter-apk/app-release.apk`, 86,018,161 bytes, SHA-256 `3be0409594658fc89a35c8440a88793ab34de5386403451fcdf4a8a3f08e0041` | `libpdfium.so`, `libsqlite3.so`, `libpdfrx_pdfium_gate.so` in `arm64-v8a`, `armeabi-v7a`, `x86_64` | 22 files under `assets/flutter_assets/assets/licenses/pdfium/` | PASS |

Linux launcher SHA-256: `de95497524de245e91f0241bc36d414483520974e9fca41f830acd2b92068bd4`.
Linux `libpdfium.so` SHA-256: `1c251efce460d67437a4c76d4be9033ae2f17bf5603f5bff1af10209b94ca723`.

## 6. Database and recovery verification (RB-02, RB-09)

### Tests run

- Full Flutter suite with `PYTHON=/usr/bin/python3 EXAM_TRAINER_REQUIRE_PYTHON=1`:
  **629 passed, 0 skipped, exit 0** (`rc1_verification_logs/flutter_test_full.log`).
- Targeted `flutter test test/data/database_migration_test.dart`: **24 passed, exit 0**
  (`rc1_verification_logs/format_analyze_db.log`).
- Python reference suite (`/tmp/rc1venv/bin/python -m unittest discover -s tests`):
  **39 tests, OK** (`rc1_verification_logs/python_tests.log`).
- `dart format --output=none --set-exit-if-changed lib test integration_test tool`: **168
  files, 0 changed**; `flutter analyze`: **No issues found!**.

### What the database suite covers

- Fresh schema equal to Python fixture; full read/write of legacy v1 fixture; unversioned legacy
  database open/versioning; newer database rejected with the exact Python message.
- Dart opens, modifies and writes a database that Python reads; Python appends and Dart reads.
- Settings as Python JSON bytes with unknown keys kept; categories, PDF paths, question-state
  reconcile, exam/answers/history integrity; transactional `saveExam` rollback on a bad answer.
- One-time `before-flutter` backup only for populated databases; daily auto backup; prune to 15
  backups; backups from the Python fixture open with full data.
- End-to-end Python data folder upgrade: PDFs, categories, settings, qstate/notes/bookmarks,
  exam/answers and snapshot preserved; backups written and read back by Python.
- WAL fallback to DELETE when WAL is unavailable (`unix-dotfile` VFS), warning captured, database
  stays writable; corrupt snapshot data handled; unknown legacy tables/rows survive.

### Running-GUI upgrade evidence

A populated data folder was created by the Python `Database` and real `pdf_parser` in
`/tmp/rc1_gui_pop` (1 exam, 50.0%, 1 active mistake, 2m 00s, recent PDF "Sample 40", 2 answer
rows, notes with `✔`, `∑ √ ≤ ★`). The built Flutter Linux app was started with
`EXAM_TRAINER_DATA=/tmp/rc1_gui_pop`. Afterwards:

- `backups/` contained `exam_trainer-20261228-094834-before-flutter.db` and
  `exam_trainer-20261228-094834-auto.db`.
- Python reopened the live database and backups: `journal_mode=wal`; tables had
  `pdfs=1`, `categories=2`, `qstate=2`, `exams=1`, `exam_answers=2`, `settings=7`,
  `session_state=0`; exam row `(1, 'Sample 40', 'standard', 2, 1, 1, 50.0)`; notes preserved
  `Python note: ✔ saved` and `Second note: ∑ √ ≤ ★`; source PDF SHA-256 unchanged
  (`aeb2cfb9...9183`).
- Rendered screenshots show the populated Home, History table and Results review with stored
  summary, real PDF text and symbols. See `rc1_verification_logs/screenshots/linux_populated_home.png`,
  `linux_history.png`, `linux_history_review.png`.
- Seed data caveat: the seeded `exam_answers` row for Q2 had `chosen=0, correct=True` while the
  question bank says option 0 was wrong. The Home header therefore showed the stored 1/2 summary
  while review/clipboard recomputed 0/2. This is a Python seed inconsistency, not an upgrade
  defect.

### Remaining data-loss risks

- Auto and one-time backups catch and swallow errors by design, so a full disk or permission
  error can leave the app usable with no backup and no visible warning.
- There is no in-app restore workflow; restoring a backup is a manual file copy (checklist N5).
- There is no real power-loss or process-kill-during-write test. Transaction rollback, WAL,
  corrupt-snapshot handling and damaged-database startup are tested, but main database-file
  corruption in the middle of a write is not.
- No single-instance lock prevents Python and Flutter (or two Flutter instances) from writing
  the same folder at once; SQLite locking should prevent corruption, but `busy`/write failure
  behavior is not tested.
- Real-device upgrade from a real user's Python data folder remains unverified (RB-04/RB-11).
- Python-written answer `correct` flags are not revalidated on upgrade; inconsistent seed rows
  stay inconsistent in history (as observed above).

## 7. PDF export verification (RB-07)

### Automated tests

`flutter/test/services/m10_report_export_test.dart` now has 4 tests, all passing:

1. Report structure, A4 page size, fonts and Azerbaijani glyphs.
2. Azerbaijani report text embedded and extractable.
3. New multi-question test using `images_formulas.pdf`: Azerbaijani PDF name, mixed
   correct/wrong answers, marked question, wrong/unanswered filter, image questions, and notes
   `Qeyd: ə ğ ı İ ö ş ü ç — ✔ ✘ ⚑ ★ 😀 ∑ √ ≤` and `Son qeyd: ∑ √ ≤ 😀`. It checks:
   - PDF contains `/Title(Exam results)` and `/MediaBox[0 0 595.2 841.92]`;
   - `/BaseFont/NotoSans-Regular`, `NotoSansSymbols2` (or `NotoSansSymbols`),
     `NotoEmoji-Regular`, `NotoSansMath-Regular` are embedded;
   - extracted text contains the Azerbaijani title, filter sentence, note text, symbols, star,
     sum and footer;
   - only wrong/unanswered questions are included, in order, and correct question numbers are
     absent;
   - at least one image is embedded.
4. Existing symbol/emoji fallback note test.

Logs: `rc1_verification_logs/export_tests.log` and `format_analyze_db.log`.

### Exported artifacts and visual review

Artifacts in `rc1_verification_logs/exports/`:

- `flutter_images_wrong_emoji.pdf` (1 page, 31,017 bytes) and its rendered page 1 PNG. Visual
  review confirms the Azerbaijani title, two filtered questions in order, image/formula
  placeholders ("f(x)", "photo"), answer highlighting, and the note with
  `ə ğ ı İ ö ş ü ç — ✔ ✘ ⚑ ★ 😀 ∑ √ ≤` rendered with glyphs (no boxes seen). Emoji is a
  smiling face; symbols are visible.
- `flutter_fixture_all.pdf` (4 pages, 27,151 bytes) and page PNGs; title `Exam results`,
  Producer `https://github.com/DavBfr/dart_pdf`, 2026 creation date, vector text. Page 1 shows
  the expected header/summary and questions 1-4 with notes and marking; no glyph boxes.
- `python_fixture_all.pdf` (4 pages, 513,198 bytes) generated by the unmodified Python exporter
  from the same fixture session; page PNGs generated with pypdfium2.

### Flutter vs Python comparison

The same `session_results` fixture session (14 questions, 5 correct, 9 wrong, 35.7%) was
exported by Python and Flutter:

| Attribute | Python | Flutter |
|---|---|---|
| Pages / page size | 4 A4 pages | 4 A4 pages |
| Size | 513,198 bytes | 27,151 bytes |
| Format | Raster pages (no extractable text) | Vector PDF with embedded fonts/text |
| Metadata | `/Title` = `python_fixture_all`, creation date | `/Title` = `Exam results`, Producer `dart_pdf`, creation date |
| Content verified | Header, score, counts, questions/options, notes, order | Same score/counts/order/notes; extracted markers confirm 5/14, 35.7%, Correct 5, Wrong 9, Unanswered 0, Q1..Q14, notes, footer, Page 4/4 |

Known differences are layout/page breaks and metadata, as already recorded in the M10 report:
Flutter page 1 ends after question 4 option C while Python page 1 includes option D; Flutter can
place a question header/stem at the bottom of one page with options on the next. This phase did
not change the layout or claim pixel parity. **No pixel parity is claimed.** The second
representative scenario (image fixture, wrong filter, complex notes) was tested on the Flutter
side only; no Python raster comparison was generated for it.

### Remaining requirements

- Decide whether the page-break differences are accepted or adjust the layout.
- Open exports in third-party viewers on Windows/macOS/Linux/Android/iOS and print one.
- Verify real-device save destination and share/open behavior (RB-11).
- Check additional exotic glyphs against the bundled fallback fonts; record any boxes.
- Test exports from a real UNEC session and from History review on a device.

## 8. Android manual-test package (RB-04, RB-11)

Package directory: `RC1_ANDROID_QA/`.

- APK: `RC1_ANDROID_QA/exam-trainer-2.0.0-rc1-test.apk`
- SHA-256: `3be0409594658fc89a35c8440a88793ab34de5386403451fcdf4a8a3f08e0041`
- Checksum file: `RC1_ANDROID_QA/SHA256SUMS.txt`
- Size: 86,018,161 bytes
- Package ID: `com.examtrainer.examtrainer`
- Version: `versionName 2.0.0`, `versionCode 1`
- ABIs: `arm64-v8a`, `armeabi-v7a`, `x86_64`; `minSdkVersion 24`, `targetSdkVersion 36`
- Signer: `CN=Exam Trainer RC1 Test Key, O=Exam Trainer`, certificate SHA-256
  `327507781217d7b6ee557ab9b62a083621ea502170887a480dff838e50d5182b`
- Build command: `flutter build apk --release` with `REQUIRE_RELEASE_SIGNING=1` and the
  throwaway `/tmp/rc1-signing/test-release.jks` (outside the repository). Log:
  `rc1_verification_logs/android_build.log`; signing/badging logs:
  `rc1_verification_logs/android_apk_signing.txt`, `android_apk_badging.txt`.
- Artifact verification: PASS for libraries and 22 notices; see
  `rc1_verification_logs/artifact_verification.txt`.

Installation instructions are in `ANDROID_MANUAL_QA.md`. The APK is **internal QA only**:
it is not signed with a production key and cannot be published or used as a store upgrade from
a future production build. No device was available, and nothing was installed or modified on any
physical device by this phase.

## 9. Signing and release metadata (RB-08, RB-10)

- No signing key, keystore, password or certificate password is tracked in the repository.
  `git ls-files` shows no `.jks`, `.keystore`, `.p12`, `.pem` or `key.properties`.
  `flutter/android/.gitignore` excludes `key.properties`, `*.jks` and `*.keystore`.
  `flutter/android/key.properties` does not exist in the worktree.
- The QA APK is signed with a throwaway key kept in `/tmp` only. It is **not** the Android Debug
  certificate and is **not** a production-signed artifact. No production-signed artifact was
  generated.
- Current local signing path: `ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`,
  `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`, optionally
  `REQUIRE_RELEASE_SIGNING=1`; local alternative is the gitignored
  `flutter/android/key.properties`.
- CI signing step accepts optional GitHub repository secrets: `ANDROID_KEYSTORE_BASE64`
  (base64 of the keystore file), `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
  `ANDROID_KEY_PASSWORD`. When present, CI decodes the keystore to a temporary runner path, sets
  `REQUIRE_RELEASE_SIGNING=1` and fails if `apksigner` reports `CN=Android Debug`. Without them,
  the CI APK is test-only.
- **Secrets needed from the project owner for production Android:** `ANDROID_KEYSTORE_BASE64`,
  `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`; then build
  `flutter build appbundle --release` for store upload and test install/upgrade from a
  production-key build. Keep the keystore offline with a secure backup.
- **Apple (macOS/iOS):** an Apple Developer team ID, Developer ID Application / Apple
  Distribution certificate and private key, provisioning profiles, App Store Connect API key or
  Apple ID/app-specific password for notarization, plus a signing/notarization CI job. None of
  these are configured in the workflow today. Documented in `flutter/README.md`.
- **Windows:** an Authenticode code-signing certificate (`.pfx`/`.p12` or hardware token), its
  password and timestamp server; Windows installer packaging (for example MSI/EXE); SmartScreen
  verification.
- **Store/release metadata:** Play Store and App Store listings, screenshots, privacy policy,
  data-safety/privacy declarations (including Apple privacy manifest if required), macOS DMG,
  Windows installer, release notes; Linux packaging decision (see RB-13).

## 10. Linux GUI, desktop integration and portability (RB-06, RB-12, RB-13)

### Verified in the real window (Linux release bundle)

Screenshots (`rc1_verification_logs/screenshots/`, 1400x1050 root captures):

- `linux_first_run_help.png`: first-run "How to use Exam Trainer" dialog rendered.
- `linux_home_after_help.png`, `linux_openbox_help.png`: empty Home after closing Help; Help
  under Openbox.
- `linux_populated_home.png`: populated Home with exam summary (50.0%, 2m 00s, mistake count,
  recent PDF "Sample 40").
- `linux_history.png`: History table (Sample 40, Standard, 2 questions, 1 correct, 1 wrong).
- `linux_history_review.png`: Results review from History with question/options, real PDF
  content and `✔ ✘ ⚑ ★` / note glyphs rendered.
- `linux_fullscreen_f11.png` and `linux_after_escape.png`: F11 under Openbox changed the window
  to 1400x1050 with `_NET_WM_STATE_FULLSCREEN`; Escape restored 1180x800.
- Real X clipboard: clicking **Copy numbers** returned `1,2`; **Copy summary** returned the full
  summary text, read with `xclip`.
- First-run Help rendered; after **Got it**, empty Home rendered. The populated Home rendered
  with the seeded Python data. Window default 1180x800 centered under Openbox.

### Limitations and remaining items

- Native GTK file picker crashes in this stripped sysroot: gdk-pixbuf fails to load
  `image-missing.svg`/PNG with "Unrecognized image file format" while the app itself renders.
  This is an environment limitation of the test sysroot; the picker still needs a real desktop
  test. See `linux_file_picker.png` (blank/aborted capture; do not treat as a pass).
- No normal desktop GPU, Wayland, or clean-distro session was tested. The GUI pass used dummy
  Xorg + swrast + Openbox.
- Windows and macOS desktop integration (native dialogs, `xdg-open` equivalents, F11/Escape,
  clipboard, Windows Swift channel equivalents) is unverified.
- Linux portability: bundled launcher and `libsqlite3.so` require **GLIBC 2.34**;
  `libpdfium.so` requires GLIBC 2.16 and `libflutter_linux_gtk.so` requires GLIBC 2.18. The
  bundle needs a normal GTK 3 desktop runtime (GTK/Pango/Cairo/GLib/X11) on the target system.
  No AppImage/.deb/Flatpak exists; clean-distro testing and packaging are still open.

## 11. Changes made in this phase

- Added `flutter/test/services/m10_report_export_test.dart` test for image questions, wrong
  filter, ordering, embedding/extraction of Azerbaijani/symbols/emoji/math notes and fallback
  fonts (test count 628 -> 629).
- Added `flutter/tool/audit_real_pdf_coverage.py`.
- Added `flutter/tool/verify_platform_artifacts.py`.
- Updated `.github/workflows/flutter.yml`: Python setup in build jobs, per-platform artifact and
  native library verification, Android certificate verification, consistent notice commands.
- Added `RC1_ANDROID_QA/` with the rebuilt test-signed APK and `SHA256SUMS.txt`.
- Added `RC1_FINAL_VERIFICATION_REPORT.md` and `ANDROID_MANUAL_QA.md`.
- Updated `RELEASE_BLOCKERS.md`, `RELEASE_QA_CHECKLIST.md`, `FLUTTER_MIGRATION_LOG.md`,
  `flutter/README.md` (stale export-font note and current verification/signing notes) and
  `README.md` (latest report link).
- No product source file was changed in this phase. No signing key or password was added to the
  repository. No commit or push was made.

## 12. Commands and logs

All commands ran from the worktree; Flutter commands ran from `flutter/` after sourcing the
local environment and, where needed, `PYTHON=/usr/bin/python3 EXAM_TRAINER_REQUIRE_PYTHON=1`.

| Check | Command | Result | Log |
|---|---|---|---|
| Linux release build | `flutter build linux --release` | exit 0 | `rc1_verification_logs/linux_build.log` |
| Android release build | `flutter build apk --release` with test signing env | exit 0 | `android_build.log` |
| Platform artifacts | `python tool/verify_platform_artifacts.py --platform linux|android --path ...` | PASS | `artifact_verification.txt` |
| PDFium notices | `python tool/verify_pdfium_notices.py --linux-bundle ...`, `--apk ...` | PASS | `artifact_verification.txt` |
| APK certificate | `apksigner verify --print-certs ...` | Test key, not Debug | `android_apk_signing.txt` |
| APK metadata | `aapt2 dump badging ...` | package 2.0.0/1, minSdk 24, target 36 | `android_apk_badging.txt` |
| Full tests | `flutter test` with Python required | 629 passed, 0 skipped | `flutter_test_full.log` |
| DB tests | `flutter test test/data/database_migration_test.dart` | 24 passed | `format_analyze_db.log` |
| Export tests | `flutter test test/services/m10_report_export_test.dart` | 4 passed | `export_tests.log` |
| Format / analyze | `dart format ... --set-exit-if-changed`; `flutter analyze` | 0 changed; no issues | `format_analyze_db.log` |
| Python suite | `/tmp/rc1venv/bin/python -m unittest discover -s tests` | 39 OK | `python_tests.log` |
| PDF corpus audit | `/tmp/rc1venv/bin/python tool/audit_real_pdf_coverage.py` | report below | `real_pdf_coverage_audit.txt` |
| Export comparison | Flutter/Python fixture exports rendered and extracted | 4 pages each; content matches; layout differs | `export_compare.txt`, `exports/` |
| Unsupported target attempts | `flutter build windows/macos/ios --release ...` on Linux host | exit 1 / 64; no artifact | `unsupported_platform_builds.log` |
| CI YAML parse | PyYAML load | valid; 5-target matrix | (command output in phase log) |

## 13. Remaining owner actions

1. **Run CI:** push this branch / trigger `.github/workflows/flutter.yml` (or run the matching
   builds on Windows/macOS/Xcode) and review Linux/Windows/macOS/iOS/Android results. Fix any
   platform path mismatch in the new artifact verifier and smoke-test each built app.
2. **Android device test:** install `RC1_ANDROID_QA/exam-trainer-2.0.0-rc1-test.apk` on a
   disposable device and run `ANDROID_MANUAL_QA.md`. Record device model, Android version, ABI
   and every Pass/Fail/Blocked result.
3. **Provide real UNEC PDFs:** at least 9 additional real files covering the sample table in
   section 4; generate Python references and add parity tests.
4. **Production signing and distribution inputs:** Android production keystore secrets and AAB;
   Apple team/certificates/profiles/notarization; Windows Authenticode certificate; installers,
   store metadata, privacy declarations and release screenshots.
5. **Desktop manual testing:** run sections A-P on real Windows, macOS and Linux desktops,
   including native file pickers, fullscreen, clipboard, data-folder open, and where relevant
   Python data folder upgrade.
6. **Decide export page-break policy** and document accepted differences; verify exports on
   device/third-party viewers.
7. **Linux packaging decision:** clean-distro test (glibc 2.34 / GTK 3 runtime) and AppImage,
   .deb or Flatpak if required for distribution.

## 14. Final statement

RC1 is ready to begin **owner-led manual testing** on Linux desktop (using the built bundle) and
Android (using the internal test-signed APK and `ANDROID_MANUAL_QA.md`). It is **not
release-ready**: the remaining blockers above need real CI/build runs, physical devices, real
UNEC corpus samples, production credentials and distribution metadata. No unverified platform
or device is claimed as verified.
