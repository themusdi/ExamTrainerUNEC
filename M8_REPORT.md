# M8 Report - Library + Revision + Bookmarks + History

Date: 2026-12-27
Scope: M8 from `FLUTTER_MIGRATION_PLAN.md`; behavior reference: the Python application
(`ui/library_screen.py`, `ui/revision_screen.py`, `ui/history_screen.py`, `ui/dialogs.py`,
`ui/app.py`, `database.py`, `export.py`), `FEATURE_INVENTORY.md` and `RESPONSIVE_UI_SPEC.md`.
The Python reference sources were not modified. No functionality beyond the original Python
features was added.

## Implemented functionality

1. **Library** (`flutter/lib/ui/screens/library_screen.dart`,
   `flutter/lib/controllers/library_controller.dart`): complete replacement of the M8
   placeholder.
   - Toolbar: Add PDF(s)…, Export JSON…, category dropdown, Manage categories….
   - Search with a 250 ms debounce; All categories / Uncategorised / category filter;
     Recently opened card; Python empty-library and "Nothing matches" states.
   - Rows show name, category, question count, size, last opened, file status (`✔ file OK`,
     `✘ file not found`, `⚠ changed on disk - re-checked when opened`) and the stored path.
   - Row actions: Open (loads the PDF/question bank, handles missing or moved files with the
     Python messages), re-read questions, locate file again (file picker plus hash check),
     rename (trimmed, clipped to 120 characters), set category, create a new category, export
     JSON, remove from library with the Python confirmation. Remove is a soft delete: the PDF
     file, history, notes, statistics and bookmarks remain and return when the file is added
     again.
   - `add=true` route argument opens the file picker automatically after 150 ms; used by the
     Library empty state and by History/Revision/Bookmarks when the library is empty.
   - Category management follows Python: rename categories, forget empty categories, safe
     assignment when a category was removed.
   - Duplicate/invalid imports, missing files and cancelled imports are reported through the
     existing import service and Python info/error texts.
2. **Revision and Bookmarks** (`flutter/lib/ui/screens/question_list_screen.dart`,
   `flutter/lib/controllers/question_list_controller.dart`,
   `revision_screen.dart`, `bookmarks_screen.dart`): shared question-list scaffold.
   - PDF dropdown with `All PDFs` first, default `pdf_id` route argument or `last_pdf_id`, else
     the first PDF; choosing All PDFs shows rows across PDFs.
   - Source checkboxes with Python labels and counts. Revision: Active mistakes, Unanswered,
     Marked for review, Difficult (defaults: mistakes + skipped). Bookmarks: Favourites,
     Difficult, With notes (all on by default).
   - Most-missed sort toggle; selected-row count; `AdaptiveTable` on desktop and cards on
     phones; loading and error states; empty-library state with Add PDF(s)… to Library;
     Python empty-list messages.
   - Flags string (`★`, `✘`, `🔥`, `⚑`, `?`, etc.), 60-code-point note preview, ordering
     (most-missed first, then PDF name and question number; or input order) match Python.
   - Viewer opens through the real `QuestionBank` and shared question viewer; unavailable
     questions and invalid references are reported without breaking the list.
   - Revision: Remove selected from mistake lists (confirmation; statistics stay) and Start
     revision exam with the selected sources/PDF.
   - Bookmarks: Remove bookmarks of selected (clears favourite/difficult flags; notes stay)
     and Start exam preset.
   - State changes persist in `qstate` and are re-read from SQLite, so bookmarks, difficult
     flags, notes and revision lists stay consistent across screens, sessions and restarts.
3. **History** (`flutter/lib/ui/screens/history_screen.dart`,
   `flutter/lib/controllers/history_controller.dart`): complete replacement of the M8
   placeholder and the real target of the Results `← History` action.
   - Empty state (`No exams yet`) with Start an exam → Setup.
   - PDF filter including PDFs removed from the library (Python behaviour).
   - Newest-first records with the Python columns Date, PDF, Mode, Questions, Correct, Wrong,
     Unanswered, Score, Time in a table on desktop and cards on phones.
   - Review opens Results in review mode from the saved exam record. Missing PDFs, deleted
     PDFs and "questions gone" show the Python messages; invalid records do not crash.
   - Export history CSV… with `CSV (Excel)`, UTF-8 BOM, Python headers, score/time formatting
     and `Exported N exams to filename` info.
   - Delete exam with the Python confirmation; history reloads after return from review or
     after delete.
