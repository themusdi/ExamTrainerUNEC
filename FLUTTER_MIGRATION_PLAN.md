# ExamTrainerUNEC - Flutter Migration Plan

Date: 2026-12-24
Scope: preparation for migrating the Python/Tkinter desktop application to Flutter for Windows, macOS,
Linux, Android and iOS. **No part of the application has been rewritten in Flutter yet.** The existing
Python application stays the working product until parity is proven.

Related documents:
* `AUDIT_REPORT.md` - baseline audit (issues C-1..C-5, U-1..U-12, P-1..P-6, PC-1..PC-9, A-1..A-7,
  PF-1..PF-6, test gaps).
* `FEATURE_INVENTORY.md` - every screen, dialog, feature, model, schema, parser, export, setting and
  workflow with original and required implementations, dependencies, priority and tests.
* `RESPONSIVE_UI_SPEC.md` - layout rules for every screen on phones, tablets and desktop windows.
* `DEPENDENCY_AND_TECHNICAL_RISK_REPORT.md` - proposed packages, verification status, risks.

---

## 0. Phase 1 baseline (done in the Python app before migration)

Two confirmed critical issues were fixed, plus the reported first-run flow change was investigated
and corrected:

1. **C-2 / C-3 - interrupted exam snapshot can no longer be lost silently.**
   `ui/app.py::App.start_exam` now checks `db.load_state()` before any new session is created or
   saved. If a snapshot exists, the user must choose: **Yes = resume** the saved exam, **No = discard**
   it and start the new one, **Cancel = keep it and do not start a new exam**. The check runs
   regardless of the `autosave_sessions` setting, so an old snapshot is never overwritten by the new
   exam and never left behind to be wiped later by `finish_exam`. Tests:
   `tests/test_ui_smoke.py::test_11_interrupted_snapshot_is_never_overwritten_silently`.
2. **C-4 - visible keyboard focus indicator.**
   `ui/theme.py::apply_style` sets `focuscolor=P['accent']` instead of the page background. Every
   ttk control now receives an accent-coloured focus ring in both themes. Test:
   `tests/test_ui_smoke.py::test_12_focus_indicator_is_visible` (and the fake ttk Style now records
   `configure`/`map` calls).
3. **First-run flow (audit R-2) - investigation result.**
   * v1 opened on the setup screen and had a **Browse…** button that picked a PDF from anywhere.
   * v2 introduced the PDF Library (soft delete, categories, fingerprint-based reconciliation) and
     Home as the start screen. The Library architecture is intentional and documented in README and
     the in-app guide. **However, removing the ability to pick a PDF from the New exam screen had no
     documented reason and no replacement in-place action** - a new user who opens "New exam" is
     simply told to go to the Library. That part is an accidental behavioural regression.
   * Fix: `ui/setup_screen.py` now has **Browse for a PDF…** in the empty state and **Browse…** next
     to the PDF selector. Both use the existing `App.import_pdfs` pipeline (so duplicates, change
     detection and library records are preserved), then select and load the imported PDF on the same
     screen. The Home start screen is kept because the unfinished-exam banner and dashboard are a
     documented v2 design; the v1 `file` auto-import remains for upgrading users. Help and README now
     mention both routes. Test:
     `tests/test_ui_smoke.py::test_13_setup_can_browse_for_a_pdf_on_first_run`.
4. **Not touched (deliberately):** Tkinter layout problems (U-2..U-12, P-1..P-6) and the modal
   keyboard-accessibility items beyond the focus colour, because those screens are rebuilt in Flutter.
   The Flutter specs below absorb the audit findings as parity requirements.

Check after Phase 1: `.venv/bin/python -m unittest discover -s tests` -> **39 tests, all passed** on
the Linux VM (no real Tk window, Windows/macOS/mobile not executed).

---

## 1. Target platforms and technology decisions

