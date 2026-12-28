# ExamTrainerUNEC - Dependency and Technical Risk Report (Flutter migration)

Date: 2026-12-24
Status: planning. **No Flutter SDK, Dart SDK, Android SDK or Xcode was available in the working VM.**
Every package, version, API and licence below is a proposal to be verified when the Flutter
workspace is created. Do not treat any row as confirmed until it is pinned in `pubspec.yaml` and
built on all five target platforms.

---

## 1. Current (Python) platform dependency baseline

| Dependency | Used for | Platform notes |
|---|---|---|
| Python 3.9+ | runtime | desktop only |
| Tkinter / ttk (`clam`) | entire UI, dialogs, canvas charts | desktop only; no Android/iOS |
| Pillow (+ `PIL.ImageTk`) | image crops display, PDF report raster drawing, font loading | desktop wheels; font fallback differs per OS |
| pdfplumber (pdfminer.six) | PDF text lines and image rectangles for the parser | pure Python |
| pypdfium2 | PDF page rendering for question pictures/formulas | desktop wheels |
| sqlite3 (stdlib) | database with WAL, backup API | desktop |
| PyInstaller | standalone builds (`build.py`) | desktop |
| GitHub Actions | test + build matrix on Ubuntu/Windows/macOS | existing `.github/workflows/main.yml` |

Existing user data that must remain readable: `exam_trainer.db` (schema `user_version = 1`),
`cache/{sha}.v1.json.gz`, `backups/exam_trainer-*.db`, and legacy `~/.exam_trainer.json`.

---

## 2. Proposed Flutter/Dart dependency set

Versions are intentionally not hard-coded here; pin the exact current stable versions at kickoff and
record them in `pubspec.lock` and CI. "Confidence" is our prior only, not a verification result.

| Package / SDK | Purpose | Platforms | Licence (verify) | Confidence | Notes / verification required |
|---|---|---|---|---|---|
| Flutter 3.50.4 + Dart 3.14.4 | UI framework, language | all 5 | BSD-3 | high | Pinned in `.github/workflows/flutter.yml` and docs. Flutter 3.50 decouples Material: use `material_ui` 1.14.0 (`package:material_ui/material_ui.dart`) |
| `drift` | typed SQLite database, migrations | all 5 | MIT | high | Must use custom `MigrationStrategy` to keep `user_version`; do not let Drift own the version number blindly |
| `sqlite3` native assets (no `sqlite3_flutter_libs`) | native SQLite library | Android, iOS, Linux, Windows, macOS | MIT | high | M0 decision: `sqlite3` 3.9.4 bundles SQLite via Dart native assets; `sqlite3_flutter_libs` is end-of-life (`0.6.0+eol`) and was removed. Verify WAL behaviour and `VACUUM INTO`/backup availability on iOS/Android; SQLite version differences |
| `sqlite3` 3.9.4 (Dart FFI + native assets) | low-level SQLite access, backup/PRAGMA if Drift does not expose it | all | MIT | high | Needed for online backup or WAL fallback; check API for backup |
| `path_provider` | app support/document directories | all 5 | BSD-3 | high | Paths differ from current desktop data dir -> custom resolver must take precedence on desktop |
| `path` | path manipulation | all | BSD-3 | high | — |
| `pdfium_flutter` 0.4.4 + `pdfium_dart` 0.4.5 (+ `ffi`, `crypto`) | render pages, extract text chars/rects, page images | all 5 | BSD-3 (PDFium); verify Flutter package licences | **medium** | Direct PDFium FFI bindings (M1). `pdfrx` was tried in M0 but removed because its high-level text API does not expose per-character origin/advance detail needed for pdfplumber parity. `pdfium_dart` has a build hook that downloads prebuilt PDFium and compiles a small gate library, so a C toolchain is required at build time; `pdfium_flutter` provides the platform library loader (Apple XCFramework). M1 parity passes on synthetic fixtures; binary size and iOS linking still to check on real builds |
| `file_selector` (fallback `file_picker`) | open/save/multi-select dialogs | desktop + mobile (verify) | BSD-3 / MIT | medium | Verify Android/iOS support and MIME/extension filters; `file_picker` fallback if Android support is weak |
| `window_manager` | desktop initial/min size, fullscreen, title | Win, macOS, Linux | MIT | medium | Fullscreen on macOS/Linux must be tested; mobile not used (`kIsWeb` false, platform check) |
| `url_launcher` | open data folder; maybe links | desktop + mobile | BSD-3 | high | Opening a *directory* works on Windows/macOS; `xdg-open` on Linux via URL/file scheme — verify; keep a fallback dialog with the path (same as current error box) |
| `pdf` (dart_pdf) | generate results PDF (vector, embedded font) | all | Apache-2.0 (verify) | medium | Layout parity with current Pillow report; page count, wrapping and image embedding; background isolate usage |
| `crypto` | SHA-256/SHA-1 fingerprints | all | BSD-3 | high | Must match Python digest values exactly (hex, first 16 chars for fingerprint) |
| `archive` | gzip cache (or `dart:io` GZipCodec) | all (dart:io not web) | MIT | high | Use `dart:io` GZipCodec if sufficient; cache file format must match Python (`mtime` header is irrelevant for decompression) |
| `image` | optional: crop/resize/enhance if `dart:ui` insufficient | all | MIT/Apache? verify | medium | Prefer `dart:ui` for on-screen; `image` only if PDFium crop needs pixel work in an isolate |
| `share_plus` (optional) | share exported file on mobile | Android, iOS | BSD-3 | medium | Only if save-dialog on mobile is awkward; adds dependency — decide at M7/M10 |
| `flutter_localizations` / `intl` | not required | — | BSD-3 | n/a | UI English only; date/number formatting must match Python strings -> custom formatters; skip to reduce risk |
| State management | none (built-in `ChangeNotifier`) | — | — | high | Avoids an extra dependency; revisit only if complexity demands it |
| Bundled font: Noto Sans Regular/Bold (or DejaVu Sans) | UI + PDF export, Azerbaijani glyphs `ə ğ ı ö ş ü ç Ə İ` | all | OFL-1.1 / Bitstream Vera licence (verify redistribution terms) | high | Glyph coverage test is mandatory; include licence file in app |
| Material Symbols/Icons | replace emoji icons (audit U-1) | all | Apache-2.0 (verify font licence) | high | No emoji-only controls; icon labels + semantics |
| Dev/test: `flutter_test`, `integration_test`, `drift_dev`, `build_runner`, `flutter_lints`, `mocktail` (optional) | tests, codegen, lints | dev | BSD/MIT | high | Drift codegen pinned with Drift major version |

