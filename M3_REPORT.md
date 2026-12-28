# M3 Report - Services and Database

Date: 2026-12-24
Scope: M3 from `FLUTTER_MIGRATION_PLAN.md`; behavior reference: Python application and
`FEATURE_INVENTORY.md`. No UI screens were added in this milestone.

## Summary

M3 implements the Flutter data and service layer on top of the existing PDF/parser work:

1. SQLite schema and Drift integration with the exact Python `SCHEMA_V1` schema.
2. Schema version handling, legacy/unversioned database opening, newer-version rejection,
   backups, backup pruning, auto backup, before-flutter backup and clear-history backup.
3. Repository interfaces and DAOs for settings, categories, PDFs, qstate, exams/answers and
   session snapshots.
4. PDF Library service: prepare (sync and isolate), register, reopen/completeOpen, relink,
   duplicate detection, metadata updates, question reconciliation, bank LRU cache and report text.
5. ExamConfig and Session engine: all modes, timing, feedback, dynamic modes, state save/restore,
   history review and retry config, plus a `SessionService` persistence helper.
6. Revision pool service: counts, per-PDF counts, questions, pools, config creation, clear mistake.
7. Statistics and export services: overview/recent/daily/per-PDF, history CSV, statistics CSV,
   question-bank JSON, clipboard text, PDF report.
8. Settings service and one-time legacy v1 settings importer. `AppState` can persist theme/font
   size through the service, and `main.dart` opens the database and imports legacy settings with
   a defaults fallback. No screen widgets were changed.

All M3 tests and all existing M0-M2 tests pass. The Python reference code was not modified.

## Files added or changed

### Core and data

- `flutter/lib/core/python_json.dart`: Python-compatible compact and pretty JSON encoding.
- `flutter/lib/core/result.dart`: added `DatabaseError` and `ValueError` (existing `PdfLoadError`
  and `CancelledError` kept).
- `flutter/lib/core/config.dart`: already had `AppConfig`, `resolveDataDir`, `legacyConfigPath`
  and `AppPaths` from the earlier M3 work.
- `flutter/lib/data/database.dart` and generated `flutter/lib/data/database.g.dart`:
  - Drift `AppDatabase` with table classes for `settings`, `categories`, `pdfs`, `qstate`,
    `exams`, `exam_answers`, `session_state`.
  - Exact DDL statements copied from Python `SCHEMA_V1` (with `IF NOT EXISTS`, which SQLite strips
    in `sqlite_master`), so a Dart-created database has the same stored schema as Python.
  - `schemaVersion = 1`; `onCreate` applies v1; `onUpgrade` rejects databases newer than this
    build with the exact message:
    `This data was written by a newer version of Exam Trainer. Please update the program.`
    and includes the pre-upgrade backup step for future versions.
  - `AppDatabase.open`: sets `PRAGMA foreign_keys=ON`, `busy_timeout=15000`, tries `WAL` and falls
    back to `DELETE` with a warning; wraps open failures as
    `DatabaseError('The database file could not be opened: ...')`.
  - Backup helpers: `backup` (`VACUUM INTO`, timestamped name, keep newest 15),
    `autoBackup` (one per day if exams/qstate exist), `maybeBackupBeforeFlutter` (one-time tag
    for populated databases), `clearHistory` backup in `ExamsDao`.
- `flutter/lib/data/models/db_models.dart`: row classes and mapping helpers.
- `flutter/lib/data/models/open_data.dart`: `OpenData` with JSON form and `questionFps`.
- `flutter/lib/data/models/exam_models.dart`: `ExamConfig`, `Session`, `SessionSummary`,
  `retryConfig`, mode metadata, `buildPool`.
- `flutter/lib/data/repositories.dart`: repository interfaces.
- `flutter/lib/data/daos/`:
  - `settings_dao.dart`
  - `categories_dao.dart`
  - `pdf_dao.dart`
  - `qstate_dao.dart`
  - `exams_dao.dart`
  - `snapshot_dao.dart`

### Services

