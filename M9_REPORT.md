# M9 Report - Statistics + Settings + Help

Date: 2026-12-27
Scope: M9 from `FLUTTER_MIGRATION_PLAN.md`; behavior reference: the Python application
(`ui/stats_screen.py`, `ui/charts.py`, `ui/settings_screen.py`, `ui/help_window.py`,
`ui/app.py`, `exam_stats.py`, `config.py`, `database.py`, `export.py`,
`tests/test_core.py`, `tests/test_ui_smoke.py`), `FEATURE_INVENTORY.md` and
`RESPONSIVE_UI_SPEC.md`. The Python reference sources were not modified. No functionality
beyond the original Python features was added.

## Implemented functionality

1. **Statistics** (`flutter/lib/ui/screens/stats_screen.dart` replacing the placeholder,
   `flutter/lib/controllers/stats_controller.dart`).
   - Uses persisted exam history through the existing `StatsService` (the port of
     `exam_stats.py`); no sample or hard-coded data.
   - Loads overall overview, last 7 days, last 30 days, latest 20 exams (oldest to newest for
     the line chart), per-PDF rows and the 30-day daily series.
   - Six tiles: Exams completed, Questions answered, Overall accuracy, Average score,
     Highest score, Total study time (responsive 2 / 3 / 6 columns).
   - Last 7 days / Last 30 days cards with Python's exact summary line
     `N exams   ·   N questions   ·   accuracy X%   ·   avg score Y%`, or
     `No exams in this period.`.
   - Latest-score line chart (0–100 %, unit `%`) and daily-answered bar chart with the
     Python 30 days / 7 days switch (starts at 30 days, refetches the daily query on switch,
     reuses `AppChart`).
   - Per-PDF `AdaptiveTable` on desktop and cards on phones, including PDFs removed from the
     library (stored `pdf_name`), Python columns and `fmtPct` / `fmtDuration` formatting.
   - Empty state: `No statistics yet`, `Finish your first exam and the numbers appear here.`,
     `Start an exam` → New exam (Setup).
   - Export statistics (CSV)… through the existing save picker and
     `CsvExporter.exportStatsCsv`: fresh statistics are recomputed at export time, the save
     dialog uses title `Export statistics`, type `CSV (Excel)` and a suggested
     `exam-statistics-YYYYMMDD-HHMM.csv`; success toast `Saved <basename>`; write failures use
     the Python `Export` error dialog; cancel writes nothing. Works without a picker on
     platforms that do not provide one.
   - Loading, error and database-exception states keep the empty state and show the error with
     `Try again` instead of crashing.
2. **Settings** (`flutter/lib/ui/screens/settings_screen.dart`,
   `flutter/lib/controllers/settings_controller.dart`).
   - Appearance: Light / Dark choice chips (app theme changes immediately and the choice is
     persisted), font size − / + within the Python 9–20 range, current `<n> pt` label, bounds
     disable the corresponding button, hint `(Ctrl + / Ctrl − works everywhere)`.
   - Exams: the four Python checkboxes with their exact labels — start exams in fullscreen,
     ask before finishing with unanswered questions, autosave the running exam, shuffle
     variants by default. Each change is written to `settings` immediately.
   - Default mode dropdown from `exam_engine.MODE_ORDER` / Python labels; default number of
     questions field accepts whole numbers 1–9999, commits on focus loss and Enter/Done,
     reverts invalid input to the stored value, and rejects invalid stored values safely.
   - Your data: `Stored in: <path>`, Python explanation, Back up now (`Backup saved:
     <basename>` / `Backup failed: …` status), Open data folder (platform helper; failure
     shows the Python `Data folder` info dialog with path and error), Clear exam history…
     with Python's two Yes/No confirmations (first `Delete ALL saved exams …`, second
     `Are you really sure? …`), `before-clear-history` backup first, clear success/error
     status. Clear removes exams/answers only; notes, bookmarks and mistake lists stay.
   - Invalid stored values (`theme`, `font_size`, `default_mode`, `default_count`, boolean
     forms, `last_pdf_id`, `last_range`) are sanitised by the existing settings layer and the
     screen shows safe defaults without crashing.
   - Legacy v1 settings import remains the existing `LegacySettingsImporter`; its mapped
     values drive a reopened app and `SettingsController` (verified with
     `test/fixtures/settings/legacy_v1.json`).