Explicitly **not** planned: Firebase, analytics, crash reporting, remote services, authentication,
web target. The app is fully local and offline.

---

## 3. Platform build dependencies (to verify at M0/M10)

| Target | Toolchain | Notes |
|---|---|---|
| Windows | Flutter Windows desktop (Visual Studio C++ workload), MSIX or Inno Setup/MSI for installer | PDFium DLL bundling; code signing certificate missing today (audit PC-2) |
| macOS | Xcode, CocoaPods; notarization + hardened runtime | PDFium dylib/framework packaging and signing inside `.app`; Gatekeeper |
| Linux | clang/cmake/ninja/GTK 3; AppImage or tar with glibc baseline (audit PC-3) | PDFium `.so` bundling; test on older distro/container |
| Android | Android Studio/SDK, Gradle; `minSdk` chosen for PDFium/drift; release keystore | PDFium AAR/so per ABI (arm64, armeabi-v7a, x86_64); app size increase; SAF file access; back gesture handling |
| iOS | Xcode on macOS runner, CocoaPods, signing/profile; App Store review | PDFium static framework; file access via document picker (no broad file system); background/suspend timer rules |

CI additions: `flutter analyze`, `dart test` (pure Dart parser/engine), `flutter test` (widget),
integration tests on emulators where feasible, and builds per target. Linux CI can run all
non-Apple tests; macOS runner needed for iOS/macOS builds. Existing Python CI stays until cutover.

---

## 4. PDFium compatibility verification plan (gate before UI work)

**Open questions to answer with a probe app (time-boxed, e.g. 3–5 working days):**

1. Does the candidate PDFium binding run on all 5 targets and expose text-page APIs
   (`FPDFText_LoadPage`, `FPDFText_CountChars`, `FPDFText_GetUnicode`, `FPDFText_GetCharBox`,
   `FPDFText_GetRect`, `FPDFText_GetCharIndexAtPos`, or equivalent)? If the package only renders,
   can we call the C API directly via FFI on the bundled library?
2. Can we reproduce `collect_items` items: per-line text with `x0, x1, top, bottom` and page-level
   `maxx`? `pdfplumber.extract_text_lines` groups characters into lines using its own tolerances
   (y overlap / tolerance, x-gap tolerance). PDFium rectangles (`FPDFText_GetRect`) give generated
   line rectangles; we need to confirm that grouping and reading order match or can be reproduced
   with the same output for the corpus. If not, a controlled line-grouping layer must be written
   and proven against Python output.
3. Can we enumerate page images with bounding boxes (position, size), skipping <3 pt items, in
   the same coordinate system/origin as text (pdfplumber uses top-left origin; PDFium's
   `FS_RECTF` is bottom-left -> convert consistently with page height)?
4. Rendering: DPI/scale control (2x = `SCALE 2.0`), RGB output, page rotation handling, password/
   damaged PDF error mapping to friendly messages; performance on 1500-question banks.
