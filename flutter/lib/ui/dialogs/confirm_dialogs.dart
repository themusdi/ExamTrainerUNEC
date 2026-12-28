import 'package:material_ui/material_ui.dart';

import '../../controllers/exam_flow_controller.dart';
import '../strings.dart';
import '../theme/app_colors.dart';
import 'adaptive_dialog.dart';

export '../../controllers/exam_flow_controller.dart' show UnfinishedExamChoice;

/// Choice returned by the leave-exam prompt (`ui/app.py::leave_exam`).
enum LeaveExamChoice { pause, discard, stay }

enum AppMessageKind { info, warning, error }

/// Builds a destructive action button with the danger colour (`badb`).
ButtonStyle destructiveButtonStyle(BuildContext context) {
  final colors = context.colors;
  return OutlinedButton.styleFrom(
    foregroundColor: colors.badb,
    side: BorderSide(color: colors.badb),
    minimumSize: const Size(48, 48),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    textStyle: Theme.of(context).textTheme.labelLarge,
  );
}

/// Info / warning / error message dialog with a scrollable message and one OK button.
Future<void> showAppMessageDialog(
  BuildContext context, {
  required String title,
  required String message,
  AppMessageKind kind = AppMessageKind.info,
}) {
  final fullScreen = dialogIsFullScreen(context, compact: true);
  return showAppDialog<void>(
    context: context,
    builder: (_) => _MessageDialog(
      title: title,
      message: message,
      kind: kind,
      fullScreen: fullScreen,
    ),
  );
}

class _MessageDialog extends StatelessWidget {
  const _MessageDialog({
    required this.title,
    required this.message,
    required this.kind,
    required this.fullScreen,
  });

  final String title;
  final String message;
  final AppMessageKind kind;
  final bool fullScreen;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final icon = switch (kind) {
      AppMessageKind.info => Icon(Icons.info_outline, color: colors.accent),
      AppMessageKind.warning => Icon(Icons.warning_amber, color: colors.warn),
      AppMessageKind.error => Icon(Icons.error_outline, color: colors.badb),
    };
    return AppDialogFrame(
      title: title,
      fullScreen: fullScreen,
      showClose: false,
      width: 480,
      actions: [
        FilledButton(
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(AppStrings.ok),
        ),
      ],
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            icon,
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                softWrap: true,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Yes/No style confirmation. Returns true only when the confirm button is chosen.
///
/// Escape, barrier dismissal and Cancel return false. [destructive] styles the confirm button
/// with the danger colour. [defaultConfirm] focuses the confirm button (Python askyesno defaults
/// to Yes).
Future<bool> showAppConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = AppStrings.cancel,
  bool destructive = false,
  bool defaultConfirm = true,
}) async {
  final fullScreen = dialogIsFullScreen(context, compact: true);
  final result = await showAppDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final colors = dialogContext.colors;
      final confirm = destructive
          ? OutlinedButton(
              autofocus: defaultConfirm,
              style: destructiveButtonStyle(dialogContext),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(confirmLabel),
            )
          : FilledButton(
              autofocus: defaultConfirm,
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(confirmLabel),
            );
      final cancel = OutlinedButton(
        autofocus: !defaultConfirm,
        onPressed: () => Navigator.of(dialogContext).pop(false),
        child: Text(cancelLabel),
      );
      return AppDialogFrame(
        title: title,
        fullScreen: fullScreen,
        showClose: false,
        width: 480,
        actions: [cancel, confirm],
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                destructive ? Icons.warning_amber : Icons.help_outline,
                color: destructive ? colors.warn : colors.accent,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  softWrap: true,
                  style: Theme.of(dialogContext).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
  return result ?? false;
}

/// Python `askyesnocancel` for the unfinished-exam guard.
///
/// Yes -> Resume, No -> Discard, Cancel / Escape -> keep the snapshot and stay.
Future<UnfinishedExamChoice> showUnfinishedExamGuardDialog(
  BuildContext context,
) async {
  final fullScreen = dialogIsFullScreen(context, compact: true);
  final result = await showAppDialog<UnfinishedExamChoice>(
    context: context,
    builder: (dialogContext) => AppDialogFrame(
      title: AppStrings.unfinishedExamTitle,
      fullScreen: fullScreen,
      showClose: false,
      width: 480,
      actions: [
        OutlinedButton(
          onPressed: () =>
              Navigator.of(dialogContext).pop(UnfinishedExamChoice.cancel),
          child: const Text(AppStrings.cancel),
        ),
        OutlinedButton(
          style: destructiveButtonStyle(dialogContext),
          onPressed: () =>
              Navigator.of(dialogContext).pop(UnfinishedExamChoice.discard),
          child: const Text(AppStrings.discard),
        ),
        FilledButton(
          autofocus: true,
          onPressed: () =>
              Navigator.of(dialogContext).pop(UnfinishedExamChoice.resume),
          child: const Text(AppStrings.resume),
        ),
      ],
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Text(
          AppStrings.unfinishedExamMessage,
          softWrap: true,
          style: Theme.of(dialogContext).textTheme.bodyMedium,
        ),
      ),
    ),
  );
  return result ?? UnfinishedExamChoice.cancel;
}

/// Python `askyesnocancel` for leaving a running exam.
///
/// Yes -> Pause exam, No -> Discard exam, Cancel / Escape -> Stay.
Future<LeaveExamChoice> showLeaveExamDialog(BuildContext context) async {
  final fullScreen = dialogIsFullScreen(context, compact: true);
  final result = await showAppDialog<LeaveExamChoice>(
    context: context,
    builder: (dialogContext) => AppDialogFrame(
      title: AppStrings.leaveExamTitle,
      fullScreen: fullScreen,
      showClose: false,
      width: 480,
      actions: [
        OutlinedButton(
          onPressed: () =>
              Navigator.of(dialogContext).pop(LeaveExamChoice.stay),
          child: const Text(AppStrings.stay),
        ),
        OutlinedButton(
          style: destructiveButtonStyle(dialogContext),
          onPressed: () =>
              Navigator.of(dialogContext).pop(LeaveExamChoice.discard),
          child: const Text(AppStrings.discardExam),
        ),
        FilledButton(
          autofocus: true,
          onPressed: () =>
              Navigator.of(dialogContext).pop(LeaveExamChoice.pause),
          child: const Text(AppStrings.pauseExam),
        ),
      ],
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Text(
          AppStrings.leaveExamMessage,
          softWrap: true,
          style: Theme.of(dialogContext).textTheme.bodyMedium,
        ),
      ),
    ),
  );
  return result ?? LeaveExamChoice.stay;
}

/// Python `askyesno` for finishing with unanswered questions.
Future<bool> showFinishUnansweredDialog(
  BuildContext context, {
  required int left,
}) async {
  final fullScreen = dialogIsFullScreen(context, compact: true);
  final result = await showAppDialog<bool>(
    context: context,
    builder: (dialogContext) => AppDialogFrame(
      title: AppStrings.finishExamTitle,
      fullScreen: fullScreen,
      showClose: false,
      width: 480,
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(
          autofocus: true,
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text(AppStrings.finishExam),
        ),
      ],
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Text(
          AppStrings.finishUnansweredMessage(left),
          softWrap: true,
          style: Theme.of(dialogContext).textTheme.bodyMedium,
        ),
      ),
    ),
  );
  return result ?? false;
}