3. **Settings affect application behaviour** (verified end-to-end in tests):
   - `default_mode`, `default_count`, `default_shuffle` flow into `SetupController`.
   - `confirm_finish=false` removes the unanswered-question confirmation in `ExamController`
     (`needsFinishConfirm`).
   - `fullscreen_exams=true` enters fullscreen automatically (`auto: true`) when an exam
     starts; false does not.
   - `autosave_sessions=false` writes no startup snapshot, true writes one.
   - `seen_help` controls the first-run guide; theme/font changes rebuild the live app.
4. **Help and startup** (`flutter/lib/ui/dialogs/help_dialog.dart`,
   `flutter/lib/ui/dialogs/help_content.dart` unchanged, `flutter/lib/app/app.dart`,
   `flutter/lib/main.dart`).
   - Help contains the original Python `STEPS`, `KEYS` sections/rows and `TIPS` (Azerbaijani /
     original English text, formatting preserved), tabs Getting started / Keyboard & mouse /
     Tips, and a `Got it` button added to the existing dialog actions. F1 and the header/menu
     entries open it; single instance; Esc closes; full-screen on phones; each tab scrolls
     with its own `ScrollController` (fixed the shared-PrimaryScrollController conflict found
     by the mobile help test).
   - First-run help opens 500 ms after startup when `seen_help` is false and `seen_help` is
     written before the timer fires; later launches do not show it.
   - Legacy v1 PDF auto-import: `main.dart` passes the imported legacy file path; if the file
     exists the app imports it 900 ms after startup and shows the existing import outcome; a
     missing file is ignored silently; a failed import does not break startup.
5. **Strings** (`flutter/lib/ui/strings.dart`): all M9 titles, labels, summaries, empty/error
   states, dialog texts, statuses and toasts copied from the Python sources.

## Files created and modified

Created:

- `flutter/lib/controllers/stats_controller.dart`
- `flutter/lib/controllers/settings_controller.dart`
- `flutter/test/m9_test_utils.dart`
- `flutter/test/services/m9_python_parity_test.dart`
- `flutter/test/controllers/m9_controllers_test.dart`
- `flutter/test/ui/m9_stats_test.dart`
- `flutter/test/ui/m9_settings_test.dart`
- `flutter/test/ui/m9_help_test.dart`
- `flutter/test/ui/m9_responsive_test.dart`
- `flutter/test/ui/m9_golden_test.dart`
- `flutter/test/ui/goldens/m9_stats_desktop_light.png`
- `flutter/test/ui/goldens/m9_stats_phone_dark.png`
- `flutter/test/ui/goldens/m9_settings_desktop_light.png`
- `flutter/test/ui/goldens/m9_settings_phone_dark.png`
- `flutter/tool/m9/make_m9_reference.py`
- `flutter/test/fixtures/m9/m9_reference.json`
- `M9_REPORT.md`

Modified:

- `flutter/lib/ui/screens/stats_screen.dart` (placeholder replaced with the full screen)
- `flutter/lib/ui/screens/settings_screen.dart` (completed, ListTile-in-Material fix for
  CheckboxListTile ink assertion)
- `flutter/lib/ui/dialogs/help_dialog.dart` (`Got it` action; per-tab scroll controller +
  keep-alive fix)
- `flutter/lib/ui/strings.dart` (M9 strings)
- `flutter/lib/app/app_state.dart` (injectable `PlatformService`)
- `flutter/lib/app/app.dart` (first-run help timer, legacy PDF auto-import, `legacyFilePath`)
- `flutter/lib/main.dart` (passes the legacy file path)
- `flutter/test/m5_test_utils.dart` (`seen_help` true default for older UI tests, optional
  `platformService`, `statsToday` and deterministic `rootDir`)