4. **Viewer data** (`flutter/lib/services/viewer_data.dart`): maps the current bank, question
   state and database state into `QuestionViewerData` for the existing viewer.
5. **Routing** (`flutter/lib/app/app_router.dart`): passes `LibraryArgs` to `/library` and
   `QuestionListArgs` to `/revision` and `/bookmarks`; History stays on `/history`.
6. **Strings** (`flutter/lib/ui/strings.dart`): all M8 titles, subtitles, statuses, empty
   states, dialogs, confirmations, column headers, info and toast texts copied from Python.
7. **Python reference** (`flutter/tool/m8/make_m8_reference.py`,
   `flutter/test/fixtures/m8/m8_reference.json`): generated from the unmodified Python
   modules, database schema and UI constants.

## Files created and modified

Created:

- `flutter/lib/controllers/library_controller.dart`
- `flutter/lib/controllers/question_list_controller.dart`
- `flutter/lib/controllers/history_controller.dart`
- `flutter/lib/services/viewer_data.dart`
- `flutter/lib/ui/screens/question_list_screen.dart`
- `flutter/test/m8_test_utils.dart`
- `flutter/test/services/m8_controllers_test.dart`
- `flutter/test/services/m8_python_parity_test.dart`
- `flutter/test/ui/m8_library_test.dart`
- `flutter/test/ui/m8_revision_test.dart`
- `flutter/test/ui/m8_history_test.dart`
- `flutter/test/ui/m8_responsive_test.dart`
- `flutter/tool/m8/make_m8_reference.py`
- `flutter/test/fixtures/m8/m8_reference.json`
- `M8_REPORT.md`

Modified:

- `flutter/lib/ui/screens/library_screen.dart` (placeholder replaced)
- `flutter/lib/ui/screens/revision_screen.dart` (placeholder replaced)
- `flutter/lib/ui/screens/bookmarks_screen.dart` (placeholder replaced)
- `flutter/lib/ui/screens/history_screen.dart` (placeholder replaced)
- `flutter/lib/ui/strings.dart` (M8 strings)
- `flutter/lib/app/app_router.dart` (M8 route arguments)
- `FLUTTER_MIGRATION_LOG.md` (M8 section; earlier sections and open QA items kept)

No other existing Flutter service, DAO, database table or widget was changed. Existing
`FileService`, `LibraryService`, `PdfDao`, `CategoriesDao`, `QStateDao`, `ExamsDao`,
`RevisionService`, JSON/CSV exporters, file pickers, `AdaptiveTable`, question viewer,
`QuestionBank` and `ExamFlowController` are reused.

## Test results

- `flutter analyze`: **No issues found** (0 issues).
- `dart format --output=none --set-exit-if-changed lib test tool`: **153 files, 0 changed**.
- `flutter test` (full suite): **572 tests passed, 2 skipped**; the 2 skipped tests are the
  existing large-bank performance test that skips when its generated 1500-page fixture is
  missing. The M8 tests are **70** new tests:
  - `test/services/m8_controllers_test.dart`: 19 tests (controllers, persistence, restart
    recovery, import/remove, search/filter, viewer mapping, history operations).
  - `test/ui/m8_library_test.dart`: 17 tests (library UI flows, dialogs, empty states,
    categories, import, remove, reopen, exports).
  - `test/ui/m8_revision_test.dart`: 12 tests (Revision and Bookmarks lists, selection,
    persistence, viewer, clear/unbookmark, presets, empty-library navigation).
  - `test/ui/m8_history_test.dart`: 10 tests (empty state, order, filters, review, missing
    PDF/questions, CSV export, delete, Results link).
  - `test/ui/m8_responsive_test.dart`: 7 tests (320 dp phone, phone landscape, tablet, desktop;
    scrolling, 48 dp touch targets, Tab focus through Revision controls, narrow rename/category
    dialogs without overflow).
  - `test/services/m8_python_parity_test.dart`: 5 tests (Python constants, labels, counts,
    rows, flags, notes, size formatting, history rows and CSV text).
- M8-only run: 70 tests passed across the 6 files above.
- Test coverage requested for M8: library load/import/remove/reopen; search/category/empty
  states; bookmark create/remove/persist/reload and viewer navigation; revision selection,
  clearing mistakes and state; history records, order, details, missing records; database
  consistency and restart recovery; responsive flows; Python reference comparisons.
- No commit or push was made. Changes remain in the worktree.

## Python compatibility verification