| Concern | Decision | Status |
|---|---|---|
| UI framework | Flutter (stable channel, exact version pinned at kickoff in `pubspec.lock` and CI) | chosen |
| Language | Dart 3 (sound null safety) | chosen |
| Targets | Windows 10+ x64, macOS 12+ (arm64/x64), Linux x64 (glibc baseline documented), Android (minSdk to be set, target API current), iOS (min iOS to be set) | chosen |
| PDF rendering | PDFium, via `pdfrx` or a thin FFI binding (see risk R-01/R-02) | **subject to verification** |
| PDF text/image extraction | PDFium C API (text page chars/rects, page objects/images) wrapped behind our own `PdfPageSource` interface; the five parser functions are ported line-for-line | **highest risk; verify before UI work** |
| Database | SQLite through **Drift**, opening the existing `exam_trainer.db` with a custom migration strategy that keeps `user_version` as the app schema version | chosen |
| State management | Built-in `ChangeNotifier` controllers + `ListenableBuilder`/`InheritedNotifier`; no extra state package | chosen (minimal dependency surface) |
| Navigation | `Navigator` 2.0 with named routes/shell; adaptive navigation chrome (bottom bar / rail / sidebar) | chosen |
| PDF report export | `pdf` package with bundled Noto Sans Regular/Bold TTF (vector text; Azerbaijani glyphs guaranteed) | chosen (format change approved, content parity required) |
| Fonts | Bundle Noto Sans (UI + export) and use Material Symbols/Icons for icons | chosen |
| File selection | `file_selector` (verify Android/iOS support; fallback `file_picker`) | verify at kickoff |
| Platform integration | `path_provider`, `url_launcher`, `window_manager` (desktop), `share_plus` only if needed for mobile exports | verify |
| Data compatibility | Existing DB file and all JSON payloads must stay readable by both apps during transition | hard requirement |
| Parser behaviour | Exact port of verbatim functions and constants; no simplification | hard requirement |

### 1.1 Architecture (layers and modules)

```
lib/
  main.dart                      bootstrap, platform init, AppState creation
  app/
    app.dart                     MaterialApp, themes, router/shell
    app_state.dart               settings, theme mode, font scale, library, current session
    routes.dart                  screen/dialog routes
  core/
    config.dart                  APP_NAME/VERSION/PARSER_VERSION, data_dir, paths, DEFAULT_SETTINGS
    formatters.dart              fmt_duration, fmt_clock, fmt_pct, default_filename
    result.dart                  lightweight error types (PdfLoadError, CancelledError, etc.)
  data/
    database.dart                Drift database, tables, custom migration/user_version, backups
    daos/                        settings, library, qstate, exams, snapshot DAOs
    models/                      ExamConfig, Session, Bank/question, OpenData, stats models
    snapshot_service.dart        save/load/clear state + guard helper
  pdf/
    pdfium_source.dart           page text lines + image rects + render + crop via PDFium
    parser.dart                  VERBATIM collect_items/is_marker/group_questions/join_lines/parse_ranges
    fingerprint.dart             _norm, _items_sig, fingerprint, sha256, gzip cache
    pdf_loader.dart              load_questions with cache and friendly errors
    question_bank.dart           Bank: preview, plain, blocks, LRU pages/crops, close
  services/
    library_service.dart         prepare/register/complete_open/relink/reconcile/status/report texts
    task_service.dart            isolate jobs, progress stream, cancel, single-task rule
    import_service.dart          multi-file import (PDF -> library)
    revision_service.dart        sources, counts, queries, config builder
    stats_service.dart           overview, recent, daily, perPdf
    export/
      report_pdf_exporter.dart   results PDF (same sections/colours)
      csv_exporter.dart          history + statistics CSV with BOM
      json_exporter.dart         bank JSON
      clipboard_text.dart        numbers/summary text
    platform_service.dart        open data folder, fullscreen/window, legacy JSON location
    legacy_settings_importer.dart
  ui/
    theme.dart                   light/dark palettes (corrected contrast), typography scale
    widgets/                     card, stat_card, flow_grid, empty_state, badge, chip,
                                 question_card, option_row, adaptive_table, chart, search_field
    shell/app_shell.dart         adaptive navigation (sidebar / rail / bottom bar + more)
    screens/
      home_screen.dart
      setup_screen.dart
      exam_screen.dart
      results_screen.dart
      library_screen.dart
      revision_screen.dart       shared QuestionList + Revision + Bookmarks configs
      history_screen.dart
      stats_screen.dart
      settings_screen.dart
    dialogs/
      help_dialog.dart
      question_viewer.dart
      note_dialog.dart
      overview_dialog.dart
      category_dialog.dart
      text_prompt_dialog.dart
      confirm_dialogs.dart       snapshot guard, leave exam, finish with unanswered, deletes
  controllers/
    home_controller.dart  setup_controller.dart  exam_controller.dart  results_controller.dart
    library_controller.dart  question_list_controller.dart  history_controller.dart
    stats_controller.dart  settings_controller.dart
```

Dependency rule: `ui` -> `controllers` -> `services`/`data`/`pdf` -> `core`. No UI imports `pdf`
or Drift directly. The parser (`pdf/parser.dart`) has no Flutter imports and can be tested with
`dart test`.