- `flutter/test/m8_test_utils.dart` (optional `legacyFilePath` in `pumpM8`)
- `FLUTTER_MIGRATION_LOG.md` (M9 section)

No commit or push was made. Pre-existing modifications outside `flutter/` and docs remain
untouched.

## Tests and verification

New M9 tests: **39** (parity 4, controllers 11, Statistics UI 5, Settings UI 6, Help UI 6,
responsive 3, goldens 4).

- `test/services/m9_python_parity_test.dart`
  - Help title, tab labels, `Got it`, all 7 steps, all 4 key sections and rows, all 6 tips
    equal the Python `ui.help_window` constants.
  - Settings title/subtitle, all `config.DEFAULT_SETTINGS` values, font range (9, 20) and
    mode order/labels equal Python `config` / `exam_engine`.
  - Statistics title/subtitle and `fmtDuration`, `fmtClock`, `fmtPct` cases equal Python
    `exam_stats` helpers.
  - On the Python-created `legacy_v1.db` fixture at fixed today 2026-12-24, `StatsController`
    overview, last7, last30, recent, per_pdf and daily equal `stats_expected.json`; the daily
    7-day switch equals the last 7 Python daily rows; `exportCsv` bytes equal
    `test/fixtures/export/stats.csv` (UTF-8 BOM, CRLF, Python headers).
- `test/controllers/m9_controllers_test.dart` — Statistics empty/30-day fill, no-service and
  database-error paths, seeded totals and 7/30 switching; Settings defaults, persistence,
  invalid input/mode, 1 and 9999 boundaries, invalid stored values, legacy v1 import applied
  to a reopened app, backup success/failure, open-folder success/failure, clear history with
  backup and qstate retention, and all behaviour effects (Setup defaults, confirm finish,
  fullscreen auto, autosave snapshot).
- `test/ui/m9_stats_test.dart` — empty state and `Start an exam` → Setup; seeded populated
  tiles/period summaries/line chart/daily bar chart/30↔7 switch/per-PDF table including a
  removed PDF; old exams showing `No exams in this period.`; CSV export success (picker args,
  BOM, headers/sections, toast), cancel, and write-failure dialog.
- `test/ui/m9_settings_test.dart` — sections/values/controls, live theme/font changes and
  persistence across restart, font bounds disabled states, checkbox/mode/count persistence,
  focus-loss and Done validation, invalid stored values, backup status/file, open folder
  success and `Data folder` error dialog, both clear-history cancels, confirmed clear with
  backup and notes/bookmarks kept.
- `test/ui/m9_help_test.dart` — first-run help timing/`seen_help`/once only; all three tabs
  with all Python content and `Got it`; F1 single instance and Esc; 320 px / 2x dark phone
  help through the overflow menu; legacy PDF auto-import after 900 ms (40 questions, source
  file unchanged); missing legacy file ignored.
- `test/ui/m9_responsive_test.dart` — Stats and Settings at 320×568, 390×844, 568×320,
  600×900, 840×900, 1280×900, text scales 1.0/1.5/2.0, light and dark, scrolling to the end,
  no overflow/exceptions, primary button touch targets (48 dp, desktop 40 dp), Tab focus
  traversal on both screens, landscape phone render.
- `test/ui/m9_golden_test.dart` — Statistics desktop light (1280×900), Statistics phone dark
  (390×844), Settings desktop light (1280×900), Settings phone dark (390×844). Goldens were
  opened and inspected visually; Settings uses a fixed temp root so the displayed data path
  is stable across runs. Golden fonts lack some symbol glyphs (`✔`, `✘`, `⚑`, etc.), as noted
  in M7/M8; M9 screens use no such symbols in visible labels.

Commands run (from `flutter/`):

- `flutter analyze`: **No issues found** (0 issues).
- `dart format --output=none --set-exit-if-changed lib test tool`: **passes** (0 changed).
- `flutter test`: **611 tests passed, 2 skipped**, exit 0 (the 2 skips are the existing
  large-bank performance tests whose generated 1500-page fixture is absent). The previous
  M0–M8 suites (including `app_shell_test`, `m4_dialogs_test`, `m4_shell_test`,
  `m3`/`m5`–`m8` tests) all pass; M5–M8 test helpers only gained optional parameters and a
  `seen_help` default so the new first-run dialog does not disrupt older UI tests.

