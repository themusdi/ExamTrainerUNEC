# M5 Report - Home + Setup + Snapshot Guard

Date: 2026-12-25
Scope: M5 from `FLUTTER_MIGRATION_PLAN.md`; behavior reference: Python application,
`FEATURE_INVENTORY.md` and `RESPONSIVE_UI_SPEC.md`. No new functionality was introduced beyond
the existing Home, New exam Setup, PDF import/Browse and snapshot-guard behaviour.

## Summary

M5 completes the Flutter Home and New exam experience with Python-compatible snapshot
protection:

1. **Home**: first-time and returning welcome headings (matching Python's "no finished exams"
   rule), unfinished-exam banner with Resume/Discard, empty library with Add your first PDF,
   overview stat cards, quick actions, recent PDFs with tooltips/ellipsis/Start, Last exam
   summary, loading and load-error retry states.
2. **New exam Setup**: PDF dropdown and Browse/import, loading/error status, six mode cards
   (keyboard and touch), configuration fields and notes, live pool feedback, Python-order
   validation, count > pool information and cap, preset question pool, shuffle, settings
   persistence and the desktop Enter-to-start shortcut.
3. **PDF import and picker**: `PdfImportService` pipeline on the existing task/library services,
   `FileImportService` via `file_selector`, exact single/multi/duplicate/error/cancel outcomes
   and dialog/toast text.
4. **Snapshot guard and resume**: Resume/Discard/Cancel and Escape, never overwriting a snapshot
   without an explicit choice, preserving it on Cancel, prompting regardless of autosave,
   autosave on/off handling, marked-question flags, fullscreen setting, missing/invalid PDF
   handling and `AppState.currentSession` handoff for M6.
5. **Tests and goldens**: 90 new tests with responsive matrix, keyboard insets, small-phone
   dialogs, large text, long names, light/dark themes and two inspected golden baselines.

## Verification results

- `flutter analyze`: **clean** (0 issues).
- `dart format --output=none --set-exit-if-changed lib test tool`: **clean** (126 files,
  0 changed).
- `flutter test`: **374 tests passed, 2 skipped**. The two skipped tests are the existing
  large-bank performance test, skipped when its generated 1500-page fixture is missing.
- New M5 tests: **90**:
  - `flutter/test/controllers/m5_flow_controllers_test.dart` - 35 tests (HomeController,
    SetupController validation/settings/preset/notices, ExamFlowController guard/resume/start,
    SetupArgs)
  - `flutter/test/services/import_service_test.dart` - 9 tests (single/multi/duplicate/error/
    cancel/busy/empty paths, outcome text, available picker)
  - `flutter/test/ui/m5_home_test.dart` - 18 tests (empty/populated Home, import paths,
    navigation, banner Resume/Discard/Cancel/Escape, invalid/missing resume, responsive matrix,
    dark theme, long name tooltip/ellipsis)
  - `flutter/test/ui/m5_setup_test.dart` - 26 tests (Browse/import, dropdown switching, open
    error, long name, defaults, settings config persistence, validation warnings, timed,
    survival, endless, capped count, preset, all six modes touch/keyboard, Enter-to-start,
    guard choices/autosave/Escape/dialog fit, responsive matrix, keyboard insets, dark theme)
  - `flutter/test/ui/m5_golden_test.dart` - 2 tests (Home light, Setup dark at 1280x900)
- Golden baselines: `flutter/test/ui/goldens/m5_home_light.png` and
  `m5_setup_dark.png`; both were opened and inspected during this milestone.
- Responsive coverage: 320x568, 430x932, 640x360, 768x1024, 1024x768 and 1440x900 at 1x and 2x
  text on both Home and Setup; 300 px keyboard inset at 390x844; small-phone guard and error
  dialogs at 320x568 @ 2x; dark theme on both screens.
- `file_selector: ^1.1.0` added with `flutter pub add file_selector`; lockfile updated.

## Key files added or changed

- Home/Setup/import UI: `lib/ui/screens/home_screen.dart`,
  `lib/ui/screens/setup_screen.dart`, `lib/ui/screens/import_feedback.dart`,
  `lib/ui/widgets/mode_card.dart`, `lib/ui/widgets/empty_state.dart`, `lib/ui/strings.dart`,
  `lib/ui/dialogs/confirm_dialogs.dart`.
- Controllers/services: `lib/controllers/home_controller.dart`,
  `lib/controllers/setup_controller.dart`, `lib/controllers/exam_flow_controller.dart`,
  `lib/services/import_service.dart`.
- Wiring/packages: `lib/app/app_state.dart`, `lib/app/app_router.dart`, `lib/main.dart`,
  `flutter/pubspec.yaml`, `flutter/pubspec.lock`.
- Tests and goldens: `flutter/test/m5_test_utils.dart`,
  `flutter/test/controllers/m5_flow_controllers_test.dart`,
  `flutter/test/services/import_service_test.dart`, `flutter/test/ui/m5_home_test.dart`,
  `flutter/test/ui/m5_setup_test.dart`, `flutter/test/ui/m5_golden_test.dart`,
  `flutter/test/ui/goldens/m5_home_light.png`, `flutter/test/ui/goldens/m5_setup_dark.png`.
- Docs: this report and the M5 section of `FLUTTER_MIGRATION_LOG.md`.

## Bugs found and fixed during M5 verification

- Setup validation warnings were skipped because `_start` returned on `!ready` before opening
  the warning dialog. Warnings now show, then stop without saving or starting.
- `CheckboxListTile` inside the Setup card triggered the framework assertion about ListTile
  ink inside a decorated box; it is now wrapped in a transparent `Material`.
- Home banner buttons overflowed at large text on compact phones; they now wrap or stack.
- Mode-card Enter/Space activation conflicted with the desktop Enter-to-start shortcut.
  Enter-to-start is now a hardware-level handler that ignores text fields and focused controls,
  and mode cards handle Enter/Space/arrow keys themselves.
- `SetupStartCheck`/`SetupStartPlan` and the Start flow keep settings saved before the guard,
  matching Python; validation failures save nothing.

## Remaining issues and unverified assumptions

- M5 has no exam screen/route (M6 scope). Starting or resuming sets
  `AppState.currentSession` as the handoff. After Home Resume the snapshot is preserved, so
  the unfinished banner remains visible until an exam screen exists to navigate to.
- The OS file-picker dialog is not driven in tests; tests inject `FakePdfFilePicker` and only
  check `FileImportService.checkBrowseAvailable()`. Real desktop/mobile picker behaviour needs
  device verification.
- Responsive, keyboard-inset and dialog checks used the Flutter test window and bundled fonts,
  not physical phones, tablets or desktops. Golden rasterization can differ on other OS/Skia
  builds; regenerate only after reviewing the visual diff.
- Carry-forward items not required by M5 and still open: real v1 -> v2 database migration and
  backup recovery verification, visual comparison of PDF reports with the Python Pillow output,
  and platform-specific PDFium builds/device testing.
- No commit or push was made; changes remain in the worktree.

## Next step

Proceed to M6 - Exam screen, per `FLUTTER_MIGRATION_PLAN.md`.
