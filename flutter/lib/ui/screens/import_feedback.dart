import 'package:material_ui/material_ui.dart';

import '../../controllers/exam_flow_controller.dart';
import '../../services/import_service.dart';
import '../dialogs/confirm_dialogs.dart';
import '../strings.dart';
import '../theme/app_colors.dart';

/// Bottom toast equivalent (Python `App.toast`).
void showAppToast(BuildContext context, String text, {bool error = false}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final colors = context.colors;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          text,
          style: TextStyle(color: error ? colors.onFill : null),
        ),
        backgroundColor: error ? colors.badb : null,
        duration: const Duration(seconds: 6),
      ),
    );
}

/// Shows the Python import result: error dialog `Import`, info dialog `Import finished`, or a
/// toast for one successful file.
Future<void> showImportOutcome(
  BuildContext context,
  ImportOutcome outcome,
) async {
  if (outcome.showsErrorDialog) {
    await showAppMessageDialog(
      context,
      title: AppStrings.importTitle,
      message: outcome.errorMessage,
      kind: AppMessageKind.error,
    );
  } else if (outcome.showsInfoDialog) {
    await showAppMessageDialog(
      context,
      title: AppStrings.importFinishedTitle,
      message: outcome.infoMessage,
    );
  } else if (outcome.toast != null) {
    if (!context.mounted) return;
    showAppToast(context, outcome.toast!);
  }
}

/// Displays the dialogs/toasts attached to an [ExamFlowResult].
Future<void> showExamFlowResult(
  BuildContext context,
  ExamFlowResult result,
) async {
  if (result.errorTitle != null && result.errorMessage != null) {
    await showAppMessageDialog(
      context,
      title: result.errorTitle!,
      message: result.errorMessage!,
      kind: AppMessageKind.warning,
    );
  }
  if (!context.mounted) return;
  if (result.noticeTitle != null && result.noticeMessage != null) {
    await showAppMessageDialog(
      context,
      title: result.noticeTitle!,
      message: result.noticeMessage!,
    );
  }
  if (!context.mounted) return;
  if (result.toast != null) {
    showAppToast(context, result.toast!, error: result.toastIsError);
  }
}
