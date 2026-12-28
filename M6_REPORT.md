# M6 Report - Core Exam Experience

Date: 2026-12-26
Scope: M6 from `FLUTTER_MIGRATION_PLAN.md`; behavior reference: Python application
(`exam_engine.py`, `ui/exam_screen.py`, `ui/app.py`), `FEATURE_INVENTORY.md` and
`RESPONSIVE_UI_SPEC.md`. No new functionality was introduced beyond the original Python exam
behaviour; the Python reference sources were not modified.

## Summary of work

1. **Full exam screen**: full-screen route (no app shell) with question counter, mode label,
   marked chip, survival hearts, timer, answered count/progress bar; stem and option content
   including PDF images; note line; option interaction (select/change/deselect, practice
   right/wrong lock); overview grid; note dialog; finish/cancel/time-up/leave dialogs;
   responsive bottom bar for phone, tablet and desktop; unavailable-session fallback.
2. **All six modes**: Standard, Timed, Practice, Sequential, Endless and Survival reproduce
   the Python session engine through the existing `Session` model (`lib/data/models/exam_models.dart`),
   including selection/order, option shuffle mapping, practice locking, survival lives and
   game over/truncation, endless extension/total, timed countdown/time-up, feedback, scoring
   and finish rules.
3. **Timer and exam behaviour**: 1 s periodic tick with catch-up, elapsed and remaining
   display, warning colour under 60 s, time-up dialog and automatic finish, manual finish with
   unanswered confirmation (`confirm_finish`), dynamic-mode finish without confirmation,
   Pause/Discard/Stay leave flow, Escape and system Back opening the leave dialog.
4. **Persistence and recovery**: serialized autosave writes, autosave off behaviour, forced
   save on lifecycle interruptions, explicit Pause save, Discard clearing/blocking writes,
   finish flushing/saving and clearing the snapshot, Home Resume restoring the saved
   exam/position/answers/flags via `ExamFlowController` and the `/exam` route.
5. **Responsive UI and accessibility**: phone/landscape/tablet/desktop matrix at 1x and 2x
   text, long stems and long options, image questions, overflow menu, dialog fit at
   320x568 @ 2x, note dialog above a simulated 300 px keyboard inset, scrolling and bottom
   bar reachability.
6. **Tests and goldens**: 70 new tests and 3 inspected golden baselines.

## Verification results

- `flutter analyze`: **clean** (0 issues).
- `dart format --output=none --set-exit-if-changed lib test tool`: **clean** (133 files,
  0 changed).
- `flutter test`: **444 tests passed, 2 skipped**. The two skipped tests are the existing
  large-bank performance test, skipped when its generated 1500-page fixture is missing.
- New M6 tests: **70**:
  - `flutter/test/controllers/exam_controller_test.dart` - 24 tests: Python fixture parity
    (mode metadata/sequential, practice lock, survival game over/truncation, endless
    extension/finalization, timed countdown/time-up), controller initial state, selection
    changes, navigation/jump/flags, autosave on/off and tick cadence, qstate
    favourite/difficult/note, finish rules, finish without PDF id, practice locking, survival
    lives/game over, endless extension, shuffle mapping, timed time-up, discard blocking,
    missing PDF id guards and interrupted exam resume/discard.
  - `flutter/test/ui/m6_exam_test.dart` - 35 tests: display/toolbar/no shell, tap
    select/change/deselect, Previous/Next and finish label, marking, favourite/difficult/note
    dialogs, keyboard shortcuts and shuffled option keys, overview grid and large-bank
    scrolling, finish confirm/cancel/all-answered/confirm_finish=false, Setup-to-Exam
    navigation, Timed countdown/red/time-up auto-finish, elapsed timer, Practice lock and
    feedback, Survival hearts/game over/one-life truncation, Endless extension and finish,
    Sequential/Standard behaviour, option shuffle display, leave Stay/Escape/Pause/Discard,
    Home Resume end-to-end with a fixture PDF, autosave-off Pause, system Back, automatic vs
    manual fullscreen, lifecycle save and background time-up, long note, unavailable route.
  - `flutter/test/ui/m6_exam_responsive_test.dart` - 8 tests: 6-size x 2-text-scale matrix
    for long text/options, survival/game-over banner matrix, overflow menu at 640x360 @ 2x,
    overflow menu actions on a phone, finish/leave/note dialogs at 320x568 @ 2x, note dialog
    with 300 px keyboard insets, image questions (`images_formulas.pdf`) at phone/small
    phone/desktop, unavailable route without shell.
  - `flutter/test/ui/m6_golden_test.dart` - 3 tests: Standard desktop light, Survival
    game-over phone dark, image question desktop light.
- Reference fixture: `flutter/test/fixtures/exam/m6_engine_reference.json`, generated with
  the Python `exam_engine.py` using a synthetic 6-question/4-option fake bank (correct option
  index 1) and a frozen clock, for all six modes.