5. Image crop: exact pixel box from PDF points × 2.0 with the current rounding/clamping.
6. Licence notices (BSD-3-Clause PDFium) included in app and installer.

**Fallback if parity fails:** evaluate an alternative Dart PDF text extraction package (or a
small native helper compiled for each platform) with the same interface, or defer mobile PDF
parsing and keep desktop-only parsing temporarily only with an explicit decision — not silently.
The parser functions stay unchanged in any case.

---

## 5. Technical risk register

Likelihood/impact: H/M/L. "Phase" is the point where the risk must be closed or accepted.

| ID | Risk | Likelihood | Impact | Phase | Mitigation / verification |
|---|---|---|---|---|---|
| R-01 | PDFium text extraction cannot reproduce pdfplumber line grouping, coordinates or ordering; parser output differs | H | Critical | M2 gate | Time-boxed probe; differential tests on repo sample + ≥10 real UNEC PDFs; add a thin line-reconstruction layer reproducing pdfplumber tolerances; compare JSON equality before any UI work |
| R-02 | Page image enumeration/cropping differs (coordinate system, rotation, inline XObjects, formulas) | M | High | M2 | Fixture PDFs with pictures and inline formulas; compare crops pixel-wise and bounding boxes; placeholder behaviour tests |
| R-03 | Drift modifies `user_version`/schema or DDL differs (COLLATE NOCASE, CHECK, FK, indexes), corrupting or rejecting existing DB | M | Critical | M1 | Custom MigrationStrategy tests against Python-created fixture DB; schema dump comparison (`sqlite_master`); bidirectional read/write; reject newer version test |
| R-04 | Desktop data directory resolution diverges from `config.data_dir` | M | High | M1 | Unit tests for all branches (env, portable flag, APPDATA, macOS legacy fallback, XDG); integration test with real folders; keep portable.flag semantics on desktop |
| R-05 | v1 legacy settings (`~/.exam_trainer.json`) import or last-file auto-import is lost | L | Medium | M1/M9 | Port `_import_legacy_settings` with tests; desktop only flag |
| R-06 | PDF report layout/fonts differ; Azerbaijani glyphs missing or broken; page count changes | M | High | M7 | Bundle Noto Sans; glyph tests; content extraction tests (parse generated PDF text); long-word wrapping and page break unit tests; visual golden review; document vector vs raster change |
| R-07 | Performance/memory problems on large banks (1500 questions, many images) | H | High | M2/M6/M7 | Bounded page + crop LRU caches; lazy results list; isolates for parse/hash/export; explicit performance test with thresholds and memory check; no full-bank render in results |
| R-08 | PDFium binary size and app store policies (iOS static linking, Android ABI size) | M | Medium | M0/M10 | Measure APK/IPA size; strip unused ABIs; confirm licence notices; store review checklist |
| R-09 | Desktop packaging/signing (Windows SmartScreen, macOS Gatekeeper/notarization, Linux glibc) | H | Medium | M10 | Plan certificates/notarization early; document unsigned dev builds; build Linux on old baseline/container; test on clean machines |
| R-10 | Keyboard shortcut differences on macOS (Ctrl vs Cmd) and F-keys captured by OS | M | Medium | M6/M10 | Accept both Ctrl and Cmd; handle F-keys plus visible on-screen buttons; test on real Mac; disable answer shortcuts while typing in fields |
| R-11 | Snapshot guard/discard logic or exam state JSON diverges; data loss | L | Critical | M1/M5/M6 | Port `to_state/from_state` and exact JSON keys; compatibility test with Python snapshot; integration tests for Resume/Discard/Cancel with autosave on and off; corrupt snapshot handling |
| R-12 | Accessibility regressions (focus ring, keyboard access to mode cards, contrast, semantics) | M | Medium | M4/M5 | Glow focus theme token; focusable mode cards; contrast unit tests; semantics tests; manual screen reader pass |
| R-13 | Emoji/icon replacement changes appearance or drops affordances | L | Low-Medium | M4 | Material icons + text labels; keep same meanings; no emoji-only content; golden review |
| R-14 | Proposed packages are abandoned/broken or incompatible with the pinned Flutter version | M | Medium | M0/M2 | Pin versions; check maintenance activity; keep `file_selector`/`file_picker`, `pdfrx`/direct-FFI alternatives; record decision log |
| R-15 | File picker differences on Android/iOS (SAF, document provider, multiple selection, MIME filters) | M | Medium | M8/M10 | Test on real devices; fallback filters by extension; handle missing persistable URI permissions by copying/saving through app flow as today (library references original path — on Android this must be redesigned carefully: SAF URIs are not stable file paths) |
| R-16 | Android/iOS cannot keep a stable path to the picked PDF; library "path" semantics break | **H** | High | M8 | **Design needed before M8**: on mobile, import copies the PDF into app storage (with content hash) or stores a persisted SAF URI; decide and document in migration log; keeps duplicate/relink behaviour coherent. Not yet specified — flagged as open design item |
| R-17 | SQLite WAL/backup differences on mobile or shared drives; backup pruning/permissions | M | Medium | M1/M10 | WAL fallback to DELETE (audit PC-8); backup via SQLite API; test on FAT32/exFAT and mobile app dirs; prune errors ignored |
| R-18 | Timer/elapsed time wrong after app backgrounding/suspension (Android/iOS) | M | Medium | M6 | Store elapsed base; on resume recompute from monotonic clock; test lifecycle pause/resume; autosave on pause |
| R-19 | PDFs from real users differ from the synthetic sample (scanned, encrypted, rotated, multi-column, odd fonts) | H | High | M2 | Corpus from owner's real UNEC PDFs; graceful `PDFLoadError` messages; regression fixtures |
| R-20 | Test gaps repeated in Flutter (no real-device tests, no visual regression) | M | Medium | all | CI widget tests with overflow detection, golden baselines, integration tests per target, manual matrix in RESPONSIVE_UI_SPEC.md |
| R-21 | Time-zone/date handling diverges (`finished_at` local ISO, daily grouping, DST) | L | Low | M1/M9 | Port formatting and date logic exactly; tests with fixed clock; same assumptions documented |
| R-22 | Legacy Python app writes DB while Flutter beta runs (two instances) | L | Medium | M10 | Document one-app-at-a-time rule; SQLite locking/WAL handles concurrent access; take `before-flutter` backup on first launch |
| R-23 | Data loss from accidental downgrade or corrupted DB | L | Critical | M1 | Auto-backup before migration and first Flutter run; keep 15 backups; clear error for newer `user_version`; never auto-delete |
| R-24 | iOS restrictions (no arbitrary file system browsing, export/share flows) require different PDF import UX | H | Medium | M8/M10 | Use document picker, import-copy model (see R-16); document in responsive/spec notes; preserve same feature set |

