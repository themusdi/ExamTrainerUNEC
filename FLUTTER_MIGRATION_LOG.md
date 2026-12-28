# Flutter Migration Log

Decisions, implementation notes and verification status per milestone. The Python application
remains the reference implementation.

## M0 - Flutter Foundation

### Environment

- Flutter 3.50.4 (stable), Dart 3.14.4, pinned in `.github/workflows/flutter.yml`.
- Flutter project at `flutter/` (package name `exam_trainer`, org `com.examtrainer`,
  version `2.0.0+1`), platforms: android, ios, linux, macos, windows.
- Platform display name set to "Exam Trainer" on all five targets. Linux and Windows default window
  size 1180x800. macOS has the user-selected files entitlement for later file dialogs.

### Decisions

- Flutter 3.50 separates Material into `material_ui`; the app imports
  `package:material_ui/material_ui.dart` (`material_ui` 1.14.0). Flutter lints that still refer to
  `flutter/material.dart` are intentionally not used.
- State management uses built-in `ChangeNotifier`/`InheritedNotifier` (`AppState`, `AppScope`);
  no third-party state package is added.
- `sqlite3` 3.9.4 supplies native SQLite through Dart native assets, so the end-of-life
  `sqlite3_flutter_libs` package is not used. Drift 2.36.0 is pinned for M1.
- PDFium access uses `pdfium_flutter` 0.4.4 and `pdfium_dart` 0.4.5 directly (FFI bindings plus
  platform library loader). `pdfrx` was tried first but removed during M1 because its high-level
  text API hides per-character origin/advance detail needed for pdfplumber parity. The
  `pdfium_dart` build hook compiles a small gate library with the platform C toolchain and
  downloads prebuilt PDFium from `bblanchon/pdfium-binaries` at build time. `ffi` and `crypto`
  are direct dependencies (FFI calls, SHA-1 question fingerprints).
- Noto Sans Regular/Bold TTFs are bundled (SIL OFL) for the Azerbaijani glyphs; all Azerbaijani
  letters are present. Symbols `√` and `⏳` are not in the font: the UI uses Material icons for
  those; the PDF report export needs a symbol-capable fallback font at M7.
- The palette in `AppColors` keeps the Python identity but corrects the audit A-3 contrast
  failures. Fill colours for buttons/badges are separate tokens from text colours. WCAG AA contrast
  is verified by Dart tests.
- Routing uses `Navigator` 1.0 with named routes (`AppRouter`) for the M0 shell; this keeps the
  simple Python-style navigation model. Shell navigation is adaptive: bottom bar with a More sheet
  on phones, rail on tablets, header plus sidebar on desktop.
- Screens other than Settings are route stubs that show a `MilestoneNotice` (explicit, not a fake
  feature). Settings Appearance is live: light/dark theme and base font size 9-20.
- Help dialog uses the Python help text (Step 1 mentions Browse...) and allows one visible instance.
  On phones it is full-screen; on desktop it is a clamped dialog.
- Global keys: F1 help, F2 theme toggle, Ctrl/Cmd + and - for font size (Ctrl/Cmd + 0 not in the
  Python app). Fullscreen (F11) is deferred to M10 with `window_manager`.

### Implemented

- `lib/main.dart`, `lib/app/` (app, state, scope, routes, router).
- `lib/core/` (config, formatters).
- `lib/ui/theme/` (`AppColors`, `AppTypography`, `AppTheme`).
- `lib/ui/widgets/` (card, badge, chip, section heading, stat card, flow grid, empty state, page body).
- `lib/ui/shell/` (navigation destinations, adaptive shell).
- `lib/ui/dialogs/` (help content, help dialog).
- `lib/ui/screens/` (home, setup, revision, library, bookmarks, history, stats, settings stubs/live).
- Tests: `test/core/`, `test/ui/`, `test/widget_test.dart`, `integration_test/app_test.dart`.
- CI: `.github/workflows/flutter.yml` (format, analyze, test; build matrix for all five targets).
- Docs: root `README.md` Flutter section, `flutter/README.md`, this log, root `.gitignore`.

### Verification

- `flutter analyze`: clean.
- `flutter test`: all tests pass (83 tests total after M1 tests were added).
- `dart format`: clean.
- Not verified on this Linux VM: `flutter build linux/windows/macos/ios/android` (no clang/cmake/
  ninja/Java/Android SDK/Xcode here), integration tests on a device, real-window UI inspection.
  The CI workflow runs the five builds on hosted runners.

### Unresolved / deferred

- PDF report export still needs a fallback font for symbols missing from Noto Sans (`√`, `⏳`).
- Fullscreen window support (F11) is deferred to M10.
- Legacy settings import, persistence of theme/font size: M1/M9.

## M1 - PDFium verification

### Decisions

- Extraction is implemented directly on the PDFium C API (`lib/pdf/pdfium_engine.dart`):
  - Per-character origin from `FPDFText_GetCharOrigin`; linear text matrix from
    `FPDFText_GetMatrix` (matrix `e/f` is the text-object start, not the character position).
  - Character box height from font ascent/descent (`FPDFFont_GetAscent/GetDescent`) and font size;
    advance from `FPDFFont_GetGlyphWidth`. The loose glyph box is only a fallback because italic
    glyphs overhang their advance box.
  - Page `/Rotate` is applied to the unrotated page box. `FPDFPage_GetCropBox` returns rotated
    dimensions for 90/270 degree pages, so width/height are swapped there. The rotation formulas
    reproduce pdfminer's rotated character matrices (`(x, y) -> (H - y, x)` for 90 degrees,
    `(x, y) -> (W - x, H - y)` for 180, `(x, y) -> (y, W - x)` for 270 in PDF coordinates).
  - Images: walk page objects, recurse into form XObjects (depth limit 32), use
    `FPDFPageObj_GetRotatedBounds`, subtract the crop-box origin and apply the page rotation.
- `lib/pdf/pdf_text_layout.dart` ports pdfplumber's `extract_text_lines` pipeline: word splitting
  with 3 pt gap and baseline tolerance, line clustering by `top` with chained 3 pt tolerance,
  `presorted=True` word order, and non-upright (rotated) grouping by `x0` in top-to-bottom order.
- `lib/pdf/pdf_parser.dart` is a line-by-line port of `pdf_parser.py` (item collection with bullet
  glue, `group_questions`, `join_lines`, `parse_ranges`, `fingerprint`), including Python
  `round()` half-to-even, `strip()` whitespace semantics, Unicode decimal digit parsing and
  `str.lower()` special cases (U+0130 -> `i` + U+0307, Greek final sigma).
- PDFium-specific adjustments needed to match pdfplumber:
  - PDFium inserts synthetic U+0020 characters for gaps between text runs. They have a zero-size
    box; they are dropped because pdfplumber's `page.chars` has only real glyphs and splits words
    by geometry.
  - Ligatures can arrive as a single U+FB01..U+FB06 code point (advance computed as the sum of the
    component letter advances) or as separate letters sharing one glyph box and origin (merged
    back into one character with the combined advance).
- Parity workflow (Python reference and Dart output) lives in `flutter/tool/pdf_parity/`:
  `make_fixtures.py`, `dump_reference.py`, `dump_dart.dart`, `compare.py`. The recorded reference
  JSON and the PDF fixtures are in `flutter/test/fixtures/`, so CI runs the differential test
  without Python.
- Real-world validation: the supplied UNEC PDF (`example/UNEC__1766473181.pdf`, 166 pages,
  700 questions, Type0 Identity-H + Type1 fonts, 1,081 images) was compared against the
  unmodified Python parser. Full results are in `REAL_PDF_PARITY_REPORT.md`.
  - PDFium reports a line-end hyphen as U+0002 (soft-hyphen marker) in `FPDFText_GetUnicode`.
    The engine now restores U+002D when `FPDFText_IsHyphen` is true, which fixes text, advance
    width, `maxx` and fingerprints for 2 lines / 2 questions.
  - Layout coordinates now follow pdfminer's CTM and pdfplumber's MediaBox adjustment using the
    MediaBox (CropBox is only a fallback). This fixes non-zero CropBox/MediaBox origins,
    rotated pages and image boxes; 8 new offset-box fixtures were added to the parity corpus.

### Implemented

- `lib/pdf/pdf_models.dart`, `lib/pdf/pdf_text_layout.dart`, `lib/pdf/pdfium_engine.dart`,
  `lib/pdf/pdf_parser.dart`.
- Fixtures: `sample_40` (40 questions, 6 pages, images), `azerbaijani`, `mixed_fonts`,
  `two_columns`, `rotated` (page `/Rotate`), `unusual_numbering`, `images_formulas`,
  `layout_quirks`, `spacing_kerning` (TJ kerning, Tc/Tw spacing, ligatures, mixed bold runs),
  `form_xobject` (text and image inside a form XObject), `rotations` (0/90/180/270 degrees with
  text and image), `rotated_text` (90 degree rotated text inside an upright page).
- Tests: `test/pdf/pdf_parity_test.dart` (all fixtures against reference JSON: exact line text,
  items, questions, fingerprints; coordinates within 1.0 pt), `test/pdf/pdf_parser_test.dart`,
  `test/pdf/pdf_text_layout_test.dart`.

### Verification

- Differential parity (`compare.py`) for all 12 fixtures: **OK**. Line text, item stream, question
  structure and fingerprints are identical. Max coordinate difference per fixture is 0.003 to
  0.540 pt. The 0.540 pt value is a vertical shift of base-14 Times/Courier text in
  `mixed_fonts` caused by different font metric tables.
- Real UNEC PDF (`example/UNEC__1766473181.pdf`): **OK**. 166 pages, 4,487 lines, 1,081
  images, 5,555 items, 700 questions; identical text, order, options, image association,
  boundaries and fingerprints. Max coordinate difference 0.320 pt. PDFium rendering produced
  ink on all 166 pages (Linux x64); see `REAL_PDF_PARITY_REPORT.md`.
- 1500-question stress file (`make_fixtures.py --large`, 215 pages, 7500 lines, 214 images):
  **OK**, identical text/questions/fingerprints, max coordinate difference 0.319 pt. Timings on
  this VM: Python reference 7.4 s, Dart tool run 3.9 s (includes JIT startup).
- `flutter analyze`: clean. `dart format --set-exit-if-changed lib test tool`: clean.
  `flutter test`: 91 tests pass (the 83 M0/M1 tests plus 8 new offset-box/rotation parity
  fixtures, including native PDFium loading in the test process).
- Platform builds and real-device integration tests are still unverified on this VM (no clang in
  PATH by default, no cmake/ninja/Java/Android SDK/Xcode). The `pdfium_dart` build hook needs a C
  compiler; CI installs clang/cmake/ninja. On this VM a `clang` wrapper around gcc was used
  locally for tests.
- Verified on the supplied real PDF: CID/Type0 Identity-H embedded font with ToUnicode, Type1
  font, formulas, images and line-end hyphens. Verified with synthetic fixtures: non-zero
  CropBox and MediaBox origins, all four `/Rotate` values, form XObjects and rotated text.
- Still unverified: other real UNEC PDFs (other producers, fonts, layouts, encrypted/scanned
  files), PDF rendering on Windows/macOS/Android/iOS, and non-Latin ligatures/combining marks.
  The PDFium U+0002 hyphen path is covered by the real PDF, not by a small synthetic fixture.

## M2 - PDF loading, cache and question bank

M2 adds the load/cache layer and the `QuestionBank` rendering layer on top of the M1 extraction and
verbatim parser. The Python application and `pdf_parser.py` were not changed.

### Implemented