### 1.2 Data and database compatibility strategy

* Data file: `exam_trainer.db` in the same per-OS folder as today:
  * Windows `%APPDATA%\ExamTrainer`
  * macOS `~/Library/Application Support/ExamTrainer` (fallback `~/.local/share/ExamTrainer` when
    that legacy folder exists and the new one does not)
  * Linux `$XDG_DATA_HOME/ExamTrainer` or `~/.local/share/ExamTrainer`
  * Overrides kept: `EXAM_TRAINER_DATA`; `portable.flag` -> `<app dir>/data` (desktop)
  * Android/iOS: standard application-support directory (no legacy data exists there).
* Do **not** use Drift's default `user_version` magic blindly. `MigrationStrategy` must:
  * create the exact schema from `FEATURE_INVENTORY.md` 3.9 in `onCreate` and set
    `PRAGMA user_version = 1`;
  * in `beforeOpen`: `PRAGMA foreign_keys = ON`; attempt `PRAGMA journal_mode = WAL`, fall back to
    `DELETE` on failure (audit PC-8) and report if both fail;
  * read `user_version`; if greater than supported, fail with the exact
    "This data was written by a newer version..." message; if 0 and tables exist, treat as
    upgrade path identical to Python (`MIGRATIONS` list, backup before each step when `cur > 0`);
  * keep numbered migration steps in Dart that mirror `database.MIGRATIONS`, never editing old ones.
* Drift table definitions must reproduce column names, affinity, defaults, `NOT NULL`, `UNIQUE`,
  `COLLATE NOCASE`, `CHECK (id = 1)`, foreign keys and indexes exactly. Keep JSON payload formats
  (`settings.value`, `exams.config`, `exam_answers.opt_order`, `session_state.data`) byte-compatible.
* Backup: use SQLite's online backup API equivalent (`VACUUM INTO` or the backup API via FFI) or a
  transaction-safe copy while no writes occur; file name
  `exam_trainer-YYYYMMDD-HHMMSS-<tag>.db`; keep 15; daily auto backup only when `exams` or
  `qstate` has rows; backup before migrations and before `clear_history`.
* Transition rule: during the beta period the Python and Flutter apps share one DB file; test
  write/read in both directions on a copy. Do not add Flutter-only columns without a new migration
  (`user_version = 2`) that the Python app either ignores or is updated to reject safely.

### 1.3 PDF parser preservation strategy (highest-risk area)

1. **First task of implementation (before UI):** build `PdfPageSource` on PDFium and prove extraction
   parity. PDFium exposes a text page per page (characters with Unicode values and bounding boxes,
   generated rectangles for line grouping) and page objects/images with bounds. Write a small
   Dart probe that emits the same item dicts as `collect_items` and compare against the Python
   parser (`pdfplumber`) on the repo sample PDF (40 and 1500 questions) and on at least 10 real UNEC
   PDFs supplied by the owner (text, pictures, formulas, multi-column, Azerbaijani characters).
2. Port `is_marker`, `group_questions`, `join_lines`, `parse_ranges` **line-for-line** with the same
   numeric thresholds (45, 20, 80, 9, 10, 25, 3, 2.0, 1–5 digits) and the same regexes. Unit-test
   with synthetic item streams for every branch (detached numbers, number-less stems, bullet glue,
   hard breaks, ranges with en/em dashes, unknown tokens).
3. Fingerprint, SHA-256 file hash, gzip cache path `{sha}.v{PARSER_VERSION}.json.gz`, cache
   validation and JSON structure must match; `PARSER_VERSION` is bumped only when extraction
   changes (which invalidates old caches).
4. Question bank: same render scale 2.0, ≤4 rendered pages, crop box formula (+1 px right/bottom,
   clamp), inline formula detection (>0.5 of line height), option left=44, junk filtering, placeholder
   text, preview limit 110. Add a bounded crop LRU (audit PF-1).
5. **Stop rule:** if PDFium cannot reproduce line grouping and image rects within the fixture
   corpus after a time-boxed spike, evaluate a fallback extraction library (e.g. a Dart PDF text
   library or shipping a maintained pdfminer-compatible extractor) and bring the decision back with
   concrete diffs. Do **not** weaken the parser to make tests pass.

### 1.4 State, workflow and UI mapping

