# M7 Report - Results + Review + PDF export

Date: 2026-12-26
Scope: M7 from `FLUTTER_MIGRATION_PLAN.md`; behavior reference: Python application
(`ui/results_screen.py`, `ui/app.py` finish/retry, `exam_engine.py`, `export.py`),
`FEATURE_INVENTORY.md` S-04 and `RESPONSIVE_UI_SPEC.md` 2.4. No new functionality was introduced
beyond the original Python Results/Review behavior; the Python reference sources were not
modified.

## Implemented functionality

1. **Results screen** (`flutter/lib/ui/screens/results_screen.dart`): shell screen with no
   selected navigation destination; score ring (size scales with text, Python `:.0f` ring text,
   ok/warn/bad colour at 70/50), `{correct} / {n} correct` title, `{pdf}  ·  {Mode} mode`
   (+ `  ·  review` in review mode) subtitle, stat tiles (Correct, Wrong, Unanswered, Time) in a
   2x2 phone / 1x4 desktop grid, missing-question warning, action bar (History for review, New
   exam, Retry wrong / unanswered, Copy numbers, Copy summary, Export PDF…), info label, Show
   filters (All / Wrong / Unanswered / Marked ⚑ with counts), lazy question list, loading state
   and unavailable fallback with Home.
2. **Review cards**: verdict headers exactly as Python (`1.   (#2)   ✔ correct` plus
   `   ⚑ marked`), read-only options A-H with the Python colours (correct green, chosen wrong red,
   others normal) in the session's display order, image/text blocks from the real bank,
   `⚑ marked`, note line under the options, favourite star and Hard/Note tools.
3. **Tools and notes**: favourite, difficult and note edits use `qstate` (`pdfId` + fingerprint),
   persist in SQLite and reload after every change; the note dialog opens with `Note for question
   #N`, saves trimmed text, deletes with `Delete note`, ignores Cancel/Escape; tools are safe
   no-ops when the session has no PDF id.
4. **Actions**: Copy numbers and Copy summary write the exact Python clipboard texts and show the
   Python info label; Retry builds a revision exam from wrong + unanswered questions via
   `retryConfig` and `ExamFlowController.startFromSetup`, with the same unfinished-exam guard
   (Cancel / Discard / Resume) and navigation to `/exam`; Retry and Copy numbers are disabled when
   nothing is wrong or unanswered.
5. **PDF export**: save picker abstraction (`FileSavePicker` / `FileSaveService` using
   `file_selector.getSaveLocation` with app-documents fallback), suggested name
   `exam-results-YYYYMMDD-HHMM.pdf`, app task progress (`Creating the PDF report…`), the active
   filter mapped to the report selection (Unanswered → wrong), non-stale notes, stored summary in
   review, `finished = session.started_at` (Python quirk), `PDF saved` info and
   `Saved {basename} ({pages} pages)` toast; busy toast, `Cancelled.` toast and error dialog.
6. **Handoff**: finishing an exam saves the exam/answers/qstate, clears the snapshot, records
   `lastFinishedExamId` / `lastFinishedSession` and navigates to `/results` with
   `ResultsArgs(session, examId)`. Opening `/results` without arguments consumes the handoff;
   without session/database/flow it shows `No exam results to show.` and `Go to Home`.
7. **Shell and navigation**: nullable destination and optional title in `AppShell` /
   `ShellScaffold`; phone bar keeps a valid index (More) with selection visuals suppressed, rail
   `selectedIndex` is null, sidebar shows no selection; Back from Results goes Home; `/results`
   wired in `AppRoutes` and `app_router.dart`.