- `lib/core/result.dart`: `PdfLoadError` and `CancelledError` exception types.
- `lib/pdf/pdf_loader.dart`:
  - streaming `fileSha256` (1 MiB chunks, Python progress semantics);
  - gzip parse cache at `<cacheDir>/<sha>.v<PARSER_VERSION>.json.gz` with the same JSON structure
    and key order as Python (`num`, `stem`, `opts`; item keys `k,p,top,bot,x0,x1,text,maxx` and
    optional `opt`); atomic temp-file + rename write, corrupt/invalid cache fallback, write errors
    ignored;
  - `loadQuestions(path, sha, cacheDir, progress:, useCache:)` with cache-before-file-read semantics,
    per-page progress, `CancelledError` propagation, and friendly errors. Missing file, non-PDF and
    no-question messages match the Python text; damaged/encrypted PDFs use the existing PDFium
    friendly messages (password-protected PDFs get the specific message instead of Python's
    exception class name).
- `lib/pdf/pdfium_source.dart`: `PdfiumRenderSession` (PDFium in-memory document, white fill,
  `scale=2.0`, `ceil(pageSize * scale)` like pypdfium2, BGRx -> RGBA) and `PdfBitmap` cropping.
- `lib/pdf/question_bank.dart`: `QuestionBank` port of `question_bank.py`:
  - first question wins for duplicate numbers, sorted `numbers`, lazy fingerprints and first-wins
    `numForFp`;
  - `preview` (Python whitespace collapse, 110 code-point limit with `...`/ellipsis, picture-only
    placeholder), `plain` (wrapped text, option text/correct/has_image, stem image count);
  - `load` with text/image/formula blocks, inline formula overlap `> 0.5 * lineHeight`, option left
    edge 44 pt, junk placeholder filtering only when a picture is present, crop formula
    `max(0,int(x0*2)), max(0,int(top*2)), min(width,int(x1*2)+1), min(height,int(bot*2)+1)`,
    missing image placeholder `[picture not available]`;
  - bounded caches: rendered pages LRU max 4, loaded question blocks LRU max 150 (audit PF-1).
    `close()` releases the PDF handle, rendered pages and block caches; text preview/plain/fp stay
    usable and later `load` calls re-open the PDF or fall back to placeholders.
- `lib/pdf/pdfium_engine.dart`: `extractFile`/`extractBytes` accept an optional `onPage(done,total)`
  callback (used for loader progress/cancellation); `openErrorMessage` is shared with the renderer.
- Permanent real-PDF baseline: `test/real_pdf/UNEC__1766473181.reference.json.gz` (gzip of the full
  Python reference dump for `example/UNEC__1766473181.pdf`: 166 pages, 4,487 lines, 1,081 images,
  5,555 items, 700 questions and 700 fingerprints). `test/pdf/real_pdf_baseline_test.dart` enforces
  the PDF SHA-256 and compares full extraction/items/questions within 1.0 pt and all fingerprints
  exactly.
- Python bank/image crop reference: `tool/pdf_parity/dump_bank_reference.py` and
  `tool/pdf_parity/compare_bank.dart`, with recorded data in `test/fixtures/bank_reference/`
  (13 raw RGB crops across `sample_40`, `images_formulas` and `rotations`, plus preview/plain/
  fingerprint data). `test/pdf/question_bank_test.dart` compares every block and every pixel without
  Python at test time.
- Added synthetic fixture `no_questions.pdf` (with reference and Dart JSON) for the no-question
  loader error; the original 20 fixtures are unchanged. Added a Python-generated gzip cache fixture
  (`test/fixtures/cache/<sample_40 sha>.v1.json.gz`) used by the cache compatibility test.
- Synthetic unit coverage for crop clamping/out-of-page placeholders, inline overlap threshold,
  option left edge, junk filtering, duplicate numbers/content, LRU bounds and close/reopen behavior.
- `test/pdf/large_bank_performance_test.dart`: 1500-question generated PDF (`test/pdf_large/`,
  gitignored) must parse/open within 60 s; it is skipped by CI when the generated file is absent.

### Verification

- `flutter analyze`: clean. `dart format --output=none --set-exit-if-changed lib test tool`: clean.
- `flutter test` with the generated 1500-question fixture present: **122 tests pass** = 91 existing
  tests + 1 new `no_questions` parity fixture + 30 new M2 tests. Without the gitignored large PDF,
  the large-bank test is skipped (121 pass, 1 skip). The existing 20 fixtures and their
  reference/Dart JSON are unchanged and still pass.
- Cache interop verified in both directions on Linux x64:
  - Dart reads the Python-generated gzip cache and reproduces 40 questions and reference
    fingerprints;
  - the unmodified Python loader reads a Dart-written gzip cache (`sample_40`) and produces the same
    40 questions and fingerprints as its reference.
- Image crop comparison against the unmodified Python `question_bank.Bank` (pypdfium2 5.16.0,
  scale 2.0): all 13 crops (including `images_formulas`, option pictures, inline formulas and a
  rotated page) have identical dimensions and **0 differing pixels** (`maxChannelDiff=0`).
- Real-PDF permanent baseline test: **pass** (166 pages, 4,487 lines, 1,081 images, 5,555 items,
  700 questions, 700 identical fingerprints).
- 1500-question test: **pass** on this VM (60 s parse budget; Dart test case completed in about 2 s
  including process startup). CI without the generated file reports it as skipped.
- `tool/pdf_parity/compare_bank.dart`: `failures=0 images=13 maxChannelDiff=0 maxDiffPixels=0`.

### Remaining limitations and unverified areas

- Platform builds and real-device rendering on Windows, macOS, Android and iOS remain unverified on
  this VM (only Linux x64 native PDFium tests were run). PDFium build differences on other platforms
  could affect pixel output; the crop test is an exact regression baseline on this platform.
- Only one real UNEC PDF is available; other producers/fonts/scanned/encrypted PDFs are covered only
  by the synthetic fixtures (including `no_questions.pdf` and the existing crop/MediaBox/rotation
  cases).
- The real-PDF baseline test requires `example/UNEC__1766473181.pdf`. It is present in this
  workspace and on `main`; a checkout without that file will fail the baseline test.
- Damaged/encrypted PDF error text intentionally uses the PDFium-specific friendly messages rather
  than Python's pdfplumber/pdfminer exception class names; the missing-file, non-PDF and
  no-question messages are exact.
- The bounded block cache (150 questions, LRU) and cache clearing on `close()` are the planned
  PF-1 improvement over Python's cache that was only cleared on close when > 150 entries. Output
  for open banks is unchanged; after `close()` an image question must be re-rendered from the PDF
  or becomes the placeholder if the file is gone (text helpers always stay usable).
- The 1500-question PDF is generated on demand and gitignored, so CI reports that one performance
  test as skipped unless the fixture is generated first.

### Next milestone

M3 - Services: database schema/migrations and drift DAO, `Library` (prepare/register/reopen,
dedupe, bank LRU), `Session`/`ExamConfig`, revision pools, export/report formatting, and settings
services, ported from the Python modules with service-level tests and migration/backup
compatibility checks. (UI wiring follows in the later UI milestone.)

## M3 - Services and database

M3 ports the Python data and service layer: SQLite schema and migrations, Drift DAOs, PDF
library, exam sessions, revision pools, statistics, exports and settings. No UI screens were
added. The Python application remained the reference and was not changed.

### Implemented

- `lib/data/database.dart` (+ generated `database.g.dart`): Drift `AppDatabase` with table
  metadata for all seven tables and the exact `SCHEMA_V1` DDL from `database.py` (column order,
  constraints, indexes, `IF NOT EXISTS`, so `sqlite_master.sql` matches Python). `schemaVersion`
  is `1` (`LATEST`); `AppDatabase.open` sets `PRAGMA foreign_keys=ON`, `busy_timeout=15000` and
  `WAL` (falling back to `DELETE` with a warning on failure), wraps open errors as
  `DatabaseError('The database file could not be opened: ...')` and maps a newer database to the
  exact Python message. The migration strategy creates v1, backs up before a future upgrade
  (`cur > 0`) and applies numbered steps; unknown versions are rejected.
- Backups: `VACUUM INTO` snapshots named `exam_trainer-YYYYMMDD-HHMMSS-<tag>.db`, pruning the
  newest 15, one automatic `auto` backup per day only when `exams`/`qstate` have rows, a one-time
  `before-flutter` backup on first open of a populated database, and a `before-clear-history`
  backup before deleting history.
- `lib/data/models/db_models.dart`, `repositories.dart`, `daos/`: repository interfaces and DAOs
  for settings, categories, PDFs, qstate, exams/answers and snapshot. Queries mirror
  `database.py`, including case-insensitive categories, absolute `path_key`, first-wins
  fingerprint reconciliation (`moved`/`stale`/`restored`), note trimming/5000-character limit,
  question flag transitions, atomic exam+answers inserts and transactional category deletion.
  JSON columns use `lib/core/python_json.dart` (Python `json.dumps` byte format: ASCII escapes,
  `, ` / `: ` separators).
- `lib/data/models/exam_models.dart`: `ExamConfig`, `Session` (`create`, `answer`, feedback
  locking, toggling, timing/pause/resume, `endless` extend, `survival`/`endless` finalize,
  summaries, results, answer records, exam record JSON, `toState`/`fromState`, `fromRecord`,
  `retryConfig`, mode labels) and `buildPool`.
- `lib/data/models/open_data.dart` and `lib/services/library_worker.dart`:
  `OpenData` (with isolate-safe JSON form), `questionFps`, and `prepareOpenData` (stat/hash/parse
  with Python progress texts, missing/non-PDF/no-question errors and size+mtime known-row skip).
- `lib/services/library_service.dart`: `prepare`, `prepareInIsolate`, `status`, `register`
  (`new` / `existing` / `updated` / `relinked` / `duplicate`, removed restore, moved relink),
  `reconcile`, `completeOpen`, `relink`, LRU `QuestionBank` cache (`cachedBank`, `remember`,
  `forget`, `closeAll`, max 3) and `describeReport` with the exact Python texts.
- `lib/services/session_service.dart`: snapshot save/restore/clear, `saveFinished` (exam+answers,
  qstate recording, snapshot clear) and `loadHistorySession`.
- `lib/services/revision_service.dart`: `revisionSources`, `counts`, `countsByPdf`, `questions`,
  `pool`, `makeConfig`, `clearMistake`.
- `lib/services/stats_service.dart`: `overview`, `recentExams`, `daily`, `perPdf` with an
  injectable "today" clock matching `exam_stats.py`.
- `lib/services/export/`: `CsvExporter` (UTF-8 BOM, CRLF, Python quoting; history and statistics
  CSV), `exportBankJson`/`pythonJsonPretty` (Python `ensure_ascii=False, indent=2` layout,
  atomic write), clipboard `numbersText`/`resultsText`, and `ReportPdfExporter` (A4 vector PDF
  with the Python sections, colours, option boxes, tags, notes and footer; bundled Noto Sans
  Regular/Bold; RGBA question pictures encoded as PNG).
- `lib/services/settings_service.dart` and `legacy_settings_importer.dart`: defaults merged with
  stored rows, unknown keys kept in memory/DB, invalid JSON rows left untouched, typed getters,
  and the one-time `~/.exam_trainer.json` mapping from `ui/app.py` (read-only legacy file,
  Python truthiness/`int`/`str` conversion, sets `legacy_imported` even when missing/invalid).
- `lib/services/task_service.dart`: generic async tasks and worker-isolate tasks
  (`libraryPrepare`, `slowProgress`) with throttled progress, cancellation, error decoding and
  no callbacks after cancellation; `lib/services/platform_service.dart`: platform-specific
  open-folder command with injectable launchers.
- `lib/app/app_state.dart` accepts an optional `SettingsService` and persists theme/font size;
  `lib/main.dart` opens the database, settings, imports legacy settings, runs the daily backup
  and falls back to defaults if opening fails. No screens were changed.
- `flutter/tool/m3/make_reference_data.py`: generates all M3 fixtures from the unmodified Python
  reference (`test/fixtures/db/legacy_v1.db`, `legacy_unversioned.db`,
  `legacy_v1_expected.json`, `test/fixtures/settings/legacy_v1.json`,
  `test/fixtures/export/{history.csv,stats.csv,stats_expected.json,bank.json,
  session_results.json,results_text.txt}`).