| Python concept | Flutter replacement |
|---|---|
| `App` (Tk root) | `AppState` (ChangeNotifier) + `MaterialApp` |
| `Settings` cache + DB | `SettingsRepository` in `AppState`; writes go to DB and notify |
| `App.navigate(name, **kw)` with `Screen.rebuild` | Router + controllers owned above the screen; rebuilds read controller state so filters/presets survive theme/font/resize |
| `Screen.wrap()` | `LayoutBuilder` width-derived wrap (no fixed 700/760/640 constants) |
| `FlowFrame` | `FlowGrid` (equal columns, min tile width, wraps) |
| `make_scroll` | `SingleChildScrollView`/`CustomScrollView`; scrollbar on desktop |
| `TaskRunner` + `App.run_task` | `TaskService` isolates with progress/cancel; single active task |
| `theme.P` mutable palette | `AppTheme` immutable light/dark ThemeData + semantic tokens |
| `Fonts` size offsets (h2+2, title+10, score+14, small−3, key−1, clamp 9–20) | `AppTypography.fromBaseSize` with the same offsets; Material text scaling in addition |
| `messagebox` 3-way leave/guard prompts | Dialogs with same explanatory text and explicit buttons (Pause/Discard/Stay; Resume/Discard/Keep) |
| Toplevel dialogs | `showDialog`/`Navigator` routes; full-screen on phones per responsive spec |
| Keyboard shortcuts | `Shortcuts`/`Actions` + `Focus`; implement Ctrl on all platforms and add Cmd (Meta) equivalents on macOS; verify IME (Azerbaijani letters) in text fields |
| Status bar progress + toast | App-level progress strip/snackbar with Cancel |

### 1.5 Accessibility and visual parity decisions

* Keep the two palettes' visual identity; correct the audit A-3 contrast failures:
  light `warn`/`okb`, dark Accent/Danger button backgrounds or foregrounds, selected nav text.
  Target WCAG 2.1 AA (4.5:1 normal text, 3:1 large text/UI components). Add unit tests that compute
  contrast for all semantic pairs.
* Icons: replace emoji-only icons with a bundled icon set (Material Symbols) plus text labels in
  every navigation mode; tooltips and semantics labels everywhere. Keep the same icon meanings
  (home, play, repeat, library, star, history, chart, settings, flag, heart, timer, note).
* Focus: visible focus ring (accent, ≥2 px, 3:1 against adjacent colours); every interactive control
  focusable in logical reading order; mode cards selectable with Space/Enter; keyboard shortcuts
  documented in Help.
* Touch: minimum 48x48 dp targets; 8 dp spacing between adjacent targets; no hover-only actions.
* Semantics: labels for buttons, option rows (letter + state), stat cards (value + caption), charts
  (text summary alternative), progress bars, dialogs.
* Text: support system text scale up to 2.0 without clipping; no fixed-height text containers.
* Localisation: UI text stays English for parity (the app has no localisation layer today); all
  strings collected in one Dart file so translation can be added later without changing behaviour.
  Azerbaijani characters must render in UI and export; tests cover `ə ğ ı ö ş ü ç Ə İ`.

---

## 2. Module-by-module implementation order

Each module ends with: code + tests passing, `flutter analyze` clean, and a short parity note in
the migration log. No module is "done" on a mock when a real platform path exists.

| Step | Module | Contents | Done criteria / tests |
|---|---|---|---|
| M0 | Project skeleton + CI | Flutter project in a new `app/` folder (or repository root decision), targets enabled, `flutter_lints`, packages pinned, CI matrix (analyze, `dart test`, `flutter test`, builds), contribution notes | App launches on all 5 targets with placeholder shell; CI green on Linux/Windows/macOS (Android build; iOS build on macOS runner if certificates not required) |
| M1 | Core + data layer | `config`, `formatters`, Drift schema/DAOs/migrations/backups, JSON payload compatibility, snapshot service + guard helper | Fixture DB from Python opens; bidirectional read/write tests; migration/backup/prune tests; data_dir branch tests (mocked platform) |
| M2 | PDF extraction + bank | PDFium `PdfPageSource`, verbatim parser port, fingerprint/cache, `QuestionBank` with bounded caches, sample generator for tests | Differential corpus tests vs Python parser (JSON equality); image crop comparison; 1500-question performance test; cache tests |
| M3 | Services | `LibraryService`, `TaskService`, stats, revision, export (PDF/CSV/JSON/clipboard), legacy settings importer, platform service | Ported core tests; isolate cancel/progress; exported PDF text/glyph checks; CSV/JSON equality; backup tests |
| M4 | Design system + shell | Theme (contrast-corrected), typography, shared widgets, adaptive navigation shell, dialogs, keyboard/focus framework | Widget tests for contrast, focus ring, touch targets, navigation reachability at all breakpoints; golden baseline |
| M5 | Home + Setup + snapshot guard | Home, Setup with Browse/import, mode cards keyboard/touch, validation, config build, guard prompt | Feature-parity integration tests (import, preset, validation, guard Resume/Discard/Cancel); goldens |
| M6 | Exam + Overview + Note + leave flow | Exam screen, timer, autosave, keyboard shortcuts, overview grid, note dialog, pause/discard/stay, fullscreen | All-mode integration tests, lifecycle/timer/autosave tests, overview large-bank test, shortcut tests |
| M7 | Results + PDF export | Results header/tiles/filters/list/tools, retry, copy, review mode, report PDF with progress | Filter/tool/retry tests; report content tests; large list performance; goldens |
| M8 | Library + Revision + Bookmarks + History | Full library management, category dialog, question list scaffold, viewer, CSV/JSON export, history | Flow tests ported from `test_ui_smoke.py` and `test_core.py`; picker integration per target |
| M9 | Statistics + Settings + Help | Stats screen/charts, settings, data ops (backup/open folder/clear history), help dialog, legacy import | Aggregation/chart/CSV tests; settings and data-op tests; goldens |
| M10 | Platform hardening + release | Safe areas, Android back handling, iOS lifecycle, desktop window min size/clamping, signing/notarization, store metadata, manual test matrix per `RESPONSIVE_UI_SPEC.md`, stress test on real devices | Manual checklist signed; builds on every target; upgrade test with real Python-created data; rollback path documented |