- `flutter/lib/services/library_worker.dart`: sync `prepareOpenData` and `fileMtimeSeconds`.
- `flutter/lib/services/library_service.dart`: `LibraryService`, `ReconcileReport`,
  `describeReport`.
- `flutter/lib/services/task_service.dart`: `Task`, `TaskProgress`, `TaskHandle`, `TaskService`
  (async `run`, worker isolate `runIsolate`, `prepareInIsolate`, progress throttling, cancel,
  error decoding).
- `flutter/lib/services/session_service.dart`: session snapshot save/restore/clear,
  `saveFinished`, `loadHistorySession`, delete/clear history wrappers.
- `flutter/lib/services/revision_service.dart`: `RevisionService`, `revisionSources`.
- `flutter/lib/services/stats_service.dart`: `StatsService`.
- `flutter/lib/services/settings_service.dart`: `SettingsService`.
- `flutter/lib/services/legacy_settings_importer.dart`: `importLegacySettings`,
  `LegacyImportResult`.
- `flutter/lib/services/platform_service.dart`: `PlatformService.openFolder`.
- `flutter/lib/services/export/csv_exporter.dart`: `CsvExporter`.
- `flutter/lib/services/export/json_exporter.dart`: `exportBankJson`, `bankJsonData`,
  `pythonJsonPretty`.
- `flutter/lib/services/export/clipboard_text.dart`: `numbersText`, `resultsText`.
- `flutter/lib/services/export/report_pdf_exporter.dart`: `ReportPdfExporter` and
  `encodePngRgba`.

### Integration and tooling

- `flutter/lib/app/app_state.dart`: optional `SettingsService`; theme and font size changes are
  persisted; `AppState.fromSettings` factory added. Existing constructor usage and tests still
  work.
- `flutter/lib/main.dart`: opens the database and settings, imports legacy settings, runs the
  daily backup and falls back to default `AppState` on failure. No screens changed.
- `flutter/lib/pdf/pdfium_engine.dart`: added `pageCountFile` used by the PDF report exporter.
- `flutter/pubspec.yaml`: added `pdf: ^3.14.0` (no other new dependency).
- `flutter/tool/m3/make_reference_data.py`: generates all M3 fixtures from the unmodified Python
  reference.

### Fixtures

- `flutter/test/fixtures/db/legacy_v1.db`: a populated database written by the unmodified Python
  `Database` class using `database.py`, with settings (including an unknown key and an invalid
  JSON row), categories, active/removed PDFs, qstate flags/notes/stale row, four exams with
  answers, and a session snapshot.
- `flutter/test/fixtures/db/legacy_v1_expected.json`: dump of `sqlite_master`, `user_version` and
  all rows.
- `flutter/test/fixtures/db/legacy_unversioned.db`: the same data with `user_version=0`.
- `flutter/test/fixtures/settings/legacy_v1.json`: legacy v1 settings file.
- `flutter/test/fixtures/export/history.csv` and `stats.csv`: Python `export.py` output.
- `flutter/test/fixtures/export/stats_expected.json`: Python `exam_stats.py` output with the test
  day fixed to 2026-12-24.
- `flutter/test/fixtures/export/bank.json`: Python `export_bank_json` output for `sample_40`
  with qstates from the fixture database and fixed time.
- `flutter/test/fixtures/export/session_results.json` and `results_text.txt`: Python
  `Session`/`export` reference for a sequential session.

### Tests added

- `flutter/test/m3_test_utils.dart`
- `flutter/test/data/database_migration_test.dart` (22 tests)
- `flutter/test/data/session_test.dart` (12 tests)
- `flutter/test/services/library_service_test.dart` (16 tests)
- `flutter/test/services/session_persistence_revision_stats_test.dart` (13 tests)
- `flutter/test/services/exports_settings_task_test.dart` (23 tests)

Total new M3 tests: 86.

## Verification results

Environment: Linux x64 VM; Flutter 3.50.4; Dart 3.14.4; project folder `flutter/`.

Commands run:

- `flutter test` -> **208 tests passed** (122 existing M0-M2 tests + 86 new M3 tests).
- `flutter analyze` -> **No issues found**.
- `dart format --output=none --set-exit-if-changed lib test tool` -> clean (0 changed after
  formatting).
- `../.venv/bin/python flutter/tool/m3/make_reference_data.py` -> fixtures generated from the
  unmodified Python reference.

### Database schema and migration checks

- Fresh Dart database schema (`sqlite_master` rows, including indexes and `sqlite_sequence`)
  matches `legacy_v1_expected.json` created by Python exactly.
- Opening `legacy_v1.db` preserves `user_version=1`, schema, all table rows, unknown setting keys
  and the invalid JSON settings row.
- Opening `legacy_unversioned.db` (`user_version=0` with tables already present) keeps all data
  and sets `user_version=1`.
- Opening a database with `user_version=2` fails with the exact Python newer-version message and
  leaves the file version at 2.
- An extra legacy table and row survive Dart opening, writes and a backup.
- Unknown legacy setting `custom_flag` and invalid JSON row `broken` remain in the file; invalid
  JSON is ignored by readers like Python.

### Backup and restore checks

- A one-time `before-flutter` backup is created for a populated legacy database, is not duplicated
  on the next open, and the backup preserves `user_version` and data.
- An empty fresh database gets neither a before-flutter nor an auto backup.
- `autoBackup` creates one `auto` backup per day only when data exists.
- Backup pruning keeps the newest 15 by file time; names and timestamps match Python.
- A `VACUUM INTO` backup opens with the expected tables and `user_version=1`.
- A Dart-created backup was opened by the unmodified Python `Database` class and read
  successfully (settings, PDF row); Python-written settings/qstate changes were read back by
  Dart.

### Library, session, revision, statistics and export checks

- Library: prepare hashes/parses with Python progress texts, skips hashing for matching
  size+mtime, and reports the exact missing/non-PDF/no-question errors. Register returns exact
  messages for new, existing, updated, restored, relinked and duplicate cases. Complete open and
  relink update metadata and reconcile qstate moves/stale/restored. Bank cache keeps max 3 banks
  in LRU order and closes evicted banks; `cachedBank` forgets modified/moved records.
- Worker isolate: `prepareInIsolate` returns parsed `OpenData`, reports progress, propagates
  `PdfLoadError`, and cancellation stops callbacks; `TaskService.runIsolate` progress/result,
  cancellation idempotence and worker errors were tested with `slowProgress` and unknown-op cases.
- Session: sequential session output matches the Python `session_results.json` reference for
  ids, order, answers, flags, summary values (except elapsed microseconds), results, answer
  records, wrong ids, result text and exam record config JSON. Python snapshot state restores into
  `Session`; state roundtrip, pruning, history review (`fromRecord`), retry config, modes, timing,
  feedback locking, endless/survival dynamic finalize and pool parsing were tested.
- Session persistence: `SessionService.saveFinished` saves exam + answers atomically, records
  qstate transitions, clears `session_state`, and a history session reloads for review.
- Revision: counts, counts-by-PDF, union ordering (`times_wrong DESC, qnum`), pools, config
  source/label and `clearMistake` match the fixture data and Python rules.
- Statistics: `overview`, `overview(days)`, `perPdf`, `daily` and `recentExams` match
  `stats_expected.json` (values and structure) for the fixture database at the fixed test day.
- CSV: `history.csv` and `stats.csv` bytes (including UTF-8 BOM and CRLF) match the Python
  reference exactly.
- Bank JSON: exported `bank.json` bytes match the Python reference exactly, including qstate
  `user` objects, fixed export time and Unicode output; no temp file remains after atomic write.
- Clipboard: `resultsText` and `numbersText` match the Python reference text.
- PDF report: generated PDFs open and contain the expected sections, headers, score, counts,
  selection notices, per-question headings, tags, notes, footer and page count. Filters (`wrong`,
  `marked`), empty selection, cancellation, Azerbaijani glyphs (ə/Ə/İ/Ş etc.), and a PDF with
  pictures were tested. PNG encoding produces valid RGBA PNG chunks.