### Verification

- `flutter analyze`: clean. `dart format --output=none --set-exit-if-changed lib test tool`: clean.
- `flutter test`: **208 tests pass** = 122 existing M0-M2 tests + 86 new M3 tests:
  - `test/data/database_migration_test.dart` (22): exact schema vs Python fixture, all rows from
    the real Python v1 database, unversioned legacy database, newer-version rejection, unknown
    tables/rows preserved, Dart writes read by Python (including a Dart backup opened by the
    Python `Database` class), Python writes read by Dart, settings JSON bytes/categories/PDF/
    qstate/exam/snapshot/backup/rollback behavior.
  - `test/data/session_test.dart` (12): Python session reference (`session_results.json`),
    Python snapshot restore, state roundtrip, fromState pruning, history `fromRecord`, pool/
    modes/timing/feedback/dynamic modes/retry.
  - `test/services/library_service_test.dart` (16): prepare/progress/errors, register new/
    existing/duplicate/restored/updated/relinked, completeOpen, relink clash, LRU bank eviction,
    cachedBank invalidation, status, worker isolate prepare/error/known row, exact report texts.
  - `test/services/session_persistence_revision_stats_test.dart` (13): statistics vs
    `stats_expected.json`, history/stats CSV byte equality with Python, snapshot JSON
    compatibility, saveFinished/history reload, revision counts/pools/config/clearMistake.
  - `test/services/exports_settings_task_test.dart` (23): bank JSON byte equality with Python,
    clipboard text, PDF report content/filters/cancellation/Azerbaijani glyphs/pictures, PNG
    encoder, settings merge/persistence/typed getters, legacy import compatibility, AppState
    persistence, task progress/cancel/isolate errors, platform helpers.
- Python-Dart database compatibility was executed in this VM via the project `.venv`
  (conditional tests; they skip when the venv is absent): schema and all legacy rows matched;
  Python read Dart-written settings/category/PDF rows and a Dart backup; Dart read Python-written
  settings and qstate changes.
- Backup/restore: VACUUM INTO backup keeps `user_version=1`, schema and data; opening a backup
  restores all four exams, five active qstate rows, settings and PDFs; pruning keeps the newest 15
  by file time; WAL and `foreign_keys=ON` are active.

### Discrepancies and unverified areas

- Only schema version 1 exists in Python, so there is no real v1 -> v2 migration to run. The
  unversioned legacy fixture (user_version=0 with existing tables), the exact newer-version
  rejection and the pre-upgrade backup hook were tested/implemented, but the backup-before-upgrade
  branch itself cannot be exercised until a future schema version is added.
- Backups use SQLite `VACUUM INTO` instead of Python's `sqlite3.Connection.backup`; a Dart backup
  was opened by the Python `Database` class and a Python database by Dart. Long-running
  concurrent two-instance use was not tested.
- The WAL -> DELETE fallback path is implemented, but only the normal WAL path was exercised on
  this Linux x64 VM; WAL-unavailable filesystems and mobile/Windows/macOS SQLite builds are
  unverified.
- The PDF report is a vector re-layout with the `pdf` package and bundled Noto Sans, not a
  pixel-identical copy of the Pillow raster report (150 dpi, system font search, Pillow image
  scaling). Content, sections, filters, notes, score colours, page footers and Azerbaijani glyph
  extraction were verified with PDFium; visual appearance was not inspected, and the M0 note
  about missing Noto Sans symbols (`√`, `⏳`) still applies if such symbols appear in question
  text.
- PDF text extraction from generated reports drops zero-width synthetic spaces (M2 extractor
  behaviour), so report tests compare space-stripped text. The PDF itself renders normal spacing.
- `main.dart` now opens the database and imports legacy settings, with a silent fallback to
  defaults on failure because error UI belongs to a later UI milestone. Asynchronous settings
  writes from `AppState` are fire-and-forget; write errors are not shown yet.
- `PlatformService.openFolder` was tested with injected launchers for macOS/Linux and the
  Windows startfile callback; the real Windows shell launch (`explorer.exe`) and mobile folder
  opening are unverified/unimplemented.
- Platform builds, real devices and visual UI inspection remain unverified on this VM (Linux x64
  only).

### Next milestone

M4 - UI data wiring for the existing shell (library, setup, exam, revision, bookmarks, history,
statistics, settings screens) using the M3 services without adding new product features.

## M4 - Design system + shell

Scope: theme (contrast-corrected), typography, shared widgets, adaptive navigation shell,
dialogs, keyboard/focus framework, task progress strip and a golden baseline, as defined in
`FLUTTER_MIGRATION_PLAN.md`. No screen feature wiring was added; the existing routes still use
their M1-M3 content.

### Decisions

- The shared UI layer stays in the existing `material_ui` package. New reusable widgets are
  UI-neutral models/painters in `lib/ui/widgets/` and do not import PDF or Drift code directly.
- Fullscreen is exposed through a pluggable `WindowService`. `NoopWindowService` is the default
  so tests and the app work without a platform window plugin; a real desktop driver remains
  deferred to M10 as recorded in the M0 log.
- `TaskService` now enforces one active task with `TaskBusyException`. `TaskController` wraps it
  for the app-level `TaskProgressStrip` and clears busy state before calling completion callbacks.
- Text prompt validation is shown inline. Category rename/add errors are shown in a warning
  dialog titled `Category` with the callback message.
- Dialog buttons follow `RESPONSIVE_UI_SPEC.md` and the Python reference: guard
  Resume/Discard/Cancel; leave Pause exam/Discard exam/Stay; finish Cancel/Finish exam;
  destructive delete actions use `badb`.
- Desktop header keeps the original labels (`How to use   F1`, `Dark / Light   F2`, plus
  `Fullscreen   F11`). Phone headers collapse these into a `More actions` menu. At large text
  scale the desktop header action area is bounded and wraps instead of overflowing.
- Shell breakpoints: `usesBottomBar = width < 600 || (width < 840 && height < 480)`;
  `usesRail = 600 <= width < 1200 && !usesBottomBar`; `usesSidebar = width >= 1200`; the rail is
  extended at `width >= 840`. Short windows (`height < 660`) use a scrollable rail with icon and
  visible labels so all 8 destinations stay reachable where `NavigationRail` would overflow.
- Global Escape leaves fullscreen only when no popup route (dialog, bottom sheet, menu) is open.
  A navigator observer tracks popup routes because the initial route stack depth is not a
  reliable test for an open modal.

### Implemented

- `lib/ui/strings.dart`: centralized user-facing strings used by the shell, dialogs and tests.
- `lib/ui/widgets/app_focus_ring.dart`: `AppFocusRing`, `FocusRingPainter` and
  `AppFocusSurface` with accent focus ring (2.5 px, >=3:1 contrast), hover/pressed states,
  Enter/Space activation, semantics, selected state and tooltip support.
- `lib/ui/widgets/question_content.dart`: UI-neutral `QuestionBlock` / `QuestionTextBlock` /
  `QuestionImageBlock` / `QuestionOptionData` / `QuestionViewerData` models and `QuestionBlocks`
  with asynchronous RGBA image decode and 0.75 display scale.
- `lib/ui/widgets/option_row.dart`: `OptionState` (normal, selected, correct, wrong),
  `optionLetters`, letter badge, state icons, semantics, focus ring and 48 dp target.
- `lib/ui/widgets/question_card.dart`: `QuestionCard` with responsive header, tools, note and
  footer.
- `lib/ui/widgets/adaptive_table.dart`: `AppTableColumn` and `AdaptiveTable` (DataTable with
  horizontal scroll on wide layouts, cards on narrow layouts, custom card builder).
- `lib/ui/widgets/app_search_field.dart`: search field with clear button, semantics and theme
  focus styling.
- `lib/ui/widgets/app_chart.dart`: `ChartMath` helpers and `AppChart` bar/line custom painter
  with axis labels and semantics.
- `lib/ui/widgets/app_chip.dart`: interactive chip mode with focus ring, selected state,
  tooltip and 48 dp target; existing display mode is unchanged.
- `lib/ui/keyboard/app_shortcuts.dart`: `isEditingText`, `runUnlessEditingText`,
  `buildGlobalShortcuts` (F1/F2/F11 and Ctrl/Cmd plus/minus) and `AppGlobalShortcuts`.
- `lib/ui/shell/app_shell.dart`: phone bottom bar plus overflow sheet, tablet/desktop rail and
  desktop sidebar, desktop header actions, short-window scrollable rail, fullscreen action,
  task strip integration, semantics and strings.
- `lib/ui/shell/task_progress_strip.dart`: progress bar, status text and Cancel, compact layout
  on narrow or large-text screens, hidden when no task is active.
- `lib/controllers/task_controller.dart`: `TaskController` around `TaskService`.
- `lib/services/task_service.dart`: `TaskBusyException`, `isBusy`, single-active-task guard,
  and `runIsolate` cleanup ordering before callbacks.
- `lib/services/window_service.dart`: `WindowService` and `NoopWindowService`.
- `lib/app/app_state.dart`: optional `WindowService`, `fullscreen`, `toggleFullscreen`,
  `exitFullscreen` and `TaskController tasks`; disposes them with the state.
- `lib/app/app.dart`: global shortcuts, F11 toggle, Escape leave-fullscreen guard, help/theme/
  font actions and popup-route observer.
- `lib/ui/dialogs/adaptive_dialog.dart`: `dialogIsFullScreen`, `showAppDialog`, `AppDialogFrame`
  with Escape shortcut above the focus scope, ordered focus traversal, close-order support,
  full-screen mode on phones and landscape phones, action wrapping/stacking and a stable panel
  key for size tests.
- `lib/ui/dialogs/confirm_dialogs.dart`: message, confirm, guard, leave-exam and finish-exam
  dialogs plus `destructiveButtonStyle`.
- `lib/ui/dialogs/text_prompt_dialog.dart`: text prompt and `showRenamePdfDialog` with trim,
  empty rejection and 120-character limit.
- `lib/ui/dialogs/note_dialog.dart`: `NoteDialog` / `showNoteDialog`; null cancel, `''` delete,
  trimmed save, title shown, adaptive size and large-text height handling.
- `lib/ui/dialogs/category_dialog.dart`: `CategoryItem`, `CategoryDialog` and
  `showCategoryDialog` with add, rename, delete, selection, callback errors in a warning dialog
  and delete confirmation.
- `lib/ui/dialogs/question_viewer_dialog.dart`: `QuestionViewerDialog` and
  `showQuestionViewerDialog` with stem, options, note edit/delete, toggle controls and missing
  question state.
- `lib/ui/dialogs/overview_dialog.dart`: `ExamOverviewDialog` and `showExamOverviewDialog`;
  adaptive tile grid with vertical/horizontal scrolling, legend, current/marked/answered
  styles, arrow/Enter/O/Escape keys, 48 dp tiles and a single-instance guard that resets when
  the dialog state is disposed.
- `lib/ui/dialogs/help_dialog.dart`: reworked onto `AppDialogFrame` with scrollable tabs,
  single-instance guard, focus/Escape and adaptive sizing.
- Tests and golden baseline:
  - `test/ui/m4_test_utils.dart`, `test/ui/m4_widgets_test.dart`,
    `test/ui/m4_dialogs_test.dart`, `test/ui/m4_shell_test.dart`,
    `test/controllers/task_controller_test.dart`, `test/ui/m4_golden_test.dart`.
  - `test/ui/goldens/m4_design_system_light.png` and `m4_design_system_dark.png`.
  - `test/ui/app_shell_test.dart` updated for the corrected short-window rail rule and the
    phone overflow menu.

### Verification