- Golden baselines: `flutter/test/ui/goldens/m6_exam_standard_light.png` (1280x900),
  `m6_exam_survival_dark.png` (390x844) and `m6_exam_images_light.png` (1024x768); all three
  were opened and inspected during this milestone.

## Key files added or changed

- Exam screen/controller: `flutter/lib/ui/screens/exam_screen.dart`,
  `flutter/lib/controllers/exam_controller.dart`.
- Wiring/persistence: `flutter/lib/app/routes.dart`, `flutter/lib/app/app_router.dart`,
  `flutter/lib/app/app_state.dart`, `flutter/lib/controllers/exam_flow_controller.dart`,
  `flutter/lib/services/session_service.dart`, `flutter/lib/data/models/exam_models.dart`,
  `flutter/lib/ui/screens/home_screen.dart`, `flutter/lib/ui/screens/setup_screen.dart`,
  `flutter/lib/ui/strings.dart`.
- Tests/helpers/fixtures: `flutter/test/m6_test_utils.dart`,
  `flutter/test/controllers/exam_controller_test.dart`,
  `flutter/test/ui/m6_exam_test.dart`, `flutter/test/ui/m6_exam_responsive_test.dart`,
  `flutter/test/ui/m6_golden_test.dart`,
  `flutter/test/fixtures/exam/m6_engine_reference.json`,
  `flutter/test/ui/goldens/m6_exam_standard_light.png`,
  `flutter/test/ui/goldens/m6_exam_survival_dark.png`,
  `flutter/test/ui/goldens/m6_exam_images_light.png`.
- Updated M5 tests for the new exam navigation: `flutter/test/ui/m5_home_test.dart`,
  `flutter/test/ui/m5_setup_test.dart`.
- Docs: this report and the M6 section of `FLUTTER_MIGRATION_LOG.md`.

## Bugs found and fixed during M6 verification

- Home Resume and Setup Start passed the raw `Session` as the `/exam` route argument while the
  router expects `ExamArgs`; both now pass `ExamArgs(session: ...)`, so resumed/started exams
  open on the Exam screen instead of the unavailable-session fallback.
- Test harness fixes: route-argument cast, synthetic bank nullable `pdfId`, escape/route
  animation pumps, and the reference-parity summary loop key typing.

## Remaining issues and unverified assumptions

- **Results/Review screen is M7 scope.** Finishing saves the exam/answers/qstate, clears the
  snapshot and returns Home; `ExamFlowController.lastFinishedExamId` and
  `lastFinishedSession` are the M7 handoff. There is no Results screen or review navigation
  in M6, so the Python post-finish Results screen could not be compared in this milestone.
- **Not run on physical devices.** Touch gestures, hardware keyboards, real OS fullscreen
  (tests use `NoopWindowService`), Android predictive back and real on-screen keyboards were
  not exercised. System Back was simulated with `handlePopRoute()`; keyboard insets were
  simulated with `MediaQuery`/`viewInsets` at 300 px; lifecycle pause/resume was simulated
  through `handleAppLifecycleStateChanged`. Real device behavior still needs a manual pass.
- **Timer uses an injected monotonic clock in tests.** Wall-clock drift, frame scheduling on
  slow devices and actual background suspension by the OS were not measured.
- **Resume end-to-end test uses a fixture PDF (`sample_40.pdf`).** Most controller and widget
  tests use a synthetic text-only bank; image rendering was tested with `images_formulas.pdf`.
  Large real PDFs, encrypted/broken PDFs and image decode performance on low-end devices were
  not re-tested here.
- **Golden font limitation.** The bundled NotoSans asset used in golden tests lacks the `✓`
  glyph, so active Favourite/Difficult/Note labels render the check mark as a box in the
  golden PNGs. The app's font fallback (`DejaVu Sans, Noto Sans, Arial, sans-serif`) and
  platform fonts supply it at runtime, but this was not visually re-verified on a device.
  Golden rasterization can also differ across OS/Skia versions; regenerate only after
  reviewing the visual diff.
- **Python parity fixture is static.** It was generated once from `exam_engine.py` with a
  small fake bank and frozen clock; it does not run Python during Flutter tests. Mode
  behaviors beyond the fixture (e.g. random sampling distribution across many seeds) are
  covered by Dart invariant tests, not by Python re-execution.
- **Carry-forward items from earlier milestones** remain open: real v1 -> v2 database
  migration/backup recovery verification, visual comparison of PDF reports with the Python
  Pillow output, and platform-specific PDFium builds/device testing.
- No commit or push was made; changes remain in the worktree (the worktree also contains
  pre-existing modifications outside `flutter/` and docs that were not made in M6).

## Next step

Proceed to M7 - Results / Review, per `FLUTTER_MIGRATION_PLAN.md`.
