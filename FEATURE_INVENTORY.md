# ExamTrainerUNEC - Flutter Migration Feature Inventory

Status: baseline inventory before the Flutter rewrite. Covers the desktop Python/Tkinter application
(`v2.0.0`, branch `freebuff/955d2d74766072b03b64e402`) after the Phase 1 fixes
(snapshot guard, visible focus colour, Browse button restored on New exam).

Conventions:
* **Priority**: P0 = required for a usable parity release; P1 = required before replacing the desktop
  app; P2 = parity polish; P3 = nice-to-have / desktop only.
* **Original**: file and symbol names in this repository.
* **Required Flutter**: the target widget/module and behaviour. "Same" means behaviour, text and data
  must match 1:1 unless stated otherwise.
* **Verification**: no Flutter code exists yet and no Flutter SDK was available in the audit VM. Every
  Flutter package/API in this document is **proposed and unverified** until pinned and tested
  (see `DEPENDENCY_AND_TECHNICAL_RISK_REPORT.md`).

---

## 1. Screens

### S-01 Home (`home`)
* **Original**: `ui/dashboard.py::HomeScreen`; registered in `ui/screens.py::SCREENS`.
* **Features**:
  * Heading "Welcome to Exam Trainer" (first time: no `exams` row) or "Welcome back".
  * Unfinished-exam banner when `session_state` exists: mode, answered/total, **Resume**
    (`App.resume_interrupted`), **Discard** (confirm dialog -> `db.clear_state`).
  * Empty state when no PDFs: "Your library is empty", button opens `library` with `add=True`.
  * Four stat tiles: exams completed, overall accuracy, active mistakes (`revision.counts`),
    study time (`exam_stats.overview`).
  * Quick actions: New exam, Revise mistakes (count), Statistics.
  * Recent PDFs (up to 5, from `recent_pdfs`, else first 5): name, question count, category, **Start**
    -> `setup` with `pdf_id`.
  * Last exam summary: PDF, mode, correct/total, score %, finished time.
* **Required Flutter**: `HomeScreen` (Consumer/ListenableBuilder of `AppState`); same sections and
  ordering; banner buttons use Resume/Discard labels; empty-state action opens the file picker
  directly or Library+add (parity: both routes exist); stat tiles use `Wrap`/grid per responsive spec.
* **Dependencies**: Drift DAOs, `exam_stats` calculator, `revision` counts, session snapshot service,
  navigation shell, `FileImportService.checkBrowseAvailable`.
* **Priority**: P0.
* **Testing**: widget test for empty / first-time / returning / unfinished states; integration test
  Resume and Discard (confirm true/false); snapshot value unchanged after opening Home; golden tests
  at all breakpoints.

### S-02 New exam / Setup (`setup`)
* **Original**: `ui/setup_screen.py::SetupScreen`.
* **Features**:
  * Empty library: message + **Browse for a PDF…** (Phase 1 restored; imports through the library
    pipeline and selects the new PDF).
  * Step 1 PDF: Combobox of library PDFs (`name (n questions) [category]`), preselected by
    `kw.pdf_id` or `settings.last_pdf_id`; **Browse…** button (Phase 1); background bank load via
    `App.open_bank`; status "Reading the PDF…" / "✔ N questions (#first – #last)".
  * Step 2 Mode: six cards (Standard, Timed, Practice, Sequential, Endless, Survival), selected card
    highlighted (`sel` bg, `accent` border); card click selects (mouse in Tk; must also be keyboard
    and touch in Flutter).
  * Step 3 Configure: mode description, question pool:
    * normal: "Which questions?" entry bound to `settings.last_range` with live `build_pool`
      feedback (count + unknown tokens in `badb`), example chips `7`, `5-61`, `1,5-61,69,73-152`,
      "(empty = all)";
    * preset (from Revision/Bookmarks): fixed pool list and label, no entry.
    * options grid: Number of questions (or Maximum for survival) with **All** button; Time limit
      (minutes) for timed; Lives (1–10) for survival; mode note; "Shuffle the variants (A–E)".
    * Start button + "or press Enter" hint.
  * Validation (message boxes): empty pool; invalid count; invalid minutes; lives outside 1–10;
    count > pool -> info and use whole pool.
  * Saves settings: `last_pdf_id`, `default_mode`, `default_shuffle`, `default_count` (not endless),
    `last_range` (not preset).
  * Builds `ExamConfig(pdf_id, mode, pool, count, shuffle_options, time_limit_min, lives, revision,
    source, source_label)` from preset and calls `App.start_exam(bank, cfg)`.
  * Keyboard: Enter anywhere on the screen starts the exam (`handle_key`).
* **Required Flutter**: `SetupScreen` + `ModeCard` (focusable `InkWell`/`FocusableActionDetector`,
  Enter/Space select, focus ring) + `SetupController`; numeric inputs use the same validation and
  messages; browse calls `PdfImportService` and selects/loads the result; preset path preserved.
  Keep Enter-to-start on desktop; on mobile an on-screen Start button is the primary path.
* **Dependencies**: PDF library service, `pdf_parser.parse_ranges`, `ExamConfig`, settings repository,
  file picker, `StartExamGuard` (snapshot prompt).
* **Priority**: P0.
* **Testing**: unit tests for validation and config creation; widget tests for each mode's options,
  preset path, browse import on empty library; keyboard test for mode card selection; snapshot guard
  prompt (resume/discard/cancel); integration tests of settings persistence.

### S-03 Exam (`exam`)
* **Original**: `ui/exam_screen.py::ExamScreen`.
* **Features**:
  * Top bar: "Question i / n" (or "Question i" in endless), mode icon+label, "⚑ marked" chip,
    survival hearts, timer chip (remaining countdown in `badb` under 60 s, else elapsed clock),
    answered count, progress bar.
  * Question card: stem text/pictures (`Bank.load`), personal note line, option rows A–H with states
    norm/sel/ok/bad (feedback modes lock after answer and show correct/wrong; other modes show only
    selection and allow change/clear), game-over banner in survival.
  * Bottom toolbar: Previous, Next/Finish, Mark (M)/Unmark, Favourite (S), Difficult (X), Note (N),
    Finish exam, Exit, Overview (O).
  * Keyboard: A–H/1–8 choose, arrows/Enter/Home/End navigate, M, S, X, N, O, Ctrl+Enter finish.
  * Tick every 1 s: timer display, time-up auto-finish, autosave (every >15 s and on each change when
    `autosave_sessions` is on).
  * Pause/leave via `App.leave_exam` (Yes = pause+save, No = discard, Cancel = stay).
  * Overview grid Toplevel: legend (answered/marked/open), buttons per question, current bold,
    click jumps, Escape/O closes.
  * Resize re-render when width changes ≥40 px, keeping scroll position.