- `flutter analyze`: clean (0 issues).
- `dart format --output=none --set-exit-if-changed lib test tool`: clean after formatting.
- `flutter test`: **284 tests pass, 2 skipped** (the existing large-bank performance test skips
  when its 1500-page generated fixture is missing). New M4 tests: 78 across the five M4 test
  files:
  - `m4_widgets_test.dart` (24): focus ring, contrast, focusable surfaces, 48 dp targets,
    option states/semantics, question card/blocks, adaptive table, search field, chart math and
    painting, chips and keyboard guards.
  - `task_controller_test.dart` (9): single-active-task guard, progress/label/busy lifecycle,
    cancel/error paths, progress strip layout and fullscreen state/window service.
  - `m4_dialogs_test.dart` (31): message/confirm/guard/leave/finish buttons and results,
    full-screen rules, prompt validation/rename limits, note editor, category CRUD and error
    warnings, question viewer toggles/note flow, overview navigation/keys/large banks/clamps,
    Help single-instance/focus/Escape/tabs at 2x.
  - `m4_shell_test.dart` (12): reachability of all 8 destinations across phone bottom bar/More
    sheet, rail (including the 844x390 scrollable rail) and desktop sidebar, no overflow across
    sizes/scales/themes, More sheet, header actions, F11/Escape behavior, Escape-closes-dialog
    precedence, task strip from the shell and the text-field keyboard guard.
  - `m4_golden_test.dart` (2): light and dark design-system baselines with bundled Noto Sans
    and Material icon fonts.
- Visual check: the two generated golden PNGs were opened and inspected; text, button, chip,
  card and option states render in both themes.

### Remaining issues and unverified assumptions

- `WindowService` uses `NoopWindowService` by default. Real desktop fullscreen window changes
  and the platform plugin/driver are deferred to M10; button/menu/F11/Escape state transitions
  are tested with a fake service.
- New golden images were generated on this Linux x64 VM. Font rasterization can differ on
  other OS/Skia builds; goldens should be regenerated only with a reviewed visual diff.
- Keyboard shortcuts, focus traversal and dialogs were tested with widget tests and the
  Material test font/real bundled fonts, not on physical desktop/mobile devices. IME input
  for Azerbaijani letters and real platform focus/back behavior remain unverified.
- Carry-forward items not required by M4 and still open: real v1 -> v2 database migration and
  backup recovery verification (no v2 schema exists yet), visual comparison of PDF reports with
  the Python Pillow output, and platform-specific PDFium builds/device testing.

### Next milestone

M5 - Home + Setup + snapshot guard, as defined in `FLUTTER_MIGRATION_PLAN.md`.

## M5 - Home + Setup + snapshot guard

Date: 2026-12-25
Scope: M5 from `FLUTTER_MIGRATION_PLAN.md`; behavior reference: Python application,
`FEATURE_INVENTORY.md` and `RESPONSIVE_UI_SPEC.md`.

### Delivered

- **Home** (`lib/ui/screens/home_screen.dart`, `lib/controllers/home_controller.dart`):
  first-time/returning welcome headings (first-time matches Python: no finished exams yet),
  unfinished-exam banner with Resume/Discard, empty-library state with "Add your first PDF"
  through the file picker, four overview stat cards (exams, accuracy, active mistakes, study
  time), quick actions (New exam, Revise mistakes, Statistics), recent PDFs with ellipsized
  names/tooltips and per-row Start, and the Last exam summary. Loading state, load error with
  retry, and the no-database empty fallback are covered.
- **New exam Setup** (`lib/ui/screens/setup_screen.dart`, `lib/controllers/setup_controller.dart`):
  empty-library Browse state; PDF dropdown with `Name (questions) [category]` labels and
  Browse/import; bank loading status (`Reading the PDF…`, `✔ N questions (#first – #last)`);
  six mode cards with icons, descriptions, selected state and keyboard/touch operation;
  configuration card with live pool feedback and unknown-token list, example chips, All button,
  timed/survival/endless-specific fields and notes, shuffle checkbox; Python-order validation
  messages; count > pool info and capped start; preset question-pool path; settings persistence
  (`last_pdf_id`, `default_mode`, `default_shuffle`, `default_count`, `last_range`, with the
  Python endless/preset exceptions); PDF-changed notice and open-failure dialog/status.
- **PDF import and picker** (`lib/services/import_service.dart`, `lib/ui/screens/import_feedback.dart`):
  `PdfFilePicker`, `FileImportService` (`file_selector` 1.1.0) and `PdfImportService.importPaths`
  with the single-task guard, progress labels, per-file errors, duplicate handling, new-PDF id,
  and exact Python dialog/toast texts (`Import`, `Import finished`, single-file toast,
  `Cancelled.`, busy message).
- **Interrupted-exam guard and resume** (`lib/controllers/exam_flow_controller.dart`):
  snapshot detection using Python truthiness, Resume/Discard/Cancel guard (prompted regardless
  of autosave), Cancel/Escape keeps the snapshot, explicit Discard clears/replaces it,
  autosave on/off handling, marked-question flags, fullscreen setting, missing-PDF toast,
  invalid-snapshot warning + clear, unreadable-PDF error that keeps the snapshot, and the
  `AppState.currentSession` handoff for the future exam screen (M6; no exam route is added in
  M5). Home reloads after Resume and the banner still reflects the preserved snapshot because
  no exam screen exists yet.
- **Wiring** (`lib/app/app_state.dart`, `lib/app/app_router.dart`, `lib/main.dart`,
  `lib/ui/dialogs/confirm_dialogs.dart`, `lib/ui/widgets/mode_card.dart`,
  `lib/ui/widgets/empty_state.dart`): AppState owns the DB-backed library/import services,
  `SetupArgs` route arguments (pdf id, mode, preset), shared `UnfinishedExamChoice`, full-width
  empty-state action and reusable `ModeCard`.
- **Fixes found by M5 tests**: validation warnings now open their dialog before the ready check;
  the shuffle `CheckboxListTile` is wrapped in a transparent `Material` inside cards; the Home
  banner actions wrap/stack instead of overflowing at 2x text; mode-card Enter/Space activates
  the card while the desktop Enter-to-start shortcut works from the page and ignores focused
  controls and text fields.
- **Tests** (`test/m5_test_utils.dart`, `test/controllers/m5_flow_controllers_test.dart`,
  `test/services/import_service_test.dart`, `test/ui/m5_home_test.dart`,
  `test/ui/m5_setup_test.dart`, `test/ui/m5_golden_test.dart`): 90 new tests covering Home
  empty/populated/banner/guard/navigation/responsive/dark, PDF selection/Browse/import/error,
  setup validation and config persistence, all six modes keyboard and touch, Enter-to-start,
  guard Resume/Discard/Cancel/Escape with autosave on/off, preset route, long names, keyboard
  insets and small-phone dialogs. Responsive matrix: 320x568, 430x932, 640x360, 768x1024,
  1024x768 and 1440x900 at 1x and 2x text; keyboard test at 390x844 with 300 px bottom inset;
  dialog tests at 320x568 @ 2x. Long PDF names are covered on Home and Setup.
- **Goldens** (`test/ui/goldens/m5_home_light.png`, `m5_setup_dark.png`): populated Home with
  unfinished banner (light) and Setup with loaded bank (dark), desktop 1280x900; both PNGs
  were opened and inspected.

### Verification

- `flutter analyze`: clean (0 issues).
- `dart format --output=none --set-exit-if-changed lib test tool`: clean (126 files, 0 changed).
- `flutter test`: **374 tests passed, 2 skipped** (the existing large-bank performance test
  skips when its generated 1500-page fixture is missing). New M5 tests: **90**.
- `file_selector: ^1.1.0` added with `flutter pub add file_selector` (lockfile updated).

### Remaining issues and unverified assumptions

- M5 has no exam screen/route (M6 scope); starting or resuming sets
  `AppState.currentSession` as the handoff. Home after Resume still shows the unfinished banner
  because the snapshot is preserved and there is no exam screen to switch to yet.
- The OS file-picker dialog itself is not driven in tests; widget tests inject
  `FakePdfFilePicker`, and `FileImportService` is checked for availability only. Real desktop
  and mobile picker behaviour remains to be verified on devices.
- Responsive, keyboard-inset and dialog checks used the Flutter test window and bundled fonts,
  not physical phones/tablets/desktops. Golden rasterization can differ on other OS/Skia
  builds; regenerate only with a reviewed visual diff.
- Carry-forward items not required by M5 and still open: real v1 -> v2 database migration and
  backup recovery verification, visual comparison of PDF reports with the Python Pillow output,
  and platform-specific PDFium builds/device testing.
- No commit or push was made; changes remain in the worktree.

### Next milestone

M6 - Exam screen, per `FLUTTER_MIGRATION_PLAN.md`.

## M6 - Core Exam Experience

Date: 2026-12-26
Scope: M6 from `FLUTTER_MIGRATION_PLAN.md`; behavior reference: Python `exam_engine.py`,
`ui/exam_screen.py`, `ui/app.py`, `FEATURE_INVENTORY.md` and `RESPONSIVE_UI_SPEC.md`.

### Delivered

- **Exam screen** (`lib/ui/screens/exam_screen.dart`, full-screen route, no app shell):
  header with question counter, mode label/icon, marked chip, survival hearts, timer chip and
  answered count/progress; `QuestionCard` stem (text and decoded PDF images), note line,
  options A-H with selection/feedback states, game-over banner; responsive bottom bar (phone
  icon buttons + overflow menu, tablet two rows, desktop single row with wrapping);
  previous/next/finish controls; overview grid dialog; note dialog; finish-unanswered
  confirmation; leave dialog (Pause / Discard / Stay); error dialogs; system Back opens the
  leave flow; unavailable-session fallback; automatic fullscreen exit when the exam ends.
- **Exam controller** (`lib/controllers/exam_controller.dart`): UI-neutral state around the
  existing `Session` model. Answer pick/change/deselect, locking, practice correct/wrong
  states, survival lives/game over, endless extension, timed countdown and time-up, option
  letter mapping through `Session.order`, question numbering/visited position, marked flags,
  favourite/difficult/note qstate, finish rules (`confirm_finish`, unanswered count, dynamic
  modes, time-up) and serialized autosave/tick behaviour matching Python.
- **Keyboard** (`exam_screen.dart`): A-H / 1-8 selection, arrows, Enter (ignored on focused
  controls), Home/End, M/S/X/N/O, Ctrl/Cmd+Enter finish, Escape handling left to dialogs.
- **Timer and lifecycle**: 1 s periodic timer plus post-frame catch-up tick; timed elapsed vs
  remaining, red timer under 60 s; time-up info dialog then automatic finish without the
  unanswered prompt; lifecycle paused/inactive/hidden/detached forces a snapshot save (when
  autosave is on), keeps the session clock running, and resumed catches up immediately so a
  background time-up finishes on return.
- **Persistence** (`lib/services/session_service.dart` `saveSnapshot`,
  `lib/controllers/exam_controller.dart`): autosave on ticks and actions, autosave-off
  behaviour, explicit Pause always saves, Discard waits pending saves then clears snapshot and
  blocks writes, finish flushes pending work, saves the exam/answers/qstate, clears the
  snapshot and records `lastFinishedExamId` / `lastFinishedSession` for M7.
- **Routing/wiring** (`lib/app/routes.dart`, `lib/app/app_router.dart`,
  `lib/app/app_state.dart`, `lib/controllers/exam_flow_controller.dart`,
  `lib/ui/screens/home_screen.dart`, `lib/ui/screens/setup_screen.dart`,
  `lib/data/models/exam_models.dart`): `/exam` route with `ExamArgs` (optional injected
  monotonic clock for tests), Home Resume and Setup Start navigate to `/exam` with the
  session; automatic-fullscreen tracking; `Session` accepts an injected `Random` for
  deterministic shuffle tests; `ExamStrings` additions.
- **Reference parity** (`test/fixtures/exam/m6_engine_reference.json`): Python-generated
  fixture using `exam_engine.py` with a 6-question fake bank and frozen clock, covering mode
  metadata, sequential scoring/record, practice locking, survival game over/truncation,
  endless extension/finalization and timed countdown/time-up. Dart tests compare summary,
  answers, ids, ordering and state.