## Python parity verification

- `flutter/tool/m9/make_m9_reference.py` imports the unmodified Python modules (Tk/PIL are
  stubbed only for import) and writes `flutter/test/fixtures/m9/m9_reference.json` with the
  Help constants, settings defaults/range/mode labels and formatter cases. The fixture is kept
  out of `test/fixtures/reference/` so the PDF parity test does not treat it as a PDF fixture.
- Statistics calculation parity uses the existing unmodified Python reference
  `test/fixtures/export/stats_expected.json` and `stats.csv` generated by
  `tool/m3/make_reference_data.py` from `legacy_v1.db`; Flutter's controller output and CSV
  bytes match exactly.
- Settings defaults/mapping and legacy migration use the existing Python-generated
  `legacy_v1.db` and `test/fixtures/settings/legacy_v1.json`; default count validation 1–9999,
  mode validation, boolean coercion and sanitising follow `SettingsService` (ported in M3).
- Deliberate platform differences: Flutter uses `file_selector`/platform save picker and
  `PlatformService.openFolder` (`xdg-open`/`open`/`explorer`) instead of Tk dialogs and
  `os.startfile`; charts are drawn by the shared Flutter `AppChart` rather than Tk Canvas, with
  the same labels, units, 0–100 score axis, 30/7 data and summaries; screens use shared
  adaptive cards/tables instead of Tk widgets; database/backup failures show the Python
  messages instead of raising.

## Known limitations and unverified behavior

- **Physical devices not used.** Everything was verified in widget/unit/golden tests at
  simulated phone, tablet and desktop sizes. Real-device touch, scrolling, keyboard focus,
  fullscreen, Android back and iOS lifecycle remain a manual M10 pass.
- **Platform integrations.** Real save picker for CSV export and real opening of the data
  folder (`xdg-open`, macOS `open`, Windows explorer/`startfile`) were not exercised on
  physical or exact platform desktop environments; tests inject a fake save picker and a fake
  process runner. Backup/clear operations were exercised against real SQLite files and temp
  directories.
- **First-run and legacy startup timers.** Timing (500 ms / 900 ms) is tested with widget
  clocks and the real import service; real startup on devices with large PDFs or slow storage
  was not measured. A legacy PDF that fails to parse is silently ignored at startup (the
  exception is caught by design) and can still be added manually; this failure path is not
  separately simulated with a corrupt PDF in a startup test.
- **Charts.** Chart data, labels, axes, semantics summaries and empty behavior are tested;
  pixel-level comparison with the Python Tk chart drawing was not performed (Flutter uses
  `AppChart`, matching the existing M4 widget design, not a pixel copy of Tk).
- **Golden fonts.** Bundled NotoSans test fonts lack some symbol glyphs (`✔`, `✘`, `⚑`, `✓`,
  `★`, `🔥`); platform fallback supplies them in the app. M9 goldens were inspected but were
  not checked for every symbol glyph on devices.
- **Carry-forward open QA items** from M0–M8 remain visible in `FLUTTER_MIGRATION_LOG.md`:
  real v1 → v2 database migration/backup recovery verification, pixel-level comparison of PDF
  reports with the Python Pillow output, platform-specific PDFium builds/device testing,
  physical-device pickers/clipboard/viewer, and full manual keyboard/touch/accessibility passes.
  The M7 History-link item was resolved in M8; no unresolved item from M8 was hidden by M9.
- **Pre-existing worktree changes** outside `flutter/` and the docs were not made in M9 and were
  left untouched.

## Remaining migration milestones

- **M10 - Platform hardening + release**: safe areas, Android back handling, iOS lifecycle,
  desktop window minimum size/clamping, signing/notarization, store metadata, manual test
  matrix per `RESPONSIVE_UI_SPEC.md`, real-device stress tests, upgrade test with
  Python-created data and a documented rollback path.