---

## 6. Open design items to close in the listed phase (no approval waits needed)

1. **Mobile PDF storage model (R-16, M8):** recommendation — on Android/iOS, "Add PDF" copies the
   chosen file into the app support folder (`pdfs/<sha256>.pdf`) and stores that absolute path in
   `pdfs.path`; the original user file is untouched. Duplicate detection by SHA still works;
   "Locate file" is hidden on mobile because the library owns its copy; "Remove" from library keeps
   the file in app storage until a future cleanup feature (not in scope). Desktop keeps today's
   external-path behaviour. This must be written up before Library/Setup import is built.
2. **Flutter project location (M0):** recommendation — a new `flutter/` folder in the same
   repository; Python code stays in place until cutover. CI builds both.
3. **Font choice (M0):** Noto Sans Regular/Bold bundled for export and UI fallback; verify `ə`
   (U+0259), `Ə` (U+018F) and other Azerbaijani glyphs.
4. **PDF report format (M7):** vector PDF via `pdf` package, same sections/colours/text; accepted
   format change because content and user-visible behaviour stay the same.
5. **State management (M0):** built-in ChangeNotifier; no extra package.
6. **Mobile navigation (M4):** bottom bar (5 items incl. More) on phones, rail on tablets, sidebar
   on desktop, all 8 destinations always labelled (see `RESPONSIVE_UI_SPEC.md`).

---

## 7. Verification checklist before the first Flutter release

- [ ] Pinned Flutter/Dart and package versions build on Windows, macOS, Linux, Android, iOS.
- [ ] Parser differential suite passes on the repo sample and all real UNEC PDFs (text and pictures).
- [ ] Existing `exam_trainer.db` opens, reads and writes keep Python compatibility (round trip).
- [ ] Backups, migrations, `user_version` guard, WAL fallback tested.
- [ ] All 39 Python tests have Dart/Flutter equivalents passing, plus new responsive/visual tests.
- [ ] Snapshot guard, pause/resume/discard, timer lifecycle tested on device/emulator.
- [ ] PDF export contains all sections and correct Azerbaijani glyphs; CSV/JSON formats identical.
- [ ] Contrast tests pass (WCAG AA) for both themes; focus ring and keyboard-only pass complete.
- [ ] Overflow-free widget tests at all breakpoints/text scales in `RESPONSIVE_UI_SPEC.md`.
- [ ] Performance thresholds met for 1500-question bank and image-heavy PDFs.
- [ ] Signing/notarization/store metadata, licence notices (PDFium, fonts, packages), clean-machine
      installation and upgrade tests done.
- [ ] Manual device matrix signed; rollback instructions verified.