- **Tests**: 70 new M6 tests across controller parity, functional widget tests, responsive
  tests and goldens (see `M6_REPORT.md`).
- **Goldens** (`test/ui/goldens/m6_exam_standard_light.png`,
  `m6_exam_survival_dark.png`, `m6_exam_images_light.png`): desktop Standard with marked
  chip/note/favourite/difficult/selected option, phone Survival game over (dark), and a
  desktop question with a decoded PDF image; all three PNGs were opened and inspected.

### Verification

- `flutter analyze`: clean (0 issues).
- `dart format --output=none --set-exit-if-changed lib test tool`: clean (133 files, 0 changed).
- `flutter test`: **444 tests passed, 2 skipped** (the existing large-bank performance test
  skips when its generated 1500-page fixture is missing). New M6 tests: **70**.
- No commit or push was made; changes remain in the worktree.

### Remaining issues and unverified assumptions

See the `M6_REPORT.md` "Remaining issues and unverified assumptions" section. In short: the
Results/Review screen is M7 scope (M6 navigates Home after saving and records the handoff),
device/touch/virtual-keyboard/fullscreen behaviour was not exercised on physical hardware,
lifecycle and Back were simulated through test bindings, resume tests use a fixture PDF, and
golden fonts render the `✓` glyph as a box because the bundled test font lacks it (platform
fallback supplies it in the app).

### Next milestone

M7 - Results / Review, per `FLUTTER_MIGRATION_PLAN.md`.

## M7 - Results + Review + PDF export

Date: 2026-12-26
Scope: M7 from `FLUTTER_MIGRATION_PLAN.md`; behavior reference: Python `ui/results_screen.py`,
`ui/app.py` (`finish_exam`, `retry_session`), `exam_engine.py`, `export.py`, `FEATURE_INVENTORY.md`
(S-04) and `RESPONSIVE_UI_SPEC.md` (2.4). No new functionality was introduced beyond the original
Python Results/Review behavior; the Python reference sources were not modified.

### Delivered

- **Results screen** (`lib/ui/screens/results_screen.dart`, full shell screen with no selected
  navigation destination): score ring (110-130 scaling, Python `:.0f` text, ok/warn/bad colour at
  70/50), `{correct} / {n} correct` title, `{pdf}  ·  {Mode} mode` (+ `  ·  review`) subtitle,
  2x2 phone / 1x4 desktop stat tiles (Correct, Wrong, Unanswered, Time), missing-question warning,
  action bar (History on review, New exam, Retry wrong / unanswered, Copy numbers, Copy summary,
  Export PDF…), info label, Show filters (All/Wrong/Unanswered/Marked ⚑ with counts), lazy
  `SliverList.builder` question cards with verdict headers, `⚑ marked`, A-H options (correct green,
  wrong chosen red, others normal, read-only), note line, favourite/difficult/note tools, empty
  `Nothing to show here.` states, unavailable fallback with Home, loading state.
- **Results controller** (`lib/controllers/results_controller.dart`): UI-neutral state around the
  existing `Session`. Derives all displayed values from the actual persisted exam/session data and
  the database (PDF name with bank fallback, stored summary for review or live session summary,
  statuses, order, answers, flags, missing count, lazy question views with text/image blocks,
  qstate favourite/difficult/note, filter counts/selected indices, clipboard texts, retry config,
  export meta/notes/filter mapping). `ResultsArgs` route arguments; `ResultsFilter`.
- **Handoff**: `ExamScreen._finish` now navigates to `/results` with
  `ResultsArgs(session, examId)` after `ExamFlowController.recordFinished`; `/results` without
  arguments falls back to `lastFinishedSession` / `lastFinishedExamId`, then to the unavailable
  state when neither a session, database or flow exists.
- **Tools**: favourite/difficult/note use `qstate` keyed by PDF id and fingerprint; persist and
  reload after every change; notes dialog edits/saves trims/deletes; safe no-op when the session
  has no PDF id (Python would fail there).
- **Copy/Retry**: Copy numbers (`2,3,5` style) and Copy summary (`Exam Trainer - ...` text) write
  the system clipboard and show the Python info texts. Retry uses `retryConfig` through
  `ExamFlowController.startFromSetup` with the same unfinished-exam guard (Cancel/Discard) and
  starts the revision exam on `/exam`; disabled when there are no wrong/unanswered questions.
- **PDF export**: save picker abstraction (`lib/services/file_save_service.dart`,
  `file_selector.getSaveLocation`, documents-folder fallback when the platform dialog is
  unavailable), suggested name `exam-results-YYYYMMDD-HHMM.pdf`, `state.tasks.start` with label
  `Creating the PDF report…`, progress strip, current filter mapped to report selection
  (Unanswered → wrong), non-stale notes, `finished = session.started_at` (Python quirk), stored
  summary when reviewing, `PDF saved` info and `Saved {name} ({pages} pages)` toast; busy,
  cancelled and error handling via toasts/dialogs.
- **Shell/routing** (`lib/ui/shell/app_shell.dart`, `lib/app/routes.dart`, `lib/app/app_router.dart`):
  `AppShell`/`ShellScaffold` accept a nullable `destination` and optional `title`; phone
  `NavigationBar` keeps a valid index (More) with selection visuals suppressed through
  `NavigationBarTheme`, rail `selectedIndex` is null, sidebar has no selection, system Back goes
  Home; `/results` route added.
- **Python parity helpers** (`lib/core/formatters.dart`): exact IEEE-754 half-even `pyFixed`
  rounding; `fmtPct` and the ring text use it (Dart's `toStringAsFixed` rounds ties away from
  zero; Python round-half-even differs at 12.5, 2.5, 68.5, …).
- **Dialog fit fix** (`lib/ui/dialogs/note_dialog.dart`): short phones with large text
  (`scale > 1.4`, height < 700) use the full-screen note dialog so the longer Results note title,
  prompt and actions do not overflow.
- **Reference fixture** (`test/fixtures/results/m7_results_reference.json`, generator
  `tool/m7/make_results_reference.py`): generated from the unmodified Python `exam_engine`,
  `export` helpers and `ResultsScreen._selected` for a 6-question sequential exam (3 correct,
  2 wrong, 1 unanswered, 2 marked, 12 s): summary, statuses, verdicts, headers, filter counts and
  selected indices, wrong ids, clipboard texts, export selections, ring rounding/colour cases,
  title/subtitle strings.
- **Tests**: 58 new M7 tests (controller 16, Results UI 27, responsive 13, goldens 2); 7 M6
  finish expectations updated from Home to Results. Goldens
  `test/ui/goldens/m7_results_light.png` (1280x900) and `m7_results_phone_dark.png` (390x844)
  were opened and inspected.

### Verification

- `flutter analyze`: clean (0 issues).
- `dart format --output=none --set-exit-if-changed lib test tool`: clean (141 files, 0 changed).
- `flutter test`: **502 tests passed, 2 skipped** (the existing large-bank performance test skips
  when its generated 1500-page fixture is missing). New M7 tests: **58**.
- No commit or push was made; changes remain in the worktree.

### Remaining issues and unverified assumptions

See `M7_REPORT.md` "Known limitations and unverified behavior". In short: the platform save
dialog (`file_selector`) and clipboard were not exercised on physical devices (tests use
`FakeFileSavePicker` and a mocked clipboard; the documents-folder fallback is tested); real
device/touch/keyboard/fullscreen behavior still needs a manual pass; golden fonts render `✔`, `✘`,
`⚑` and `✓` as boxes because the bundled NotoSans test font lacks them (platform fallback
supplies them in the app); Python-authored PDF report pixels were not compared visually against
the Flutter report; carry-forward open QA items remain: real v1 → v2 database migration/backup
recovery, PDF report visual comparison with the Python Pillow output, platform-specific PDFium
builds/device testing, and unrelated platform verification.

### Next milestone

M8 - Library + Revision + Bookmarks + History (including the real History screen that the
Results `← History` action currently opens as the M8 placeholder), per
`FLUTTER_MIGRATION_PLAN.md`.

## M8 - Library + Revision + Bookmarks + History (2026-12-27)

Scope: M8 from `FLUTTER_MIGRATION_PLAN.md`; behavior reference: Python `ui/library_screen.py`,
`ui/revision_screen.py`, `ui/history_screen.py`, `ui/dialogs.py`, `ui/app.py`, `database.py`,
`export.py`, `tests/test_ui_smoke.py` and `tests/test_core.py`; `FEATURE_INVENTORY.md` and
`RESPONSIVE_UI_SPEC.md`. The Python reference sources were not modified.

### Implemented

- **Library screen** (`lib/ui/screens/library_screen.dart`, replacing the placeholder): toolbar
  with Add PDF(s)…, Export JSON…, category dropdown and Manage categories…; search field with
  250 ms debounce; All categories / Uncategorised / category filter; Recently opened card;
  library rows with name, category, question count, size, last opened, file status
  (`✔ file OK`, `✘ file not found`, `⚠ changed on disk - re-checked when opened`) and path;
  empty library and "Nothing matches" states; per-row actions: Open (bank load, missing/moved
  PDF handling, error dialog), re-read questions, locate file again (file picker and hash
  check), rename (trim, clip 120), category / new category, Export JSON, and Remove from
  library with the Python confirmation text. `add=true` route argument opens the file picker
  automatically after 150 ms (used from Library empty state and History/Revision/Bookmarks).
  Remove is a soft delete (PDF file, history, notes, statistics stay).
- **Library controller** (`lib/controllers/library_controller.dart`): `LibraryArgs`, load and
  refresh, debounced search, category filter, category rename/clip/forget, set/new category,
  soft remove, import with category filter, counts/size/status formatting and row ordering.
- **Question list scaffold** (`lib/ui/screens/question_list_screen.dart`,
  `lib/controllers/question_list_controller.dart`): shared by Revision and Bookmarks. PDF
  dropdown (index 0 = All PDFs, default is `pdf_id` or `last_pdf_id`, else the first PDF),
  source checkboxes with Python labels and counts, Most-missed sort, selected-row count,
  `AdaptiveTable` on desktop and cards on phones, empty-library and empty-list states (with
  Add PDF(s)… to Library), loading/error handling, viewer opening through the real
  `QuestionBank` and question viewer, and preset exam start.
  - Revision sources: Active mistakes, Unanswered, Marked for review, Difficult (defaults
    mistakes + skipped); Remove selected from mistake lists (confirmation, keeps statistics)
    and Start revision exam.
  - Bookmarks sources: Favourites, Difficult, With notes (all on by default); Remove bookmarks
    of selected (clears favourite/difficult flags, keeps notes) and Start exam.
  - Flags string, note preview clipped at 60 code points, ordering (most-missed first, then
    PDF name/question number, or input order) and empty texts match Python.
- **Revision and Bookmarks screens** (`lib/ui/screens/revision_screen.dart`,
  `lib/ui/screens/bookmarks_screen.dart`): thin wrappers around `QuestionListScreen` with the
  existing routes and optional `pdfId` route argument.
- **History screen** (`lib/ui/screens/history_screen.dart`, replacing the placeholder and the
  target of Results `← History`): empty state with Start an exam (Setup); PDF filter including
  removed PDFs; newest-first table/cards with the Python columns (Date, PDF, Mode, Questions,
  Correct, Wrong, Unanswered, Score, Time); row selection; Review (validates the PDF, missing
  PDF and "questions gone" messages, opens Results in review mode from the saved exam record),
  Export history CSV… (CSV (Excel), BOM, Python headers and formatting), and Delete exam with
  confirmation. Refresh after return from review/deletion.
- **History controller** (`lib/controllers/history_controller.dart`): PDF filter including
  removed PDFs, has-any-exams, exam load/filter, selection, delete.
- **Viewer mapper** (`lib/services/viewer_data.dart`): maps the current bank, question state
  and DB state to `QuestionViewerData` for the shared viewer.