* **Required Flutter**: `ExamScreen` + `ExamController` (`Session` model); same toolbar actions (phone
  uses overflow/secondary row per `RESPONSIVE_UI_SPEC.md`); `Timer.periodic(1s)`; autosave service;
  `PopScope`/leave confirmation; overview as dialog/route with scrollable adaptive grid; keyboard
  shortcuts on desktop; same state transition and persistence points.
* **Dependencies**: `Session`, `Bank.load` image blocks, Drift qstate writes, note dialog, snapshot
  service, settings (autosave/fullscreen/confirm_finish), focus/timer lifecycle handling.
* **Priority**: P0.
* **Testing**: unit tests for all modes (create, answer, lock, clear, extend, finish, finalize);
  widget/integration tests for each toolbar action, keyboard shortcuts, timer auto-finish, autosave
  interval, pause/discard/cancel, overview jump, survival game over; snapshot round-trip; golden
  tests with image questions; lifecycle test (background/foreground keeps elapsed time correct).

### S-04 Results (`results`)
* **Original**: `ui/results_screen.py::ResultsScreen`.
* **Features**:
  * Score ring (130 px; colour thresholds ≥70 okb, ≥50 warn, else badb), title "N / N correct",
    PDF name, mode, "review" marker if opened from history, stat tiles (correct/wrong/unanswered/time),
    missing-question warning (`Session.from_record`).
  * Actions: History (review only), New exam, Retry wrong/unanswered (`App.retry_session`), Copy
    numbers, Copy summary, Export PDF…, inline info label.
  * Filters: All / Wrong / Unanswered / Marked with counts.
  * Question list: each question card with verdict, per-question tools (★ favourite, 🔥 hard,
    📝 note), options with ok/bad/norm states, note line.
  * Export PDF: asks `which` (all/wrong/marked mapping skipped→wrong), loads notes for the PDF,
    background `export.export_results_pdf` with progress in status bar, toast + "PDF saved".
  * Resize re-renders list when width changes ≥40 px keeping scroll.
  * Backing data: `App.session` set to `Session.from_record` for history review; `kw.summary`
    from stored exam record when reviewing.
* **Required Flutter**: `ResultsScreen` + `ResultsController`; same header/actions/filters/list and
  tools; export via `ReportPdfExporter` in isolate/background; clipboard via `Clipboard`; same filter
  semantics; virtualization/lazy loading of question cards (fixes performance finding PF-1/PF-2).
* **Dependencies**: `Session.from_record`, Drift exam/answer reads, question state writes, note dialog,
  clipboard, PDF export, share/save picker.
* **Priority**: P0.
* **Testing**: widget tests for all filters and tools; retry config test; copy/export integration
  tests; review-from-history flow; large exam (1500 questions) scroll test; golden tests.

### S-05 PDF Library (`library`)
* **Original**: `ui/library_screen.py::LibraryScreen`.
* **Features**:
  * Header, **Add PDF(s)…** (multi-select file picker -> import with progress), **Categories…**
    (CategoryDialog), category filter combo (All / Uncategorised / names), search entry (250 ms
    debounce).
  * Empty states: no match; library empty with Add button.
  * "Recently opened" row (up to 4, when unfiltered) with Start buttons.
  * PDF rows: name, category chip, status ("✔ file OK" / "✘ file not found" /
    "⚠ changed on disk - re-checked when opened"), question count, size, last opened, path.
  * Row actions: New exam (disabled if missing), Rename (text prompt; empty rejected; 120 chars),
    Category menu (No category / categories / New category…), Locate file… (missing only),
    Re-read (force parse, ignores cache), Export JSON (save picker; background bank open),
    Remove (confirm; soft delete).
  * `add=True` navigation opens the picker after 150 ms (once).
* **Required Flutter**: `LibraryScreen` + `LibraryController`; all actions preserved; rows become
  cards on narrow widths; pickers via file selector; prompts via dialog; background isolate for
  parse/hash; status recomputed on rebuild.
* **Dependencies**: `Library` service, `export.export_bank_json`, Drift category/PDF APIs, file
  picker, file system stat/hash/parse.
* **Priority**: P1 (P0 for import from setup).
* **Testing**: duplicate/moved/changed/renumbered/removed/relink flows; rename/new category; search
  and category filters; missing-file state and Locate; JSON export; golden tests; file-picker
  integration on each platform.

