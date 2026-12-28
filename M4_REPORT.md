# M4 Report - Design System and Shell

Date: 2026-12-25
Scope: M4 from `FLUTTER_MIGRATION_PLAN.md`; behavior reference: Python application,
`FEATURE_INVENTORY.md` and `RESPONSIVE_UI_SPEC.md`. No screen feature wiring was added.

## Summary

M4 completes the Flutter design system and adaptive shell:

1. Contrast-corrected light/dark theme tokens, typography and focus styling.
2. Shared reusable widgets: focus ring/surface, question blocks, option rows, question card,
   adaptive table, search field, chart painter, interactive chips and keyboard guard helpers.
3. Adaptive shell: phone bottom bar + More sheet, tablet rail, short-window scrollable rail,
   desktop sidebar and header actions, plus a task progress strip.
4. Dialog framework and all M4 dialogs: message/confirm/guard/leave/finish, text prompt/rename,
   note editor, category manager, question viewer, exam overview and reworked Help dialog.
5. Task single-flight enforcement and `TaskController`, pluggable fullscreen `WindowService`,
   global shortcuts and Escape/fullscreen precedence.
6. Widget tests for contrast, focus, touch targets, dialog behavior, navigation reachability
   and responsiveness, plus light/dark golden baselines.

## Verification results

- `flutter analyze`: **clean** (0 issues).
- `dart format --output=none --set-exit-if-changed lib test tool`: **clean**.
- `flutter test`: **284 tests passed, 2 skipped**. The two skipped tests are the existing
  large-bank performance test, skipped when its generated 1500-page fixture is absent.
- New M4 tests: 78:
  - `flutter/test/ui/m4_widgets_test.dart` - 24 tests
  - `flutter/test/controllers/task_controller_test.dart` - 9 tests
  - `flutter/test/ui/m4_dialogs_test.dart` - 31 tests
  - `flutter/test/ui/m4_shell_test.dart` - 12 tests
  - `flutter/test/ui/m4_golden_test.dart` - 2 tests
- Golden baselines: `flutter/test/ui/goldens/m4_design_system_light.png` and
  `m4_design_system_dark.png`; both were opened and inspected during this milestone.
- Existing shell/widget tests were kept and updated only where the shell structure changed
  (short-window rail rule and the phone overflow menu).

## Key files added or changed

- Theme/strings: `lib/ui/strings.dart`; existing `app_colors.dart`/`app_typography.dart`/
  `app_theme.dart` reused without changing the public token API.
- Widgets: `lib/ui/widgets/{app_focus_ring,question_content,option_row,question_card,
  adaptive_table,app_search_field,app_chart,app_chip}.dart`.
- Shell: `lib/ui/shell/{app_shell,task_progress_strip}.dart`.
- Keyboard/focus: `lib/ui/keyboard/app_shortcuts.dart`.
- Dialogs: `lib/ui/dialogs/{adaptive_dialog,confirm_dialogs,text_prompt_dialog,note_dialog,
  category_dialog,question_viewer_dialog,overview_dialog,help_dialog}.dart`.
- App/services: `lib/controllers/task_controller.dart`, `lib/services/task_service.dart`,
  `lib/services/window_service.dart`, `lib/app/app_state.dart`, `lib/app/app.dart`.
- Tests: `flutter/test/ui/m4_test_utils.dart`, `m4_widgets_test.dart`,
  `m4_dialogs_test.dart`, `m4_shell_test.dart`, `m4_golden_test.dart`,
  `flutter/test/controllers/task_controller_test.dart`,
  `flutter/test/ui/goldens/*`, and the updated `flutter/test/ui/app_shell_test.dart`.
- Plan/log: this report and the M4 section of `FLUTTER_MIGRATION_LOG.md`.

## Remaining issues and unverified assumptions

- Real desktop fullscreen window control is deferred to M10. M4 defines `WindowService` and
  uses `NoopWindowService` by default; F11/menu/toggle/Escape state changes are verified with a
  fake service only.
- Golden baselines were generated on this Linux x64 VM with bundled Noto Sans and Material
  icon fonts. Other OS/Skia builds can render fonts differently; regenerate goldens only after
  reviewing the visual diff.
- Keyboard shortcuts, focus traversal and dialogs were verified with widget tests, not on
  physical desktop or mobile devices. Real platform back behavior and Azerbaijani IME input in
  text fields remain unverified.
- Ticket-level checks not run here: real v1 -> v2 database migration and backup recovery
  verification (no v2 schema exists yet), visual comparison of PDF reports with the Python
  Pillow output, and platform-specific PDFium builds/device testing. These are carried forward
  and do not block M4 functionality.
- No commit or push was made; changes remain in the worktree.

## Next step

Proceed to M5 - Home + Setup + snapshot guard, per `FLUTTER_MIGRATION_PLAN.md`.