- **Routing** (`lib/app/app_router.dart`, `lib/app/routes.dart` unchanged routes):
  `LibraryArgs` and `QuestionListArgs` passed to the Library, Revision and Bookmarks routes.
- **Strings** (`lib/ui/strings.dart`): all Library, Revision, Bookmarks and History strings
  copied from the Python UI (titles, subtitles, statuses, empty states, dialogs, info/toast
  texts, column headers, confirmations).
- **Python reference** (`tool/m8/make_m8_reference.py`,
  `test/fixtures/m8/m8_reference.json`): generated from the unmodified Python modules,
  DB schema and UI constants: revision/bookmarks constants, labels, counts, query rows with
  flags/times/note previews, PDF text `(N flagged)`, library constants/size cases/list rows,
  history strings, headers, rows, filter names, CSV text.
- **Tests**: 70 new M8 tests: controller/services 19, Library UI 17, Revision/Bookmarks UI 12,
  History UI 10, responsive/keyboard/dialog 7, Python parity 5. Coverage includes library
  load/import/remove/reopen, search/category/empty states, category rename/new/forget, re-read
  and locate, JSON export; bookmark and difficult create/remove/persist/reload and viewer
  navigation; revision selection, clearing mistakes, state and restart persistence; history
  records, order, filters, details, missing PDF/questions, review, CSV export, delete;
  responsive phone/tablet/desktop layouts, 48 dp touch targets, Tab focus and narrow dialogs;
  Python reference comparisons.

### Verification

- `flutter analyze`: clean (0 issues).
- `dart format --output=none --set-exit-if-changed lib test tool`: clean (153 files, 0
  changed).
- `flutter test`: **572 tests passed, 2 skipped** (the existing large-bank performance test
  skips when its generated 1500-page fixture is missing). The M8 reference fixture lives under
  `test/fixtures/m8/` so the PDF parity test does not treat it as a PDF fixture.
- M8-only run: **70 tests passed** (6 files).
- No commit or push was made; changes remain in the worktree.

### Remaining issues and unverified assumptions

See `M8_REPORT.md` "Known limitations and unverified behavior". In short: real platform file
pickers for Add / Locate / Export and the viewer on physical devices were not exercised (tests
use injected pickers, temp files and simulated window sizes); golden fonts still lack some
symbols (platform fallback supplies them at runtime); Python-authored PDF report pixel
comparison, real v1 → v2 database migration/backup recovery and platform PDFium/device testing
remain open carry-forward QA items. The M7 "History link target" item is resolved by the M8
History screen.

### Next milestone

M9 - Statistics + Settings + Help (statistics screen/charts, settings, data operations
(backup, open folder, clear history), help dialog, legacy import), per
`FLUTTER_MIGRATION_PLAN.md`.

## M9 - Statistics + Settings + Help (2026-12-27)

Scope: M9 from `FLUTTER_MIGRATION_PLAN.md`; behavior reference: Python `ui/stats_screen.py`,
`ui/charts.py`, `ui/settings_screen.py`, `ui/help_window.py`, `ui/app.py`, `exam_stats.py`,
`config.py`, `database.py`, `export.py`, `tests/test_core.py`, `tests/test_ui_smoke.py`;
`FEATURE_INVENTORY.md` (`S-09`, `S-10`, `D-01`, §3.6, §3.8, W-01/W-02/W-11/W-12/W-13) and
`RESPONSIVE_UI_SPEC.md` §2.8–2.10. The Python reference sources were not modified. All changes
remain uncommitted (no commit or push).

### Implemented

- **Statistics screen** (`lib/ui/screens/stats_screen.dart`, controller
  `lib/controllers/stats_controller.dart`): complete replacement of the placeholder. Loads
  persisted data through the existing `StatsService` (`exam_stats.py` port): overview, last 7
  days, last 30 days, latest 20 exams, per-PDF rows and 30-day daily series. Six stat tiles,
  Python period summary line / `No exams in this period.`, latest-score line chart (0–100 %),
  daily-answered bar chart with the Python 30 days / 7 days switch, per-PDF adaptive
  table/cards including removed PDFs, empty state with `Start an exam` → New exam, and
  `Export statistics (CSV)…` through the save picker + `CsvExporter.exportStatsCsv` with fresh
  recomputation, Python dialog/type/suggested filename, `Saved <name>` toast and `Export`
  write-error dialog. Loading, error/retry and database exceptions behave safely.
- **Settings screen** (`lib/ui/screens/settings_screen.dart`, controller
  `lib/controllers/settings_controller.dart`): complete replacement. Appearance Light/Dark
  choice chips and 9–20 font −/+ with bounds; the four Python exam checkboxes; default mode
  dropdown; default question count 1–9999 validated on focus loss and Enter/Done with invalid
  input reverting; `Stored in: <path>`, Python data explanation, Back up now, Open data folder
  and Clear exam history… with Python messages, double Yes/No confirmation, backup status and
  the `Data folder` error dialog. Invalid stored settings are sanitised for display.
- **Settings affect behaviour**: default mode/count/shuffle flow into `SetupController`;
  `confirm_finish` controls `ExamController.needsFinishConfirm`; `fullscreen_exams` triggers
  auto fullscreen on exam start; `autosave_sessions` controls the startup snapshot; theme/font
  change the live app; `seen_help` controls first-run help; legacy v1 settings drive a
  reopened app.
- **Help and startup** (`lib/ui/dialogs/help_dialog.dart`, `lib/app/app.dart`,
  `lib/main.dart`): original Python help steps/key sections/tips preserved, tabs Getting
  started / Keyboard & mouse / Tips, `Got it` action added, phone full-screen and per-tab
  scroll controllers + keep-alive (fixed the `PrimaryScrollController` multi-position
  assertion caught by the narrow-phone test). First-run help opens after 500 ms when
  `seen_help` is false (flag written before the timer); legacy PDF from the one-time v1 import
  auto-imports after 900 ms if the file exists, with the existing import outcome; missing file
  ignored.
- **Other fixes**: `CheckboxListTile` wrapped in transparent `Material` inside the settings
  card (removed the ListTile ink/background assertion); `AppState` accepts an injectable
  `PlatformService`; `HelpDialog` `Got it` action; M9 strings appended to
  `lib/ui/strings.dart`.
- **Reference fixture** (`test/fixtures/m9/m9_reference.json`, generator
  `tool/m9/make_m9_reference.py`): generated from the unmodified Python Help constants,
  `config.DEFAULT_SETTINGS` / font range, `exam_engine` mode order/labels and
  `exam_stats` formatters. Statistics parity also reuses the existing Python-generated
  `test/fixtures/export/stats_expected.json` and `stats.csv`; settings migration uses the
  existing `legacy_v1.json` / `legacy_v1.db` fixtures.
- **Tests**: 39 new M9 tests — Python parity 4, controllers 11 (Statistics empty/error/switch,
  Settings defaults/bounds/invalid/migration/backup/open-folder/clear-history, behaviour
  effects), Statistics UI 5, Settings UI 6, Help/startup UI 6, responsive/keyboard 3, goldens
  4. Goldens `test/ui/goldens/m9_stats_desktop_light.png`,
  `m9_stats_phone_dark.png`, `m9_settings_desktop_light.png`,
  `m9_settings_phone_dark.png` were generated and inspected. `M5Env` gained optional
  `platformService`, `statsToday`, deterministic `rootDir`, and `seen_help: true` default so
  older UI tests are not disrupted by the new first-run dialog; `pumpM8` accepts
  `legacyFilePath`.

### Verification

- `flutter analyze`: clean (0 issues).
- `dart format --output=none --set-exit-if-changed lib test tool`: clean.
- `flutter test`: **611 tests passed, 2 skipped** (the existing large-bank performance test
  skips when its generated 1500-page fixture is missing). Previous M0–M8 suites all pass.
- No commit or push was made; changes remain in the worktree.

### Remaining issues and unverified assumptions

See `M9_REPORT.md` "Known limitations and unverified behavior". In short: everything was
verified with widget/unit/golden tests, not on physical devices; real platform save picker and
`xdg-open`/`open`/explorer folder opening (tests inject fakes), real-device touch/keyboard/
fullscreen/Android back/iOS lifecycle, PDFium builds and large-PDF startup are unverified; the
legacy auto-import failure path with a corrupt PDF was not separately simulated; chart pixel
parity with Tk Canvas was not compared (data/axes/semantics tested, shared `AppChart`);
bundled test fonts lack some symbol glyphs. Carry-forward open QA items remain: real v1 → v2
database migration/backup recovery verification, pixel-level comparison of PDF reports with
the Python Pillow output, platform-specific PDFium builds/device testing, physical-device
pickers/clipboard/viewer, and full manual keyboard/touch/accessibility passes. The M7
History-link item was resolved in M8; no unresolved M8 item was hidden by M9.

### Next milestone

M10 - Platform hardening + release: safe areas, Android back handling, iOS lifecycle, desktop
window minimum size/clamping, signing/notarization, store metadata, manual test matrix per
`RESPONSIVE_UI_SPEC.md`, real-device stress tests, upgrade test with Python-created data and
documented rollback path.

## M10 - Platform hardening and release readiness (2026-12-27)

Scope: final hardening and release-preparation milestone. No product features or redesigns were
added, the Python reference was not changed, and no commit, push, publish or distribution was
performed. Full evidence is in `M10_FINAL_REPORT.md`; release notes are in
`M10_RELEASE_NOTES.md`; licence audit is in `flutter/THIRD_PARTY_NOTICES.md`.

### Implemented

- **Desktop window management:** `WindowManagerService` (`lib/services/window_service.dart`)
  on `window_manager` 0.5.1 + `screen_retriever` 0.2.x. Initial 1180x800, minimum 600x480,
  clamped to the primary display work area, centered, title `Exam Trainer`, normal title bar;
  real fullscreen calls for Linux/Windows/macOS. Mobile and tests keep `NoopWindowService`.
- **Startup failure screen:** `lib/app/startup_error_app.dart`; `lib/main.dart` now shows
  "The data could not be opened." with details and "files were not changed" instead of silently
  starting empty when the data folder/database cannot be opened. Desktop resolves
  `portable.flag` next to the executable; mobile resolves the app support directory.
- **Mobile PDF import (R-16):** Android/iOS picked PDFs are copied atomically to
  `<data>/pdfs/<sha256>.pdf` (temp + rename, reusable existing copy, friendly errors), the
  original display name is preserved, and the stable app-owned path is stored. Relink/locate on
  mobile re-copies into app storage. Desktop keeps external paths.
- **Platform helpers:** mobile "Open data folder" throws a clear unsupported message (Settings
  shows path + message); macOS uses a runner method channel `exam_trainer/platform`
  (`NSWorkspace.shared.open`) instead of sandbox-restricted `Process("open")`, with fallback for
  tests/non-standard builds. Android export fallback uses app-specific external storage, iOS the
  app Documents directory (Info.plist now exposes Files sharing/in-place and declares no
  non-exempt encryption). No share sheet was added.
- **Identity and metadata:** application id unified to `com.examtrainer.examtrainer` on
  Android, iOS, macOS, Linux (Windows executable remains `exam_trainer.exe`; RC CompanyName and
  copyright updated). Android release signing is optional from `android/key.properties` or
  `ANDROID_KEYSTORE_*` env vars; `REQUIRE_RELEASE_SIGNING=1` fails without a keystore; the
  fallback debug signing is documented as not publishable. `android/key.properties.example`
  added. Package `version` remains `2.0.0+1`.
- **Fonts and visual QA:** bundled Noto Sans Symbols, Noto Sans Symbols 2, Noto Sans Math and
  Noto Emoji (monochrome) with OFL texts, and added them to `AppTypography.fontFamilyFallback`
  plus system emoji fallbacks. Golden font loader (`test/ui/golden_fonts.dart`) now loads the
  same fonts; 13 golden images were regenerated and inspected. The missing `✔ ✘ ⚑ ★` tofu in
  the Results golden is fixed; check/cross/flag/star glyphs render correctly. `＋` still relies on
  system fallback. PDF report export uses Noto Sans only.