Rule: the Python app remains the reference implementation. When a behaviour is ambiguous, re-read
the Python code (or ask the owner with a concrete question and a proposed default), record the
decision in the migration log, and keep going. Do not ask for approval on routine implementation
choices.

---

## 3. Testing strategy for the migration

1. **Unit tests (Dart, no Flutter):** parser functions, fingerprint/cache, session engine, stats,
   revision queries, formatters, CSV/JSON writers, settings/data-dir resolution, snapshot guard
   helper.
2. **Differential parser tests:** Python script exports `questions.json` for each fixture PDF;
   Dart tests compare output. Run in CI with the fixtures committed (small) and large fixtures
   generated by `tests/make_sample_pdf.py`.
3. **Database compatibility tests:** fixture DB files created by Python v2.0 (empty, populated,
   with snapshot, with stale rows, with removed PDFs) are opened by Flutter tests; Flutter writes
   are then validated by a Python read script.
4. **Widget tests:** every screen/dialog at breakpoints 320, 360, 480, 600, 840, 1200, 1600 dp and
   text scales 1.0, 1.5, 2.0; light and dark; focus traversal; semantics checks; overflow errors fail
   the test.
5. **Integration tests:** first run, import, start/answer/finish exam per mode, pause/resume,
   snapshot guard, results export, history review, revision loop, settings/theme/fullscreen, on
   Android emulator, iOS simulator, Linux, Windows and macOS as available.
6. **Performance:** parse/hash/render timings recorded; 1500-question bank parse, overview scroll,
   results list scroll, memory ceiling; no UI-thread blocking.
7. **Manual matrix:** `RESPONSIVE_UI_SPEC.md` checklist on real devices (small phone, large phone,
   tablet, desktop at 100/150/200 % scaling, portrait/landscape, light/dark, font scale).
8. **Accessibility:** contrast unit tests, keyboard-only pass, screen-reader smoke test (TalkBack/
   VoiceOver/NVDA), touch-target audit.

---

## 4. Cutover and rollback

* Beta: Flutter build reads the same data folder; because the schema is shared, users can move
  between apps. Take a backup before first Flutter launch automatically (one-time, tagged
  `before-flutter`).
* Keep the Python release available until all M10 checks pass on all five targets.
* A Flutter schema change must be a new numbered migration; older apps refuse a newer
  `user_version` with the existing message rather than corrupting data.
* Rollback plan: reinstall/run the Python app; it uses the same DB and backups.

## 5. Decisions and assumptions recorded

* Home remains the start screen (v2 documented design); Browse… is restored on Setup (Phase 1).
* The PDF report changes from Pillow raster pages to vector PDF via the `pdf` package; sections,
  colours, texts, filtering and page footers must match. This is an approved implementation change,
  not a feature change.
* Desktop data paths are kept exactly; Android/iOS use standard app-support directories.
* No localisation layer is added during migration; strings are centralised.
* Flutter and package versions are pinned when implementation starts; nothing in the dependency
  report is treated as verified until it builds on all five targets.
* The Python Tkinter layout problems are not fixed; the responsive spec defines the Flutter
  replacements.