The fixture `flutter/test/fixtures/m8/m8_reference.json` is generated once from the unmodified
Python code with `python3 flutter/tool/m8/make_m8_reference.py`. Dart tests compare Flutter
strings, controllers, queries and exports against it:

- Revision: title, subtitle, source ids `mistakes/skipped/marked/difficult`, defaults
  `mistakes/skipped`, labels, empty state (`🎉`, `No questions on these lists`,
  `Mistakes and unanswered questions appear here after your exams`), clear button and
  confirmation, select/choose-PDF messages.
- Bookmarks: title, subtitle, sources `favorite/difficult/notes`, defaults, labels, empty
  state, unbookmark button and confirmation.
- Query rows: `Alpha` rows with flags `★✘`, `🔥⚑?`, `★`, times wrong/correct, note preview
  cut at 60 characters; Most-missed ordering `q3, q1, q2`; plain ordering `q1, q2, q3`;
  All-PDFs rows include Beta; Bookmarks rows match the Python query.
- PDF flag text: `Alpha   (8 flagged)` where Python sums all flag sources, and plain `Alpha`
  for zero.
- Library: title, subtitle, All categories, Uncategorised, empty title/message, Add PDF(s)…,
  Nothing matches, Recently opened, file statuses, size cases (0, 500, 1024, 2047, 2048,
  1572864 bytes), remove title/message, re-read result, locate message, export error/result
  strings, meta format `40 questions   ·   1.5 MB   ·   last opened: never`, and list rows
  (name, category, question count, size text).
- History: title, subtitle, empty state, Start an exam, PDF-gone and questions-gone messages,
  select-first, delete title/message, export title/type and exported text, column headers,
  newest-first rows, Alpha-only filter rows, PDF names including removed PDFs, and the full
  CSV text (BOM, CRLF, `Date,PDF,Mode,Kind,Questions,Correct,Wrong,Unanswered,Score %,
  Time (seconds),Time`).
- Actual Flutter query/controller outputs are compared directly with the fixture for
  Revision ordering, Most-missed, Bookmarks rows and History CSV; History UI text is checked
  against the fixture rows.
- Deliberate differences: Flutter uses platform file pickers and the app documents-folder
  fallback instead of Tk `filedialog`; invalid/missing references fail safely with the Python
  messages instead of raising; visual layout uses Flutter widgets and the shared adaptive
  table/cards instead of Tk.

## Known limitations and unverified behavior

- **Not viewed or run on physical devices.** The M8 screens were exercised with widget tests
  at simulated phone/tablet/desktop sizes; no real-device screenshots or manual pass were done.
  Real file pickers for Add PDF(s)…, Locate file again and the JSON/CSV export save dialog
  (`file_selector`) were not exercised on hardware; tests inject pickers and temp paths. The
  app's font fallback for symbols such as `★`, `🔥`, `⚑`, `✔`, `✘` was not re-checked on a
  device (bundled test fonts lack some glyphs, as documented in M7).
- **PDF viewer and bank loading on large real PDFs.** Viewer opening is tested with fixture
  PDFs and the real `QuestionBank`/viewer; performance and rendering of very large PDF pages,
  images and the PDFium build per platform are not measured here and remain part of
  carry-forward platform testing.
- **Keyboard/touch.** Tab focus and 48 dp touch targets are covered by simulated widget tests
  for Revision; full keyboard navigation and touch behaviour of every M8 dialog and table on
  real phones/desktops still needs a manual pass.
- **Python fixture is static.** It was generated once from Python and does not run Python
  during Flutter tests; behaviour beyond the fixture is covered by Dart tests.
- **Carry-forward open QA items** remain visible in `FLUTTER_MIGRATION_LOG.md`: real
  v1 → v2 database migration/backup recovery verification, pixel-level comparison of PDF
  reports with the Python Pillow output, platform-specific PDFium builds/device testing, and
  unrelated platform verification. The M7 "History link target" item is resolved: the Results
  `← History` action now opens the real History screen.
- The worktree also contains pre-existing modifications outside `flutter/` and docs that were
  not made in M8.

## Remaining migration milestones

- **M9 - Statistics + Settings + Help**: statistics screen/charts, settings, data operations
  (backup, open folder, clear history), help dialog, legacy import.
- **M10 - Platform hardening + release**: safe areas, Android back handling, iOS lifecycle,
  desktop window minimum size/clamping, signing/notarization, store metadata, manual test
  matrix per `RESPONSIVE_UI_SPEC.md`, real-device stress tests, upgrade test with
  Python-created data and rollback path.