- **CI:** `.github/workflows/flutter.yml` formats `tool/` as well, installs `libx11-dev` and
  `libxi-dev`, builds all five targets with explicit artifact paths, checks the Linux bundle
  native libraries (`libpdfium.so`, `libsqlite3.so`, `libpdfrx_pdfium_gate.so`,
  `libwindow_manager_plugin.so`), uploads artifacts with `if-no-files-found: error` and 14-day
  retention. The workflow was not executed here.
- **Tests:** `test/services/m10_platform_hardening_test.dart` (10 tests: window clamping and
  fullscreen args, Noop, mobile import copy/name/dedupe, missing source, relink path,
  StartupErrorApp, mobile open-folder error, portable flag) and
  `test/services/m10_report_export_test.dart` (2 tests: report pages/MediaBox/fonts/title/order/
  notes/footers and Azerbaijani title extraction). No existing test was removed, skipped or
  weakened.
- **Docs:** rewrote `flutter/README.md`; updated root `README.md` status; added
  `flutter/THIRD_PARTY_NOTICES.md`, `M10_RELEASE_NOTES.md` and `M10_FINAL_REPORT.md`.

### Verification

- `flutter test`: **623 passed, 2 skipped**. Correction (RC1 audit): the 2 skipped tests were
  the two Python cross-runtime database tests (`Python virtualenv not available`), not the
  1500-question test. The 1500-question test ran because
  `test/pdf_large/sample_1500.pdf` exists. A targeted rerun of
  `test/data/database_migration_test.dart` with a temporary `.venv` passed 22/22. Previous
  M0-M9 suites and the 12 new M10 tests pass.
- `flutter analyze`: clean. `dart format --output=none --set-exit-if-changed lib test
  integration_test tool`: clean (168 files checked, 0 changed).
- **Linux x64 release build succeeded** with local sysroot/GTK/X11 toolchain:
  `flutter/build/linux/x64/release/bundle/`, 41 MB, containing `libapp.so` (9.2 MB),
  `libflutter_linux_gtk.so` (17 MB), `libpdfium.so` (7.7 MB), `libsqlite3.so` (1.8 MB),
  `libpdfrx_pdfium_gate.so`, `libwindow_manager_plugin.so`, `libscreen_retriever_linux_plugin.so`,
  `libfile_selector_linux_plugin.so`, all bundled fonts/OFL files and `NOTICES.Z`.
  Runtime launch under Xvfb created the `Exam Trainer` window at 1180x800 centered on a
  1280x900 display and the data folder with `exam_trainer.db`, `-wal`, `-shm`, `backups/` and
  `cache/`; the VM has no OpenGL, so the app could not render pixels (screenshot black). No
  real-window visual runtime verification on Linux.
- **Android release APK build succeeded**: `build/app/outputs/flutter-apk/app-release.apk`
  (86.0 MB / 82 MiB), package `com.examtrainer.examtrainer`, versionName 2.0.0, versionCode 1,
  minSdk 24, compile/targetSdk 36, label `Exam Trainer`, ABIs arm64-v8a/armeabi-v7a/x86_64 each
  with `libpdfium.so`, `libpdfrx_pdfium_gate.so`, `libsqlite3.so`, `libapp.so`/Flutter libs;
  fonts/OFL assets and `NOTICES.Z` present; only the auto-generated dynamic-receiver permission.
  **Signed with the Android Debug certificate** (`CN=Android Debug`), not publishable.
- **PDFium:** pinned `bblanchon/pdfium-binaries` release `chromium/8125` download URLs returned
  HTTP 200 (3-4 MB) for win-x64, win-arm64, mac-arm64, mac-x64, linux-x64, android-arm64,
  android-arm, android-x64; iOS XCFramework URL returned HTTP 200; hook verifies pinned
  SHA-256 checksums. Only Linux x64 and Android binaries were packaged; iOS/macOS use the
  `pdfium_flutter` XCFramework provider (not built here).
- **PDFium functional regression (Linux x64 native tests):** all existing parity tests pass
  (21-fixture corpus and the real UNEC PDF: 166 pages, 700 questions, identical text/items/
  fingerprints), 13 bank crops pixel-identical to Python (`maxChannelDiff=0`), Python-compatible
  gzip cache both directions, corrupt/encrypted/malformed/no-question error tests, bounded LRU
  caches. The generated 1500-question performance fixture was present and that test passed; the
  2 skipped tests were the Python cross-runtime database tests, rerun 22/22 with a temporary
  `.venv` during the RC1 audit.
- **PDFium/platform gaps:** Windows, macOS and iOS PDFium builds were not run; other real UNEC
  PDFs, scanned/encrypted/large real PDFs on devices, and memory behavior on mobile were not
  tested.
- **Database:** existing Python v1 compatibility and recovery tests pass (exact schema, legacy
  unversioned/versioned fixtures, Python reads Dart DB/backup, Dart reads Python data, row
  preservation, newer-version rejection, backup/prune, snapshot compatibility). Only schema v1
  exists, so a real v1->v2 migration remains unexercised; RC1 later added a real
  WAL-unavailable VFS test and a populated Python-folder upgrade test. Linux runtime created a
  fresh WAL database; a full upgrade of a populated Python user data folder inside the built
  app was not run on a device.
- **Python reference:** all 39 Python tests pass in the project virtualenv (`/tmp/m10venv`:
  `pillow pypdfium2 pdfplumber reportlab pypdf fonttools`). Python sources were not changed by
  M10 (pre-existing worktree changes outside `flutter/` untouched).
- **PDF report comparison:** generated `python_report.pdf` and `flutter_report.pdf` from
  `test/fixtures/export/session_results.json`; both 4 pages, A4 MediaBox 595.2x841.92. Python:
  513,188 bytes, raster (no embedded fonts/text), Title `python_report`. Flutter: 27,151 bytes,
  vector with embedded NotoSans-Regular/Bold, Title `Exam results`. Rendered pages 1-4 of both
  were inspected: sections, order, scores, notes and options match; page breaks differ (Flutter
  page 1 ends after q4 option C vs Python includes D; Flutter q14 header/stem at bottom of p3
  with image/options on p4 vs q14 entirely on p4; Python also splits q9). No pixel parity claimed.
- **Visual QA:** all existing goldens plus regenerated Results goldens were inspected; layouts
  at desktop and phone sizes are clean, symbols now render. Real screenshots from a running app
  were not available because of the VM OpenGL limitation.
- **Environment:** Flutter 3.50.4/Dart 3.14.4, local Ubuntu 24.04 sysroot (`/tmp/m10sysroot`),
  Android SDK platform 36/build-tools 36.0.0/NDK 28.2.13676358/CMake 3.22.1/JDK 17
  (`/tmp/m10android`). No MSVC, Xcode, macOS or signing credentials. CI is configured but not run.

### Remaining issues / release verdict

Not genuinely release-ready. Release blockers: Windows/macOS/iOS builds and runtime unverified;
CI matrix not executed; Android APK debug-signed only; no physical-device/emulator tests
(touch, system Back, iOS lifecycle, pickers, clipboard, share/save destinations, fullscreen under
a WM); Apple/Windows signing and notarization absent; only one real UNEC PDF; PDFium third-party
notice bundle incomplete; Linux runtime pixels and WAL-fallback/real upgrade on devices
unverified. The code is feature-complete and Linux/Android release builds succeed for testing.

## RC1 - Release Candidate QA audit (2026-12-27)

Independent evidence-based audit of M0-M10 before any fixes. No application source, test, build
configuration or user data was changed; no commit, push, publish or distribution was made.
Deliverables: `RELEASE_BLOCKERS.md`, `RELEASE_QA_CHECKLIST.md`, `RC1_AUDIT_REPORT.md`.

### Findings

- **M10 artifacts re-verified:** Linux bundle (41 MB; launcher SHA-256 `de954975...68bd4`),
  Android APK (86.0 MB; SHA-256 `13d55cc5...a4fc5`), native libraries/ABIs, fonts/OFL assets,
  `NOTICES.Z`, package id/version and debug certificate all match the M10 report. The APK is
  valid v2-signed by `CN=Android Debug`; the manifest has no `debuggable` flag. No `lib/` import
  of a dev-only package was found.
- **Recorded full test run:** `/tmp/m10_full_test.log` ends with `623 passed, 2 skipped`
  (exit 0). The 2 skipped tests were the two Python cross-runtime database tests
  (`Python virtualenv not available`, log lines 407/410), **not** the 1500-question test; that
  test ran because `flutter/test/pdf_large/sample_1500.pdf` exists. The M10 report/log/release
  notes state the wrong reason. A targeted rerun of `test/data/database_migration_test.dart`
  with a temporary `.venv -> /tmp/m10venv` symlink passed 22/22; the symlink was removed.
- **Current checks:** `flutter analyze` clean; `dart format --output=none --set-exit-if-changed
  lib test integration_test tool` clean (168 files, 0 changed); Python reference suite reran
  `39 tests OK`.
- **Failed evidence:** PDFium third-party licence/notices are absent from the repo and both
  artifacts (`NOTICES.Z` has no PDFium Authors/Blanchon entry; grep count 0); Linux Xvfb
  screenshot is fully black (mean RGB 0,0,0, OpenGL unavailable), so real Linux GUI rendering
  is unverified; Android release is debug-signed only.
- **Not verified:** Windows/macOS/iOS builds and CI execution (no build dirs/artifacts, Swift
  openFolder channel uncompiled); physical Android/iOS devices/emulators (SAF picker, Back,
  lifecycle, clipboard, exports); real desktop fullscreen/dialogs/clipboard; populated Python
  data upgrade inside the built app and WAL fallback on FAT32/device; real UNEC corpus beyond
  one PDF; mobile export discoverability/share.
- **PDF export:** content/order/scores match Python in the rendered comparison, but page breaks
  and metadata differ and the exporter uses only NotoSans Regular/Bold (no symbol/emoji
  fallback). Comparison uses one synthetic session fixture.
- **Blocker register:** 13 entries (RB-01 to RB-13). Critical: PDFium third-party notices and
  licensing. High: Python DB upgrade/data preservation, real UNEC corpus, Android
  physical-device QA, Windows/macOS/iOS builds, Linux GUI rendering, Android release signing,
  Windows/macOS installers/signing/store metadata. Medium: PDF export compatibility, M10
  evidence accuracy, mobile export/data-folder UX, desktop fullscreen/clipboard/pickers, Linux
  bundle portability.

### Verdict

**Not release-ready.** No application-code regression was observed in the checks run, but the
Critical/High blockers above need evidence before release. See `RC1_AUDIT_REPORT.md` for the
status split (Verified / Partially verified / Not verified / Failed) and
`RELEASE_QA_CHECKLIST.md` for the manual QA cases to run on each platform/device.

## RC1 blocker resolution phase (2026-12-28)

Focused fix phase for the documented blockers. No new product feature was added; no test was
deleted or weakened; no user data was modified; no commit, push or publish was made. Full details,
per-blocker evidence and the remaining work are in `RC1_FIX_REPORT.md`; `RELEASE_BLOCKERS.md` has
the updated status table. The VM reset during the phase, clearing `/tmp` toolchains and old build
outputs; the local Ubuntu 24.04 sysroot, Android SDK/JDK and Flutter 3.50.4 were restored, and
both release artifacts were rebuilt from current source.

### Changes

- **RB-01 PDFium notices:** identified the exact distribution (`bblanchon/pdfium-binaries`
  `chromium/8125`, PDFium 158.0.8125.0, commitish `4bdb7acd...c9a6`). Copied all 21 upstream
  licence files plus the packaging MIT licence, unmodified, from the exact Linux/Android release
  archives into `flutter/third_party/pdfium/` with `manifest.json` (archive/file SHA-256),
  `README.md`, `VERSION.txt` and `args.gn.txt`. Copied them to
  `flutter/assets/licenses/pdfium/`, declared the asset directory in `pubspec.yaml`, added
  `flutter/tool/verify_pdfium_notices.py`, added a CI notice-verification step for every build
  target, and updated `flutter/THIRD_PARTY_NOTICES.md` with attribution/redistribution
  obligations.
