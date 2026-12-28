import 'package:material_ui/material_ui.dart';

import '../../controllers/task_controller.dart';
import '../strings.dart';
import '../theme/app_colors.dart';

/// App-level status strip with progress bar, message and Cancel button.
///
/// Mirrors the status bar in `ui/app.py`: it is hidden when no task is active. It sits above the
/// phone navigation bar and at the bottom of tablet/desktop shells.
class TaskProgressStrip extends StatelessWidget {
  const TaskProgressStrip({super.key, required this.controller});

  final TaskController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.busy) return const SizedBox.shrink();
        final colors = context.colors;
        final theme = Theme.of(context);
        final labelText = controller.label.isEmpty
            ? 'Working…'
            : controller.label;
        final progress = LinearProgressIndicator(
          value: controller.fraction,
          minHeight: 8,
          borderRadius: BorderRadius.circular(4),
          backgroundColor: colors.border,
          color: colors.accent,
          semanticsLabel: AppStrings.taskProgress,
          semanticsValue: '${(controller.fraction * 100).round()}%',
        );
        final cancelButton = controller.cancellable
            ? OutlinedButton(
                onPressed: controller.cancel,
                child: const Text(AppStrings.cancel),
              )
            : null;
        return Material(
          color: colors.card,
          child: SafeArea(
            top: false,
            bottom: false,
            child: Container(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: colors.border)),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final scale =
                      MediaQuery.textScalerOf(context).scale(14) / 14.0;
                  final compact = constraints.maxWidth < 420 || scale > 1.5;
                  final label = Text(
                    labelText,
                    maxLines: compact ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.muted,
                    ),
                  );
                  if (compact) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        label,
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(child: progress),
                            if (cancelButton != null) ...[
                              const SizedBox(width: 8),
                              cancelButton,
                            ],
                          ],
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Semantics(liveRegion: true, child: label),
                      ),
                      const SizedBox(width: 12),
                      Expanded(flex: 3, child: progress),
                      if (cancelButton != null) ...[
                        const SizedBox(width: 8),
                        cancelButton,
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}