8. **Python rounding parity**: exact IEEE-754 half-even `pyFixed` in `formatters.dart`; ring text
   and `fmtPct` use it (Dart's default rounds ties away from zero).
9. **Dialog fit**: note dialog uses the full-screen form on short phones with large text to fit
   the longer Results title, prompt, field and all actions without overflow.

## Files created and modified

Created:

- `flutter/lib/controllers/results_controller.dart` — Results state, filters, question views,
  qstate tools, clipboard/retry texts, export report with notes and progress.
- `flutter/lib/services/file_save_service.dart` — `FileSavePicker` interface and
  `FileSaveService` (`file_selector` with documents-folder fallback).
- `flutter/lib/ui/screens/results_screen.dart` — Results/Review screen UI.
- `flutter/test/m7_test_utils.dart` — `FakeFileSavePicker`, reference session builder,
  `pumpResults`, `tapResults`, `waitForResults`, clipboard mock.
- `flutter/test/controllers/results_controller_test.dart` — 16 controller/parity tests.
- `flutter/test/ui/m7_results_test.dart` — 27 Results UI/flow tests.
- `flutter/test/ui/m7_results_responsive_test.dart` — 13 responsive/edge tests.
- `flutter/test/ui/m7_golden_test.dart` — 2 golden tests.
- `flutter/test/fixtures/results/m7_results_reference.json` — Python-generated reference fixture.
- `flutter/tool/m7/make_results_reference.py` — fixture generator using the unmodified Python
  `exam_engine`, `export` helpers and `ResultsScreen._selected`.
- `flutter/test/ui/goldens/m7_results_light.png` — desktop 1280x900 light golden.
- `flutter/test/ui/goldens/m7_results_phone_dark.png` — phone 390x844 dark golden.
- `M7_REPORT.md` — this report.

Modified:

- `flutter/lib/core/formatters.dart` — `pyFixed` half-even rounding; `fmtPct` uses it.
- `flutter/lib/app/app_state.dart` — optional `fileSavePicker` injection, default
  `FileSaveService`.
- `flutter/lib/ui/strings.dart` — all Results/Review strings (titles, tiles, warning, actions,
  info, toast, filters, verdicts/headers, tools, export, empty/unavailable states, semantics).
- `flutter/lib/ui/shell/app_shell.dart` — nullable destination, optional title, neutral phone
  bar / rail / sidebar on Results, Back to Home.
- `flutter/lib/app/routes.dart`, `flutter/lib/app/app_router.dart` — `/results` route and
  `ResultsArgs` parsing.
- `flutter/lib/ui/screens/exam_screen.dart` — finish navigates to `/results` with `ResultsArgs`.
- `flutter/lib/ui/dialogs/note_dialog.dart` — full-screen on short phones with large text.
- `flutter/test/m5_test_utils.dart` — `fileSavePicker` parameter passed to `AppState`.
- `flutter/test/m6_test_utils.dart` — `textOfKey` also reads a keyed `Text` itself.
- `flutter/test/ui/m6_exam_test.dart` — 7 finish expectations changed from Home to Results
  (handoff, snapshot, DB row and persistence assertions kept).
- `FLUTTER_MIGRATION_LOG.md` — M7 section appended (previous sections and open QA items kept).

## Tests added and results

Commands run from `flutter/`:

- `flutter test`: **502 tests passed, 2 skipped** (the existing large-bank performance test skips
  when its generated 1500-page fixture is missing). M6 had 444 passed / 2 skipped; M7 adds **58**
  passing tests.
- `flutter analyze`: **No issues found**.
- `dart format --output=none --set-exit-if-changed lib test tool`: **clean** (141 files, 0
  changed).

New M7 tests (58):

- `test/controllers/results_controller_test.dart` — 16 tests:
  - Python reference parity for summary, ring text, counts, each filter's selected indices,
    verdicts, headers, clipboard texts, title/subtitle (normal and review);
  - ring rounding/colour cases from the fixture plus `pyFixed` tie cases (12.5, 2.5, 67.5, 0.5,
    12.25, 12.75, 35.714…);
  - stored summary in review mode while the list still comes from the session;
  - PDF-name fallback to the bank name; tools safe with no PDF id;
  - favourite/difficult toggle persistence; note trim/delete/cancel/reload and flag preservation;
  - `Session.fromRecord` with a missing question (fingerprint unknown, qnum fallback, shuffled
    order, flagged question) and empty record;
  - retry revision config, snapshot written, guard cancel/discard, survival/timed mode rules;
  - export report: filter mapping, progress events, `finished = started_at` meta, stored summary,
    non-stale notes only, skipped → wrong and marked selections;
  - `FileSaveService` documents-folder fallback; `defaultFilename` format.
- `test/ui/m7_results_test.dart` — 27 tests:
  - finishing from the Exam screen opens Results with persisted data (header, ring, tiles,
    filter counts, cards, DB row/answers/handoff);
  - `/results` consumed from `lastFinished*` without arguments; unavailable route and Go to Home;
  - history review: stored summary, missing warning, shuffled options, History link and
    navigation; empty record state and disabled Retry/Copy numbers; reopening a saved exam from
    the database in a fresh tree;
  - verdict/option state styling, filters (All/Wrong/Unanswered/Marked), empty filter state,
    shuffled option order and letters, image question rendering (`images_formulas.pdf`);
  - favourite/difficult toggles, note edit/save/cancel/delete/escape, adding a note on another
    question, scroll position preserved after a mid-list note save;
  - Copy numbers/summary clipboard texts and info labels (mocked clipboard), all-correct disabled
    actions, New exam → Setup, Home via sidebar, system Back → Home, Retry direct and with the
    guard, keyboard Tab reaching filters and Enter activating a chip;
  - Export: save dialog arguments, filter export (Unanswered → wrong), notes, info + toast, file
    `%PDF`, cancelled dialog, picker error dialog, write failure dialog, task-busy toast.
- `test/ui/m7_results_responsive_test.dart` — 13 tests:
  - 6-size × text-scale matrix (320x568 @2x, 390x844 @2x, 640x360 @2x, 768x1024 @1.5x,
    1024x768, 1440x900) with long PDF name/note: no overflow, header, actions, filters, cards and
    notes reachable;
  - 48 dp touch targets on phone for filters, actions and card tools;
  - phone bottom bar has no selected entry (More index, transparent indicator) and Home works;
  - rail has no selected destination;
  - long stems/options/PDF name/note wrap at 320x568 @2x;
  - note dialog fits 320x568 @2x and saves;
  - 1500-question session builds lazily (< 80 cards built) and reaches question 1500 with note
    dialog working;
  - keyboard focus reaches filters and Space activates one.
- `test/ui/m7_golden_test.dart` — 2 tests: desktop light (Calculus, note/favourite/difficult,
  wrong marked card) and phone dark (Algebra, bottom bar neutral). Both PNGs were opened and
  inspected.

## Python compatibility comparisons

The fixture `test/fixtures/results/m7_results_reference.json` is generated by
`flutter/tool/m7/make_results_reference.py` from the real Python code (`exam_engine.Session`,
`export.numbers_text`, `export.results_text`, `export._selected`, and
`ui.results_screen.ResultsScreen._selected`) for a sequential 6-question session (ids 1-6, answers
`[1, 0, None, 1, 2, 1]`, flags `[2, 4]`, 12 s). Dart tests compare the controller/strings directly
against it:

- Summary: n 6, correct 3, wrong 2, unanswered 1, percent 50.0, duration 12.0; title
  `3 / 6 correct`; subtitle `Sample  ·  Sequential mode` and
  `Sample  ·  Sequential mode  ·  review`; ring `50%`.
- Filter counts: All 6, Wrong 2 (status `wrong` only), Unanswered 1, Marked 2; selected indices:
  all `[0,1,2,3,4,5]`, wrong `[1,4]`, skipped `[2]`, marked `[2,4]`.
- Verdicts `✔ correct`, `✘ wrong`, `– unanswered` and headers
  `1.   (#1)   ✔ correct`, `2.   (#2)   ✘ wrong`,
  `3.   (#3)   – unanswered   ⚑ marked`, `5.   (#5)   ✘ wrong   ⚑ marked`.
- Wrong ids `2,3,5`; clipboard numbers `2,3,5`; summary text
  `Exam Trainer - Sample\nSequential mode   00:12\nScore: 3 / 6 (50.0%)\nCorrect 3   Wrong 2   Unanswered 1\nWrong / unanswered: 2,3,5`.
- Export selections: `all → [0..5]`, `wrong → [1,2,4]` (skipped maps to the report's wrong
  selection), `marked → [2,4]`.
- Ring rounding/colour cases from Python `f'{pct:.0f}'` (e.g. 12.5 → `12`, 2.5 → `2`,
  67.5 → `68`, 35.714… → `36`, 49.5 → `badb`/`warn` boundary at 50/70).
- Missing-question warning text, info labels, toast text, filter labels, export task label and
  `PDF saved` info match the Python strings copied into `AppStrings`.
- Export meta uses `session.started_at` for `finished` (Python quirk) and the stored summary when
  reviewing, as Python does.
- Retry config: wrong + unanswered pool, revision flag, source `retry` and label
  `Wrong / unanswered questions`; survival falls back to standard with no time limit, timed keeps
  its limit (`retryConfig` rules mirror `App.retry_session`).
- Differences that are deliberate and documented: tools are safe no-ops when `pdfId` is null
  (Python would raise); the save dialog uses the platform file chooser (or the documents-folder
  fallback) instead of Tk `filedialog`; the note dialog switches to full-screen on short phones
  with large text to avoid overflow (same fields/actions).

## Known limitations and unverified behavior

- **Not run on physical devices.** The real `file_selector` save dialog, system clipboard,
  touch gestures, hardware keyboards, on-screen keyboards and fullscreen behavior were not
  exercised on hardware. Tests use `FakeFileSavePicker`, a mocked `SystemChannels.platform`
  clipboard, and simulated window sizes/insets; the documents-folder fallback path is tested in a
  unit test. The `file_selector` plugin registration per target (Android/iOS/macOS/Windows/Linux)
  still needs a manual check.
- **History link target.** `← History` navigates to the M8 `HistoryScreen` placeholder; the real
  history list/review flow is M8 scope. Opening Results in review mode from history with
  persisted data is tested through `ResultsArgs` and `Session.fromRecord`.
- **Golden font limitation.** The bundled NotoSans test font lacks `✔`, `✘`, `⚑` and `✓`, so
  those glyphs render as boxes in the M7 golden PNGs (same as M6). The app's font fallback and
  platform fonts supply them at runtime, but this was not visually re-verified on a device.
  Golden rasterization can differ across OS/Skia versions; regenerate only after reviewing.
- **Large-list test uses a synthetic 1500-question bank.** It verifies lazy building and reaching
  question 1500 in widget tests; memory/time on real low-end devices and very large real PDFs were
  not measured.
- **PDF report comparison.** Report content is checked with Pdfium text extraction (meta,
  selection texts, notes, counts, filters); pixel-level visual comparison with the Python Pillow
  output is still an open carry-forward item.
- **Python fixture is static.** It was generated once from Python with a synthetic bank and does
  not run Python during Flutter tests; behaviors beyond the fixture are covered by Dart tests.
- **Carry-forward open QA items** remain visible in `FLUTTER_MIGRATION_LOG.md`: real v1 → v2
  database migration/backup recovery verification, visual comparison of PDF reports with Python,
  platform-specific PDFium builds/device testing, and unrelated platform verification. None
  blocked M7.
- No commit or push was made; changes remain in the worktree (the worktree also contains
  pre-existing modifications outside `flutter/` and docs that were not made in M7).

## Remaining migration milestones

- **M8 - Library + Revision + Bookmarks + History**: full library management, category dialog,
  question list scaffold/viewer, CSV/JSON export, real History list with review (wiring the
  Results `← History` target), Bookmarks and Revision screens.
- **M9 - Statistics + Settings + Help**: statistics screen/charts, settings, data operations
  (backup, open folder, clear history), help dialog, legacy import.
- **M10 - Platform hardening + release**: safe areas, Android back handling, iOS lifecycle,
  desktop window minimum size/clamping, signing/notarization, store metadata, manual test matrix
  per `RESPONSIVE_UI_SPEC.md`, real-device stress tests, upgrade test with Python-created data and
  rollback path.