- **RB-02/RB-09 Python data and test runner:** `pythonPath()` now uses
  `EXAM_TRAINER_PYTHON`/`PYTHON` and a `.venv` fallback, and fails instead of skipping when
  `EXAM_TRAINER_REQUIRE_PYTHON=1`. CI installs Python and requires it. Added an end-to-end test
  that seeds a real populated Python folder (PDFs, categories, settings, qstate/notes/bookmarks,
  exam/answers, snapshot), opens it with the production `AppDatabase.open` + `autoBackup` path,
  verifies all data and files, verifies one-time `before-flutter` and `auto` backups, and reads
  both database and backup back with Python. Fixed a WAL fallback bug: SQLite can return
  `delete` from `PRAGMA journal_mode=WAL` without throwing; the code now reads the returned mode
  and sets the warning/fallback correctly. Added a `unix-dotfile` VFS test that verifies DELETE
  fallback, the warning, writes and backup. Corrected the M10 report/release notes/log about the
  two skipped tests (they were the Python cross-runtime tests; the 1500-question test ran).
- **RB-07 PDF export fonts:** report exporter now loads bundled NotoSansSymbols2, NotoSansSymbols,
  NotoEmoji and NotoSansMath as `fontFallback`; added a test with `✔ ✘ ⚑ ★ ∑ √ ≤` in a note.
- **RB-08 Android signing:** exercised the existing `REQUIRE_RELEASE_SIGNING=1` path with a
  throwaway `/tmp` key (not in the repository) and added optional CI signing secret wiring. The
  rebuilt APK is validly signed by `CN=Exam Trainer RC1 Test Key` (SHA-256 `32750778...5182b`),
  not `Android Debug`; it is a test-signed artifact and must not be published.
- **RB-05 CI:** the build matrix now runs PDFium notice verification for Linux, Windows, macOS,
  iOS and Android; the test job requires Python and the cross-runtime tests. CI was not executed
  here. Manual test instructions and the real UNEC PDF sample plan are in `RC1_FIX_REPORT.md`.

### Verification

- `flutter test` (with `PYTHON=/usr/bin/python3`, `EXAM_TRAINER_REQUIRE_PYTHON=1`): **628 passed,
  0 skipped, exit 0** in 2:35 (`/tmp/rc1_full_test.log`). The targeted database test passed 23/23
  during development; report export tests passed 3/3.
- `flutter analyze`: `No issues found!`; `dart format --output=none --set-exit-if-changed lib test
  integration_test tool`: 168 files, 0 changed.
- Python reference suite (`/tmp/rc1venv`): `Ran 39 tests in 10.328s`, `OK`.
- `python3 tool/verify_pdfium_notices.py --all`: PASS for repository (21 licence files +
  packaging licence), Linux bundle and Android APK.
- **Linux release bundle rebuilt:** exit 0; 41 MB; launcher SHA-256
  `de954975...68bd4`; 22 notice files under `data/flutter_assets/assets/licenses/pdfium/`.
- **Android release APK rebuilt** with `REQUIRE_RELEASE_SIGNING=1` and a throwaway key: exit 0;
  86,018,161 bytes; SHA-256 `3be0409594658fc89a35c8440a88793ab34de5386403451fcdf4a8a3f08e0041`;
  package `com.examtrainer.examtrainer`, versionName 2.0.0, versionCode 1, minSdk 24,
  target/compileSdk 36, no `debuggable` flag; notices present in the APK (22 files, PDFium
  libraries in all three ABIs).
- **Linux GUI:** Xvfb was repaired (custom `xkbcomp` path fix) and `eglinfo` showed llvmpipe on
  X11, but the Flutter bundle still logged `Failed to create OpenGL context: No GL
  implementation`; the 1280x900 screenshot (`/tmp/rc1_linux_home.png`) is fully black (mean RGB
  0,0,0). No visual pass.
- **Build identifiers:** checked Android, Linux, iOS/macOS and Windows metadata; all consistent
  with version 2.0.0+1 / package `com.examtrainer.examtrainer`; no change needed.

### Final blocker status

- **Resolved:** RB-01 (engineering; external legal review still recommended), RB-09.
- **Partially resolved:** RB-02, RB-07, RB-08.
- **Unresolved:** RB-03, RB-04, RB-05, RB-06, RB-10, RB-11, RB-12, RB-13.

**Verdict:** still **not release-ready**. The Critical notice/licence gap and the M10 evidence
record are resolved; platform builds/device/GUI/real-corpus and production signing verification
remain for the final release audit.

## RC1 final verification phase (2026-12-28)

Final verification phase for the RC1 blockers. No product feature was added or redesigned; no
existing test was weakened or removed; no user data was modified; no commit, push or publish
was made. Full per-blocker evidence, commands, logs and remaining owner actions are in
`RC1_FINAL_VERIFICATION_REPORT.md`. The Android test package is in `RC1_ANDROID_QA/` with
step-by-step cases in `ANDROID_MANUAL_QA.md`.

### Changes

- Added a report-export regression test in `flutter/test/services/m10_report_export_test.dart`
  for image questions, wrong/unanswered filtering, question order, embedded images and
  Azerbaijani/symbol/emoji/math notes. It checks the embedded `NotoSansSymbols2` (or
  `NotoSansSymbols`), `NotoEmoji-Regular` and `NotoSansMath-Regular` fonts and extracts the text.
- Added `flutter/tool/audit_real_pdf_coverage.py` to quantify real-PDF baseline coverage against
  the required parser categories.
- Added `flutter/tool/verify_platform_artifacts.py` to verify app/bundle layout, native PDFium,
  PDFium gate and sqlite3 libraries, Flutter frameworks on Apple bundles, Android ABIs and the
  bundled notices.
- Updated `.github/workflows/flutter.yml`: installed Python in build jobs, added the artifact
  verification step for all five targets, added `apksigner` certificate verification for
  Android (fails if release secrets are set but the APK uses `CN=Android Debug`; otherwise marks
  the APK test-only), and made notice commands consistent. CI was **not executed** here.
- Added `RC1_FINAL_VERIFICATION_REPORT.md`, `ANDROID_MANUAL_QA.md` and `RC1_ANDROID_QA/` (fresh
  internal test-signed APK plus `SHA256SUMS.txt`).
- Updated `RELEASE_BLOCKERS.md`, `RELEASE_QA_CHECKLIST.md`, `flutter/README.md` (stale
  "PDF export has no symbol/emoji fallback" note, Linux runtime requirements, signing secrets,
  verification status) and the top-level `README.md` status block.

### Verification

- **Full Flutter suite** (`PYTHON=/usr/bin/python3 EXAM_TRAINER_REQUIRE_PYTHON=1 flutter test`):
  **629 passed, 0 skipped, exit 0** (`rc1_verification_logs/flutter_test_full.log`).
- **Database tests:** `flutter test test/data/database_migration_test.dart` **24 passed**
  (`format_analyze_db.log`). The real Python-populated folder `/tmp/rc1_gui_pop` was opened in
  the built Linux GUI: `backups/` got `before-flutter` and `auto` backups; Python readback showed
  WAL, all rows/notes preserved and unchanged source PDF hash. The seeded Q2 answer flag
  inconsistency (`chosen=0, correct=True`) is a seed artifact, documented in the report.
- **Python reference suite:** 39 tests OK (`python_tests.log`).
- **Format / analyze:** `dart format --output=none --set-exit-if-changed lib test
  integration_test tool` 168 files, 0 changed; `flutter analyze` no issues.
- **Export tests:** `flutter test test/services/m10_report_export_test.dart` 4/4 passed. The new
  export test and rendered `flutter_images_wrong_emoji.pdf` page 1 show Azerbaijani, symbol,
  math and emoji notes, image/formula placeholders, and filtered questions in order. Fixture
  session comparison: Flutter and Python each produce 4 A4 pages with matching content, score
  and order; Python is raster (513,198 bytes) and Flutter is vector (27,151 bytes) with different
  metadata/page breaks. No pixel parity is claimed. Artifacts in `rc1_verification_logs/exports/`.
- **Linux build + GUI:** `flutter build linux --release` exit 0; bundle/native libraries/notices
  PASS. Real GUI rendered under dummy Xorg + software GL + Openbox. Observed first-run Help,
  empty/populated Home, History, Results review with real PDF content, F11/Escape under Openbox
  and real X clipboard (`1,2` and summary text). Screenshots in
  `rc1_verification_logs/screenshots/`. Native GTK picker still crashes in the stripped test
  sysroot due gdk-pixbuf `Unrecognized image file format`; this is an environment limitation.
- **Android build + package:** `flutter build apk --release` exit 0 with
  `REQUIRE_RELEASE_SIGNING=1` and the throwaway `/tmp` test key. APK 86,018,161 bytes, SHA-256
  `3be0409594658fc89a35c8440a88793ab34de5386403451fcdf4a8a3f08e0041`, package
  `com.examtrainer.examtrainer` version 2.0.0 (1), minSdk 24, target/compileSdk 36, ABIs
  `arm64-v8a`/`armeabi-v7a`/`x86_64`, PDFium/gate/sqlite libraries and 22 notices present.
  `apksigner`: `CN=Exam Trainer RC1 Test Key, O=Exam Trainer`, certificate SHA-256
  `327507781217d7b6ee557ab9b62a083621ea502170887a480dff838e50d5182b` - not Android Debug, not
  production. No device or emulator was available; nothing was installed.
- **CI:** `.github/workflows/flutter.yml` parsed with PyYAML; Linux and Android local artifact
  verification PASS. Windows x64, macOS and iOS commands `flutter build windows --release`,
  `flutter build macos --release` and `flutter build ios --release --no-codesign` were attempted
  locally on this Linux host and failed before building: Windows exit 1 (`"build windows" only
  supported on Windows hosts.`), macOS and iOS exit 64 (`Could not find an option named
  "--release"`; targets unavailable here). No artifact was produced; workflow cannot be
  dispatched without push. Logs: `rc1_verification_logs/unsupported_platform_builds.log`.
  Workflow configuration is not claimed as build verification.
- **PDF corpus audit:** `real_pdf_coverage_audit.txt`. Baseline has 166 pages / 700 questions /
  5,555 items / 1,081 images; 2,280 lines with Azerbaijani characters; 3,499 symbol/bullet
  lines; question numbers 1..700 with no gaps/duplicates; 4/5 options only; two fonts
  (TimesNewRomanPSMT subset and Times-Bold); 8/10 pt line heights; all pages 595x842 pt,
  rotation 0, same MediaBox/CropBox; page 166 has zero text lines and one image. Missing
  categories: multi-column, other producers/fonts/sizes, rotated/cropped pages, unusual
  numbering, encrypted/damaged pages, truly empty/blank pages, and real >300-page/>1500-question
  samples. At least 9 additional real UNEC PDFs are required; exact requirements are in
  `RC1_FINAL_VERIFICATION_REPORT.md` section 4.

### Final blocker status

- **Resolved:** RB-01 (engineering; external legal review recommended), RB-06, RB-09.
- **Partially Resolved:** RB-02, RB-07, RB-12, RB-13.
- **Requires Owner Action:** RB-03, RB-04, RB-08, RB-10, RB-11.
- **Blocked by Environment:** RB-05.

**Verdict:** RC1 is **ready for owner-led manual testing** on Linux desktop (built bundle) and
Android (internal test-signed APK with `ANDROID_MANUAL_QA.md`). It is **not release-ready**:
Windows/macOS/iOS CI builds, physical-device runs, real UNEC corpus samples, production signing
and distribution/store metadata remain open.