### Settings checks

- Defaults match `AppConfig.defaultSettings` exactly on a fresh database.
- Legacy settings merge stored values over defaults and preserve unknown keys and broken JSON
  rows.
- Legacy v1 file import produces the Python mapping (`theme=dark`, `default_count=25`,
  `default_shuffle=true`, `last_range='1,5-10'`, `seen_help=false`,
  `default_mode='practice'`, `legacy_imported=true`, legacy file path), imports once, leaves the
  legacy file untouched, and imports unknown keys nowhere. Missing/invalid/non-object files still
  set `legacy_imported=true`; invalid conversions skip just that field; Python truthiness and
  `int('12.0')` failure semantics were tested.
- `SettingsService.set` writes Python-compatible JSON bytes; typed getters sanitise bad types and
  clamp font size 9..20.
- `AppState.fromSettings` loads theme/font size and persists changes.

## Known discrepancies from the Python reference

1. **PDF report rendering is not pixel-identical.** Python draws a 1240x1754 px raster with
   Pillow and system fonts; Flutter uses the `pdf` package to produce a vector A4 document with
   bundled Noto Sans Regular/Bold and the same layout, colours, sections, option boxes, tags,
   notes and footer. Page count, text content, filters, colours and Azerbaijani glyph extraction
   were tested; a visual/pixel comparison was not done. Symbol fallback for `√`/`⏳` in question
   text is still the M0 limitation (Noto Sans lacks those glyphs).
2. **Backups use `VACUUM INTO` instead of `sqlite3.Connection.backup`.** Both produce a valid
   SQLite copy preserving `user_version` and data; cross-opening was verified. Concurrent
   two-instance use was not tested.
3. **Migration framework currently has only schema v1.** Python has only `MIGRATIONS = [(1, ...)]`.
   The unversioned legacy database path, newer-version rejection and pre-upgrade backup hook are
   implemented/tested; a real v1 -> v2 upgrade cannot be exercised until a future schema version
   exists.
4. **WAL fallback path is code only.** The normal `WAL` path is verified on Linux x64; forcing
   WAL to fail (for example on a filesystem without shared memory) and verifying the `DELETE`
   fallback was not possible here.
5. **`DatabaseError` wrapping for open errors** uses the Python text prefix
   (`The database file could not be opened: ...`); the underlying SQLite error text comes from
   the Dart sqlite3 library and may differ in wording from Python's sqlite3 error text for
   damaged files. The newer-version message is exact and tested.
6. **AppState persistence is fire-and-forget** (unawaited writes), and `main.dart` silently falls
   back to default settings if opening/import fails. Error dialogs belong to the UI milestone.
7. **PDF text extraction of report output** (PDFium) drops zero-width synthetic spaces, so report
   content tests normalise spaces out. The rendered PDF itself displays spaces normally.
8. **PlatformService** only opens the data folder. macOS/Linux commands and Windows startfile
   callback were tested with injected launchers; real Windows `explorer.exe` execution and mobile
   support were not exercised.

## Unverified items

- Platform builds (`flutter build linux/windows/macos/ios/android`) and real-device runs. Only
  Linux x64 tests were run on this VM.
- Real Windows/macOS/Android/iOS SQLite behavior, WAL availability and backup behavior.
- Visual inspection of the generated PDF report and pixel comparison with the Python raster
  report.
- Concurrent use of the same database by the Python and Flutter apps (one-app-at-a-time rule is
  still required).
- Full app startup with the new `main.dart` database bootstrap in a built desktop/mobile app
  (unit-level service and `AppState` integration tests pass; no platform build was run).
- Non-ASCII/legacy settings values beyond the tested cases (for example nested containers in the
  legacy `range` field) use a best-effort Python `str()` rendering.

## Not done / next

- No UI screens were implemented in M3. Wiring the existing shell screens to the M3 services is
  the next milestone.
- No commit or push was made.