### S-06 Revision (`revision`)
* **Original**: `ui/revision_screen.py::RevisionScreen` (base `QuestionListScreen`).
* **Features**: PDF selector (All PDFs / one PDF with flagged counts), source checkboxes
  (Active mistakes, Unanswered, Marked for review, Difficult; defaults mistakes+skipped),
  "Most-missed first" checkbox, live count, table (PDF, #, preview text, flags, wrong, right, note),
  double-click View/Edit (`QuestionViewer`), buttons: Practise these (preset -> setup), View / edit…,
  Remove selected from mistake lists (confirm; clears `in_mistakes` and `in_skipped`, keeps history).
  Starting an exam requires selecting one PDF (info message otherwise). Selected rows restrict the
  pool; revision flag = true; source = single key or `revision`; label includes "(selected rows)".
* **Required Flutter**: `RevisionScreen` reusing a `QuestionListScaffold`; same filters and table
  fields; phone uses checkable cards; multi-select and selection semantics preserved.
* **Dependencies**: `revision` queries, Drift qstate writes, `QuestionViewer`, preset navigation.
* **Priority**: P1.
* **Testing**: source filter combinations; clear mistakes; practice preset to setup -> exam revision
  semantics (correct removes from active mistakes); empty states; widget/golden tests.

### S-07 Bookmarks & notes (`bookmarks`)
* **Original**: `ui/revision_screen.py::BookmarksScreen`.
* **Features**: same scaffold with sources Favourite, Difficult, With notes (all checked by default),
  no "Most-missed first", button "Remove bookmarks of selected" (confirm; clears favourite and
  difficult, keeps notes), `REVISION=False` (exam is kind `exam`).
* **Required Flutter**: as S-06 with its own configuration.
* **Dependencies**: as S-06.
* **Priority**: P1.
* **Testing**: filter defaults, unbookmark keeps note, preset exam is not revision, empty state.

### S-08 History (`history`)
* **Original**: `ui/history_screen.py::HistoryScreen`.
* **Features**: empty state; PDF filter combo (all incl. removed); table (Date, PDF, Mode with ↻ for
  revision, Questions, Correct, Wrong, Unanswered, Score %, Time); double-click or Open / review
  (blocked with messages when PDF missing from library or questions vanished); Export history (CSV);
  Delete selected (confirm; stats change, notes/mistakes kept).
* **Required Flutter**: `HistoryScreen` + `HistoryController`; table -> cards on phones; same
  conditions and messages.
* **Dependencies**: Drift exam queries, `Session.from_record`, bank open, `export_history_csv`,
  save picker, clipboard none.
* **Priority**: P1.
* **Testing**: review flow, PDF filter, CSV content, delete, missing PDF message, golden tests.

### S-09 Statistics (`stats`)
* **Original**: `ui/stats_screen.py::StatsScreen`, `ui/charts.py::ChartCanvas`.
* **Features**: empty state; overall stat tiles (6); 7-day / 30-day summary pair; line chart of last
  20 exam scores (0–100 %, y axis); bar chart of questions answered per day with 30/7-day radio;
  per-PDF table; Export statistics (CSV) with overall/7/30/per-PDF/daily(30) blocks.
* **Required Flutter**: `StatsScreen` + `Chart` widget (CustomPainter); chart fonts scale with
  text scale and width; no overlapping labels; same data aggregation and CSV.
* **Dependencies**: `exam_stats`, `export_stats_csv`, save picker.
* **Priority**: P1.
* **Testing**: aggregation unit tests against fixture DB; chart golden tests at breakpoints and text
  scales 1.0/2.0; CSV content; empty state.

### S-10 Settings (`settings`)
* **Original**: `ui/settings_screen.py::SettingsScreen`.
* **Features**:
  * Appearance: Light/Dark radio (applies immediately), font size −/+ with limits 9–20
    (`config.FONT_SIZE_RANGE`) and hint "(Ctrl + / Ctrl − works everywhere)".
  * Exams: checkboxes `fullscreen_exams`, `confirm_finish`, `autosave_sessions`, `default_shuffle`;
    default mode combobox; default count spinbox (1–9999, invalid reverts on focus out).
  * Your data: data folder path, explanation text, **Back up now** (`db.backup('manual')`, shows
    file name or error), **Open data folder** (Windows `os.startfile`, macOS `open`, Linux
    `xdg-open`; error shows path in info box), **Clear exam history…** (double confirm, backup first,
    notes/bookmarks/mistakes kept).
  * Version label `APP_NAME APP_VERSION`.
* **Required Flutter**: `SettingsScreen` + `SettingsController`; same options/limits/defaults;
  open-folder via `url_launcher`/platform channel with path fallback dialog; backup and clear history
  same; font size stored and applied app-wide.
* **Dependencies**: settings repository, theme controller, `db.backup`, `db.clear_history`, platform
  service for opening folders.
* **Priority**: P1.
* **Testing**: each control persists and takes effect; bounds; backup creates file; clear history
  double-confirm and backup; open-folder mocked per platform; golden light/dark.

---

## 2. Dialogs, overlays and native prompts

| ID | Original | Behaviour | Required Flutter | Deps | Priority | Testing |
|---|---|---|---|---|---|---|
| D-01 Help | `ui/help_window.py::HelpWindow` | 760x680, minsize 520x420; tabs Getting started (7 steps), Keyboard & mouse (4 sections), Tips (6); Esc/Got it close; rebuilt on theme change; one instance (`App.help_win`) | Full-screen route on phones, clamped dialog on desktop; same texts (updated step 1 mentions New exam Browse); scrollable tabs; key chips wrap; focusable Close | static text constants, navigation | P1 | Text parity test with constants; open/close once; F1; theme switch; golden |
| D-02 Question Viewer | `ui/dialogs.py::QuestionViewer` | 760x640; stem, note, options (correct marked ok); buttons Favourite, Difficult, Note, Close; each toggle writes `qstate` and calls `on_change`; Esc closes | Dialog/route; same toggles and callback; resizable + scroll; wrap from width | Drift qstate, `Bank.load`, NoteDialog | P1 | Toggle persistence, on_change callback, note flow, missing question; widget test |
| D-03 Note editor | `ui/widgets.py::NoteDialog`, `edit_note` | 520x320; Text field; Save (trim), Cancel, Delete note (only if text existed); result `None` on cancel, `''` on delete; modal (`grab_set`), Esc cancels | AlertDialog/Dialog with max width 520, resizable text field, soft-keyboard insets; same result semantics and 5000-char trim in DB; draft kept during resize/rotation | Drift `set_q_field` | P0 (used by exam) | Save/cancel/delete/empty; Esc; trims; 5000 limit; mobile keyboard integration |
| D-04 Exam overview | `ui/exam_screen.py::show_overview` | Toplevel grid 10 columns, legend, current bold, flag in label, click jumps, Esc/O closes, single instance | Dialog/route; adaptive columns with 48 dp targets; scrollable both axes if needed; same legend and jumps; close on Esc/back | `ExamController`, `Session` | P0 | Jump changes question; current highlight; marked flag; close behaviour; large bank scroll |
| D-05 Categories | `ui/library_screen.py::CategoryDialog` | 420x380; list (name, PDF count); New/Rename/Delete/Close; delete keeps PDFs and clears category; Esc closes | Dialog clamped to screen; scrollable list; buttons wrap; same operations and messages | Drift category APIs, input dialog, confirm dialog | P1 | CRUD; duplicate name error; empty name error; PDFs uncategorised; widget test |
| D-06 Rename PDF | `simpledialog.askstring` in `LibraryScreen.rename` | Prompt with current name; empty -> warning; truncate to 120 | Text-input dialog with validation | Drift `update_pdf` | P1 | Validation and truncation |
| D-07 New category | `simpledialog.askstring` in `LibraryScreen.new_cat_for`, `CategoryDialog.new` | Name prompt; `ValueError` shown as warning | Text-input dialog | Drift `add_category` | P1 | Empty, too long (60), duplicate (case-insensitive) |
| D-08 Rename category | `simpledialog.askstring` in `CategoryDialog.rename` | Requires selected row; duplicate -> warning | Text-input dialog | Drift `rename_category` | P1 | Same |
| D-09 Confirmations / info / errors | `tkinter.messagebox` (`showinfo`, `showwarning`, `showerror`, `askyesno`, `askyesnocancel`) | Exact titles/messages in source; default Yes for `askyesno`; `askyesnocancel` for leave exam (Yes pause / No discard / Cancel stay) and unfinished-exam guard (Yes resume / No discard / Cancel keep+stay) | Themed AlertDialog with scrollable content; explicit buttons (Resume / Discard / Cancel; Pause-dialog Yes->"Pause", No->"Discard", Cancel->"Stay") and same message text; Esc = cancel | none | P0 | Widget tests for every dialog decision; text parity review |
| D-10 File pickers | `filedialog.askopenfilenames/askopenfilename/asksaveasfilename` | PDF filters `*.pdf`/`*.*`; JSON `*.json`; CSV `*.csv`; save defaults `exam-history-YYYYMMDD-HHMM.csv`, `exam-results-*.pdf`, `exam-statistics-*.csv`; JSON initial name sanitised `/`->`-` | Platform file selector/save dialog; same filters and default file names; handle cancel (empty list) | file picker package, `default_filename` | P0 | Integration on each OS/device; cancel; multi-select; non-ASCII paths |

---

## 3. Core features and algorithms

### 3.1 PDF parser (`pdf_parser.py`) - must be preserved exactly (behaviour)
* **Constants**: `SCALE=2.0`, `GAP_NEW_Q=10`, `NUM_RE=^\s*(\d{1,5})\.\s*(.*)$ (re.S)`, `JUNK_RE`,
  `MARKS=('•','√')`.
* **Verbatim functions** (byte-identical to v1, must not be simplified):
  * `collect_items(pdf, progress)`: per page `extract_text_lines(strip=True)`, `page.images`
    (skip <3 pt), merge bullet glyphs near option text (x0<45, candidate x0 in (m.x0,80), same
    baseline ±9, not another marker), sort by `(round(top), x0)`, flatten pages, progress per page.
  * `is_marker(it)`: text item with `x0 < 45` starting with `•` or `√`.
  * `group_questions(items)`: number detection (`x0 < 20`, `NUM_RE`), detached-number rule,
    number-less stem after >10 pt gap, stems/options assembly, bullet strips first char, returns
    questions with a number.
  * `join_lines(lines)`: hard break when previous line ends >25 pt before page max x or next line
    matches `^\d+\s*[\.\)]`.
  * `parse_ranges(text, available)`: normalises dash spacing, splits on `[,;\s]+`, handles ranges
    and single numbers, returns (sorted existing ids, unknown tokens).
* **Non-verbatim wrappers**: `_norm`, `_items_sig`, `fingerprint` (SHA-1 of stem + "##" + each
  option's signature, first 16 hex), `file_sha256` (1 MiB chunks, progress), gzip JSON cache
  `{sha}.v{PARSER_VERSION}.json.gz`, `_read_cache` validation, `_write_cache` atomic replace,
  `load_questions` (cache first, `%PDF` head check, `pdfplumber` lazily imported, friendly
  `PDFLoadError` texts, cancellation).
* **Required Flutter**: `PdfExtractor` using PDFium char boxes/rects + page image objects to build
  the same item stream; port the five functions line-for-line (same constants, same comparisons,
  same sorting, same regex semantics); identical `fingerprint`, SHA-256 hashing, gzip cache file
  naming and JSON structure (`PARSER_VERSION`). **No simplification.**
* **Dependencies**: PDFium FFI/renderer, `archive` (gzip) or `dart:io` GZipCodec, `crypto` (SHA-1/256).
* **Priority**: P0 (highest risk item).
* **Testing**: golden differential tests: for each PDF in a fixture corpus (repo sample with 40 and
  1500 questions + real UNEC PDFs collected by the owner), compare extracted JSON
  (`load_questions` output) field-for-field against the Python parser; unit tests for each function
  with synthetic items; marker/gap/detached-number edge cases; image crop pixel comparison;
  rounds with Azerbaijani text.

### 3.2 Question bank (`question_bank.py::Bank`)
* **Original API**: `fp`, `fingerprints`, `num_for_fp`, `preview(num, limit=110)` (or
  `[question with pictures]`), `plain(num)` (text via `join_lines`, options with correct/has_image,
  image count), `_render_page` (PDFium render at `SCALE=2.0`, keep ≤4 pages LRU, RGB), `_crop`
  (clamp box, +1 px right/bottom, `None` on failure), `_img_block` (placeholder
  `[picture not available]`), `_blocks` (text/picture blocks, inline formula crop for images
  overlapping >50% of a text line, left=44 for options, junk-only text removed when pictures exist),
  `load(num)` cache, `close()` releases handle/pages and clears block cache if >150.
* **Required Flutter**: `QuestionBank` with the same APIs and thresholds; lazy LRU crop cache
  (bounded; fixes PF-1), rendering via PDFium; placeholder string and junk filtering identical;
  thread/isolate-safe.
* **Dependencies**: PDFium page rendering, image package (`dart:ui` Image or `image` for crop).
* **Priority**: P0.
* **Testing**: unit tests with sample PDF + picture/formula questions; crop box math tests; missing
  page/file placeholder; memory-bound test on 1500-question bank; visual comparison of crops.

### 3.3 Library service (`library.py`)
* **Original API**: `OpenData`; `question_fps`; `Library.prepare` (stat, reuse sha when size+mtime
  match, else hash with 10 % progress, parse with 10–100 % progress), `status` (`ok`/`missing`/
  `modified`), `register` (existing path -> restore/update/re-read message; same sha elsewhere and
  old path missing/removed -> relink; live duplicate -> rejected message; new), `reconcile`,
  `complete_open` (report changed/moved/stale/restored, updates record incl. `last_opened`, builds and
  caches bank), `relink` (clash check, update, reconcile, forget bank), `cached_bank` (invalidate on
  modified/path change), `remember` (LRU of 3 banks, closes evicted), `forget`, `close_all`;
  `describe_report` exact texts.
* **Required Flutter**: `LibraryService` with the same states and messages; worker isolate for
  prepare; LRU banks closed deterministically.
* **Dependencies**: Drift, parser, hashing, path/file APIs.
* **Priority**: P0.
* **Testing**: port existing `tests/test_core.py::TestLibrary` cases; message text assertions;
  cache invalidation; isolate progress/cancel.

### 3.4 Exam engine (`exam_engine.py`)
* **Original**:
  * `MODES` (labels, icons, descriptions) and `MODE_ORDER`; `FEEDBACK_MODES=('practice','survival')`;
    `DYNAMIC_MODES=('endless','survival')`; `mode_label`.
  * `build_pool(bank, range_text)`.
  * `ExamConfig` dataclass (`pdf_id, mode, pool, count, shuffle_options, time_limit_min, lives,
    revision, source, source_label`) with `to_dict`/`from_dict` (ignores unknown keys).
  * `Session`: constructor defaults; `_opt_order`; `create(bank, config, marked_numbers, rng)`
    (dedupe pool ∩ bank, count clamp, sequential sorted first N, endless shuffled stack with first
    popped, others `rng.sample`; pre-mark marked numbers); clock `resume/pause/elapsed/time_limit/
    time_left/time_up` (monotonic); `feedback`, `locked`, `answer` (toggle clears in non-feedback;
    ignored when locked/finalized), `is_correct`, `score`, `answered`, `unanswered`, `wrong`,
    `percent`, `status`, `wrong_ids`, `game_over` (wrong >= lives), `pool_exhausted`, `visit`,
    `extend`; `finalize` (truncate dynamic modes to visited/answered, filter flags);
    `summary`, `results`, `answer_records`, `exam_record` (kind revision/exam, score rounded 2,
    duration rounded 1, config JSON without pool); `to_state`/`from_state` (drop questions missing
    or with changed option count, remap flags, keep remaining that exist, restore elapsed/visited);
    `from_record` (locate by fingerprint then qnum without fp, invalid order fallback to identity,
    invalid chosen -> None, missing count, finalized); `retry_config` (wrong+unanswered pool,
    mode restricted to standard/timed/practice/sequential else standard, revision true,
    source 'retry', label).
* **Required Flutter**: plain Dart classes/records mirroring every field and rule; injectable RNG
  for deterministic tests; JSON snapshots byte-compatible with existing `session_state.data` and
  `exams.config`; monotonic clock via `Stopwatch`.
* **Dependencies**: none beyond Dart SDK and parser `parse_ranges`.
* **Priority**: P0.
* **Testing**: port all engine tests from `tests/test_core.py`; snapshot JSON compatibility tests
  using real rows saved by the Python app; property tests for score/answer invariants; fixed-seed
  tests for shuffle/sample semantics (Dart RNG differs; assert invariants not exact order, except
  sequential).

### 3.5 Revision rules (`revision.py`)
* **Original**: `SOURCES` (6 keys with SQL where clauses), `counts`, `counts_by_pdf`, `questions`
  (union where, order `times_wrong DESC, qnum` or qnum), `pool` (intersect with bank),
  `make_config` (source first key or 'revision', label joined names), `clear_mistake`.
* **Required Flutter**: equivalent Drift queries or SQL; same filters and ordering; same config
  construction.
* **Dependencies**: Drift/DAO.
* **Priority**: P1.
* **Testing**: port revision tests; ordering; stale/removed exclusion.

### 3.6 Statistics (`exam_stats.py`)
* **Original**: `overview(db, pdf_id, days)` (exams, questions, answered=correct+wrong, accuracy,
  avg_score, best, time), `recent_exams` (oldest->newest, limit), `daily(days=30)` (zero-filled
  calendar days using `date.today()`, `substr(finished_at,1,10)`), `per_pdf` (coalesce name,
  " (removed)" suffix, includes removed PDFs), formatters `fmt_duration` (`1h 05m`, `5m 03s`, `7s`),
  `fmt_clock` (`h:mm:ss` / `mm:ss`), `fmt_pct` (`–` for None, one decimal).
* **Required Flutter**: same SQL/aggregation with Dart date arithmetic; identical formatting.
* **Dependencies**: Drift/SQLite.
* **Priority**: P1.
* **Testing**: port stats tests; formatting table tests; day-boundary tests; timezone assumption
  (local ISO timestamps) documented.

### 3.7 Export (`export.py`)
* **PDF report**: `get_font` candidate lists (Windows/macOS/Linux TTF names, user font dirs added in
  earlier task), `load_default` fallback; A4 150 dpi `1240x1754`, margins 90, colours; `_Pager`
  (new page, ensure, word wrap incl. forced split for long words, text, rule); `_layout_blocks`
  (text wrap, image scale to width, max height `PAGE_H-2*MARGIN-200`); `_draw_laid`;
  `_selected(all/wrong/marked)`; `export_results_pdf` layout: title, PDF name, mode/date/time,
  rule, score colour thresholds (70/50), counts, filter note, per-question header with verdict and
  marked, stem blocks, option rounded boxes with letter, correct/chosen colouring, answer tags,
  optional note, footer "Exam Trainer" + "Page n / total", save via Pillow PDF writer; returns page
  count.
* **CSV**: `export_history_csv` (11 columns, utf-8-sig), `export_stats_csv` (Overall / 7 / 30
  blocks, per-PDF table, daily 30 table).
* **JSON**: `export_bank_json` (source, exported timestamp, question_count, questions with number,
  text, options incl. has_image, stem image count, optional `user` block from qstates; atomic write).
* **Clipboard text**: `numbers_text` (sorted comma list), `results_text` (title, mode/time, score,
  counts, wrong/unanswered numbers), `default_filename(prefix, ext)`.
* **Required Flutter**: `ReportPdfExporter` generating a PDF with the same content/sections and
  colour semantics; decide vector text vs raster (recommended: vector via `pdf` package with bundled
  Noto Sans for Azerbaijani glyphs; document as an output-format change approved because content is
  preserved); identical CSV headers/rows/UTF-8 BOM; JSON structure/timestamp format; clipboard text
  identical; default filenames identical.
* **Dependencies**: `pdf` package + bundled TTF asset; `dart:convert`, `csv` or manual writer,
  file APIs, gzip none.
* **Priority**: P0 for PDF results, P1 for CSV/JSON.
* **Testing**: golden tests of generated text content; parse generated PDF and check strings/pages;
  Azerbaijani glyph test; CSV byte/row tests; JSON schema test; long-word wrap and page-break unit
  tests; clipboard format tests.

### 3.8 Settings, state and persistence
* **Settings keys and defaults** (`config.DEFAULT_SETTINGS`): `theme='light'`,
  `font_size=12` (range 9–20), `fullscreen_exams=false`, `confirm_finish=true`,
  `default_mode='standard'`, `default_count=30`, `default_shuffle=false`,
  `autosave_sessions=true`, `seen_help=false`, `last_pdf_id=null`, `last_range=''`,
  `legacy_imported=false`.
* **Legacy import** (`App._import_legacy_settings`): one-time read of `~/.exam_trainer.json`;
  maps `dark`->theme, `count`->default_count, `shuffle`->default_shuffle, `range`->last_range,
  `seen_help`; `practice` true -> `default_mode='practice'`; stores `file` for auto-import after
  900 ms; sets `legacy_imported`. File is not modified.
* **Data directory** (`config.data_dir`): `EXAM_TRAINER_DATA` env; else `ROOT/data` when
  `portable.flag` exists next to program; else per OS (`%APPDATA%/ExamTrainer`; macOS
  `~/Library/Application Support/ExamTrainer` with fallback to `~/.local/share/ExamTrainer` if it
  exists and new dir does not; Linux `$XDG_DATA_HOME` or `~/.local/share` + `/ExamTrainer`).
  `Paths`: `exam_trainer.db`, `cache/`, `backups/`.
* **App state**: `App` owns settings cache, database, library service, task runner, current screen,
  session, help window, fullscreen/auto-fullscreen flag, busy task, toast timer, sidebar buttons,
  compact flag, resize debounce; `ExamScreen` owns current index, tick job, last save time, rendered
  width, time-over flag, overview window; each list screen owns filter state and bank/rows.
* **Intended Flutter state**: `AppState`/controllers (ChangeNotifier) hold the same state; screen
  controllers are kept in the navigation stack so resizing/rotation does not lose filter/preset/
  exam position; values that survive theme/font change are preserved (Tk `Screen.rebuild` keeps
  instance attributes; Flutter rebuilds must keep controller state).
* **Priority**: P0.
* **Testing**: settings round-trip; v1 JSON import mapping; data_dir branches by platform with
  mocked env/platform; portable flag; legacy macOS fallback; theme/font persistence; state survives
  rebuild/resize.

### 3.9 Database (`database.py`)
Exact schema (SQLite, `PRAGMA user_version=1`, `foreign_keys=ON`, `journal_mode=WAL`):

```sql
CREATE TABLE IF NOT EXISTS settings (key TEXT PRIMARY KEY, value TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS categories (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL UNIQUE COLLATE NOCASE);
CREATE TABLE IF NOT EXISTS pdfs (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    path TEXT NOT NULL, path_key TEXT NOT NULL UNIQUE, name TEXT NOT NULL,
    category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,
    sha256 TEXT, size INTEGER, mtime REAL,
    q_count INTEGER NOT NULL DEFAULT 0,
    added_at TEXT NOT NULL, last_opened TEXT, removed INTEGER NOT NULL DEFAULT 0);
CREATE TABLE IF NOT EXISTS qstate (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    pdf_id INTEGER NOT NULL REFERENCES pdfs(id),
    fp TEXT NOT NULL, qnum INTEGER, last_qnum INTEGER,
    favorite INTEGER NOT NULL DEFAULT 0, difficult INTEGER NOT NULL DEFAULT 0,
    marked INTEGER NOT NULL DEFAULT 0, note TEXT NOT NULL DEFAULT '',
    times_wrong INTEGER NOT NULL DEFAULT 0, times_correct INTEGER NOT NULL DEFAULT 0,
    times_skipped INTEGER NOT NULL DEFAULT 0,
    in_mistakes INTEGER NOT NULL DEFAULT 0, in_skipped INTEGER NOT NULL DEFAULT 0,
    last_result TEXT, last_seen TEXT, last_wrong TEXT,
    stale INTEGER NOT NULL DEFAULT 0, updated_at TEXT,
    UNIQUE (pdf_id, fp));
CREATE INDEX IF NOT EXISTS idx_qstate_num ON qstate(pdf_id, qnum);
CREATE TABLE IF NOT EXISTS exams (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    pdf_id INTEGER, pdf_name TEXT NOT NULL, mode TEXT NOT NULL,
    kind TEXT NOT NULL DEFAULT 'exam', source TEXT,
    started_at TEXT, finished_at TEXT NOT NULL,
    n_questions INTEGER NOT NULL, correct INTEGER NOT NULL, wrong INTEGER NOT NULL,
    unanswered INTEGER NOT NULL, score REAL NOT NULL,
    duration REAL NOT NULL DEFAULT 0, config TEXT);
CREATE INDEX IF NOT EXISTS idx_exams_pdf ON exams(pdf_id);
CREATE INDEX IF NOT EXISTS idx_exams_finished ON exams(finished_at);
CREATE TABLE IF NOT EXISTS exam_answers (
    exam_id INTEGER NOT NULL REFERENCES exams(id) ON DELETE CASCADE,
    pos INTEGER NOT NULL, qnum INTEGER NOT NULL, fp TEXT, chosen INTEGER,
    correct INTEGER NOT NULL DEFAULT 0, flagged INTEGER NOT NULL DEFAULT 0,
    opt_order TEXT, PRIMARY KEY (exam_id, pos));
CREATE TABLE IF NOT EXISTS session_state (
    id INTEGER PRIMARY KEY CHECK (id = 1), data TEXT NOT NULL, updated_at TEXT NOT NULL);
```

* **Operations**:
  * Infrastructure: numbered migrations list with backup before each migration (`cur > 0`);
    `LATEST=1`; reject `user_version > LATEST` with exact message; `backup(tag, keep=15)` using
    SQLite online backup API, names `exam_trainer-YYYYMMDD-HHMMSS-tag.db`, prune oldest beyond 15;
    `auto_backup()` at most one per day only when exams or qstate exist, tag `auto`; thread lock.
  * Settings: JSON-encoded values (`get_setting`, `set_setting` upsert, `all_settings`).
  * Categories: list with PDF counts (exclude removed), add (trim, max 60, case-insensitive unique),
    rename (duplicate error), delete (PDFs become uncategorised).
  * PDFs: `add_pdf` upsert by `path_key` (`normcase(abspath)`), `get_pdf` (with category name),
    `pdf_by_path`, `pdfs_by_sha`, `list_pdfs` (removed/category incl. 0=uncategorised/search LIKE),
    `recent_pdfs`, `update_pdf` (whitelist fields, updates `path_key`), `remove_pdf` (soft delete).
  * Question state: `reconcile_questions` (fingerprint match; stale + `last_qnum`, restore, moved),
    `qstates`, `get_q`, `set_q_field` (flags or note; note trimmed max 5000; upsert row),
    `record_results` (correct/skipped/wrong transitions; revision clears `in_mistakes`; marked;
    last_result/last_seen/last_wrong/times counters), `list_q` (non-stale, non-removed, custom
    where/order).
  * Exams: `save_exam` transactional (exam + answers; booleans as 0/1; `opt_order` JSON),
    `list_exams` (pdf/limit/since, newest first), `get_exam`, `exam_answers`, `delete_exam`,
    `clear_history` (backup `before-clear-history`, delete answers + exams).
  * Snapshot: `save_state` single row `id=1` JSON; `load_state` (None on bad JSON);
    `clear_state`.
* **Required Flutter**: Drift database opening the **same file** and schema, with `user_version`
  kept as app schema version via a custom `MigrationStrategy`/`onCreate`/`onUpgrade`; exactly the
  same DDL constraints (`COLLATE NOCASE`, `CHECK (id=1)`, foreign keys, indexes); same backup
  procedure and naming; same JSON encoding in `settings.value`, `exams.config`, `opt_order`,
  `session_state.data`; no implicit deletion; same error messages.
* **Dependencies**: `drift`, SQLite bindings (`sqlite3_flutter_libs` or platform SQLite — verify),
  `path`, `path_provider`, file system.
* **Priority**: P0.
* **Testing**: open a DB created by the Python app and read every table; round-trip writes read by
  the Python app; migrations from empty and from existing v1; reject newer version; backup file
  integrity and pruning; foreign key cascade; WAL; note limits; reconcile scenarios; snapshot
  single-row guard.

### 3.10 Background tasks (`tasks.py`)
* **Original**: `Task` (cancel event), `TaskRunner` (daemon thread, progress throttled to 50 ms or
  fraction >=1, queue polled every 60 ms on Tk thread, callbacks only on UI thread, cancel raises
  `CancelledError` in worker; single active task enforced by `App.run_task`; status bar progress +
  Cancel button + watch cursor).
* **Required Flutter**: `TaskService` using isolates/compute for parse/hash/export, progress stream
  throttled, cancellable, single active task, UI shows progress indicator + Cancel; callbacks on
  main isolate; no UI work in isolates (images decoded/transferred appropriately).
* **Dependencies**: `Isolate`, `StreamController`.
* **Priority**: P0.
* **Testing**: progress ordering, cancellation, error delivery, single-task rejection, no leaked
  isolates, cancellation during PDF parse/export.

### 3.11 UI infrastructure (widgets, theme, charts)
* **Original**:
  * `ui/theme.py`: `LIGHT`, `DARK` palettes (exact hex values), `Fonts` named fonts derived from
    base size (bold, h2=size+2, title=size+10, score=size+14, small=max(8,size-3),
    key=max(8,size-1)), `apply_style` ttk clam styles; **Phase 1 fix**: `focuscolor=P['accent']`
    (was `P['bg']`).
  * `ui/widgets.py`: `make_scroll` (vertical canvas + frame), `card`, `label`, `heading`, `badge`,
    `chip`, `stat_card`, `FlowFrame` (equal columns by min width), `empty_state`, `make_tree`
    (vertical scroll only), `add_blocks` (text wrap; image scaled 0.75, shrunk to wrap),
    `option_row` (states, letter badge, hover, click binding to all children), `question_card`,
    `NoteDialog`, `edit_note`.
  * `ui/charts.py`: `ChartCanvas` bar/line chart, grid 5 lines, nice max (1/2/5/10), label step by
    width, empty text, 8 pt axis fonts (audit U-10).
  * `ui/base.py`: `Screen` build/rebuild/wrap (`max(420, width-150)`), `on_close`.
  * `ui/screens.py`: registry.
* **Required Flutter**: `AppTheme` light/dark (same hex values; contrast failures from audit A-3 to
  be corrected while keeping the palette identity, target WCAG AA); text theme scaled from base
  size with same offsets and 9–20 clamp; shared widgets (`AppCard`, `StatCard`, `FlowGrid`,
  `EmptyState`, `OptionRow`, `QuestionCard`, `PagedTable`/`AdaptiveTable`, `Chart`); Material icons
  (no emoji-only affordances, fix U-1); visible focus ring; minimum touch targets 48 dp; semantics
  labels; charts scale with text scale.
* **Dependencies**: Flutter SDK, Material 3 widgets, bundled font asset (Azerbaijani glyphs).
* **Priority**: P0 (theme, cards, option row), P1 (charts, adaptive table, flow grid).
* **Testing**: palette/contrast unit tests; text-style scale tests; widget tests for option row
  states, focus ring, touch target; flow grid layout at breakpoints; chart goldens.

---

## 4. Application workflows

| ID | Workflow | Steps / state changes | Priority | Testing |
|---|---|---|---|---|
| W-01 First run | Launch -> Home (empty library) -> New exam -> Browse -> PDF imported into library -> bank loaded -> configure -> Start -> Exam -> Finish -> Results. Help opens once (`seen_help` false -> true) | P0 | Fresh DB integration test on all targets; snapshot guard not triggered (no snapshot) |
| W-02 Legacy upgrade from v1 | Existing `~/.exam_trainer.json` imported once; last file imported into library after 900 ms; practice->mode; seen_help respected | P1 | Unit test with fixture JSON; desktop integration |
| W-03 Import PDFs | Picker (multi) -> TaskRunner prepare each with combined progress -> register each -> messages (errors dialog / multi info / single toast) -> on_done selects/refreshes | P0 | Port library/import tests; errors for non-PDF/corrupt/missing; cancel |
| W-04 Changed/moved/renumbered PDF | Open bank -> prepare -> `complete_open` -> report dialog if changes -> notes/stats follow fingerprint; stale hidden/restorable; relink from Library | P1 | Existing + new tests for relink and cache invalidation |
| W-05 Start exam with saved snapshot | Any entry to `start_exam` -> if snapshot exists prompt Resume/Discard/Cancel (Phase 1); Resume restores via `from_state`; Discard clears then starts; Cancel keeps snapshot and stays | P0 | Integration tests (added in `tests/test_ui_smoke.py::test_11`), Dart port |
| W-06 Running exam | Answer, navigate, mark, star, difficult, note, overview jump, timer, autosave, practice/survival lock, endless extend, survival game over | P0 | Mode tests, autosave tests, timer, keyboard, lifecycle |
| W-07 Leave/pause/resume | Exit or navigate away -> 3-way prompt; Yes pause+save; No discard+clear; Cancel stay; Resume from Home; app close during exam pauses and saves; invalid snapshot on resume clears + warning | P0 | Integration tests, corrupt snapshot tests |
| W-08 Finish/review | Finish (confirm if unanswered unless endless/survival/time-up) -> finalize -> save exam+answers -> record_results -> clear snapshot -> Results; filter; retry wrong; review from History; delete exam | P0 | Engine + integration tests; history review; deletion |
| W-09 Revision/bookmarks | Filters -> previews -> QuestionViewer -> select rows -> Practise these (preset) -> Setup -> Exam revision flag; clear mistake / unbookmark | P1 | Flow tests port |
| W-10 Library management | Add, rename, categorise, category CRUD, re-read (no cache), locate, export JSON, remove (soft delete) | P1 | Flow tests |
| W-11 Statistics/export | Stats computed from exams; 7/30 switch; CSV; PDF report for all/wrong/marked; history CSV; JSON bank | P1 | Content tests, inclusion tests |
| W-12 Theme/font/fullscreen/help | F2/settings apply theme (rebuilds screens and help), Ctrl+/− font size 9–20, F11/fullscreen_exams auto-enter and auto-leave, F1 help single instance | P1 | Widget/integration tests; macOS Cmd variants |
| W-13 Backups | Daily auto backup (only when data exists), manual backup, backup before migration/history clear, keep 15 | P1 | DB tests |

---

## 5. Platform-specific dependencies (original)

| Area | Original implementation | Platform notes | Flutter replacement candidate |
|---|---|---|---|
| GUI toolkit | Tkinter/ttk `clam`, `tk.Canvas`, `tk.Text`, `ttk.Treeview`, `ttk.Notebook` | Desktop only; no Android/iOS | Flutter Material widgets; `CustomPainter` for charts |
| Images in UI | `Pillow` + `PIL.ImageTk.PhotoImage`; LANCZOS resize | Desktop | PDFium rendered pages -> `ui.Image`/`RawImage`; `image` package for crop/resize if needed |
| PDF text/layout extraction | `pdfplumber` (pdfminer.six) `extract_text_lines`, `page.images` | Pure Python | PDFium C API via FFI (char boxes, rects, image objects) — **must be verified for line reconstruction parity** |
| PDF rendering | `pypdfium2` `PdfDocument`, `render(scale=SCALE).to_pil()` | Desktop wheels | PDFium binaries via `pdfrx`/FFI — verify Android/iOS/desktop |
| Database | Python `sqlite3` (stdlib), WAL, online backup API | All desktop | Drift + SQLite native library per platform |
| Hashing/compression | `hashlib`, `gzip`, `json` | stdlib | `crypto`, `dart:io` GZipCodec, `dart:convert` |
| Threads | `threading` + `queue` + `root.after` polling | Desktop | `Isolate` + `StreamController`/`compute` |
| File dialogs | `tkinter.filedialog` | Native per OS | `file_selector` (verify Android/iOS) or `file_picker` |
| Prompts | `tkinter.messagebox`, `simpledialog` | Native per OS | Themed `showDialog` + text-field dialogs |
| Clipboard | `tk.clipboard_clear/append` | X11 may lose clipboard on exit | `Clipboard` (`services.dart`); mobile note about Android clipboard |
| Open data folder | `os.startfile` (Win), `open` (mac), `xdg-open` (Linux) | Desktop | `url_launcher` or platform channel; fallback dialog with path |
| High-DPI | `ctypes windll.shcore.SetProcessDpiAwareness(1)` on Windows | Windows only; Tk scaling elsewhere | Flutter engine DPI handling; verify desktop scaling |
| Fullscreen | `attributes('-fullscreen')` + custom auto-flag | Desktop | `window_manager` (desktop); full-screen routes on mobile |
| Window sizing | `geometry('1180x800')`, `minsize(760,560)`, dialogs fixed sizes | Audit U-2/P-1 | `window_manager` min/initial size clamped to work area; responsive layouts |
| Fonts (UI) | Named Tk fonts from default family | Emoji font needed for icons | Bundle Noto Sans (Latin ext/IPA) + Material Icons; no emoji-only content |
| Fonts (PDF export) | `_FONT_CANDIDATES` per OS + user dirs; Pillow `ImageFont`; fallback default | Audit A-5 | Bundle Noto Sans Regular/Bold TTF assets with `pdf` package; verify `ə ğ ı ö ş ü ç Ə` |
| PDF generation | Pillow `Image.new`/`ImageDraw`/`save('PDF')` (raster pages) | Desktop | `pdf` package (vector, selectable text) — content parity; format change documented |
| CSV | `csv` + `utf-8-sig` | Excel BOM | manual CSV writer or `csv` package + BOM bytes |
| Settings file (v1) | `~/.exam_trainer.json` | Desktop | `path_provider`/home dir; same path on desktop |
| Data location | `config.data_dir()` (env, portable flag, APPDATA/Application Support/XDG) | Desktop | Custom resolver with same paths on desktop; app support dir on Android/iOS |
| Build/packaging | PyInstaller (`build.py`, `build.bat`, `build.sh`), launchers `run.*` | Audit PC-1..PC-4 | Flutter build per platform (MSI/EXE, DMG/APP, Linux tar/AppImage, AAB/APK, IPA); signing/notarization |
| CI | GitHub Actions matrix (Ubuntu/Windows/macOS) | Existing workflow | Flutter analyze/test matrix + platform builds on runners (macOS runner for iOS) |

---

## 6. Migration priority summary

* **P0 (foundation + core parity)**: database/Drift compatibility, parser + Bank parity, Library
  service, exam engine, snapshot guard, App state/settings, theme + shared widgets, Home, Setup with
  Browse/import, Exam + Overview + Note dialog + leave/guard dialogs, Results + PDF export, adaptive
  shell/navigation.
* **P1 (full feature parity)**: Library management, Revision, Bookmarks, History, Statistics +
  charts, Settings, Help, QuestionViewer, Category dialog, CSV/JSON exports, backups, v1 legacy
  import, fullscreen/font/theme controls.
* **P2 (polish and audit fixes)**: contrast corrections, chart font scaling, focus/touch/keyboard
  refinements, large-bank performance, lazy results list, hover/tooltips on desktop, window size
  clamping, remembered scroll positions.
* **P3 (optional)**: desktop-only shortcuts beyond parity, launcher scripts for Flutter build.

No component may be dropped. The PDF parser functions and database schema compatibility are hard
constraints; any deviation requires a written decision in `FLUTTER_MIGRATION_PLAN.md`.
