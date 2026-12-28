import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../strings.dart';
import '../theme/app_colors.dart';

/// Whether a content dialog should use the full-screen route at the current window size.
///
/// RESPONSIVE_UI_SPEC.md: phones (W1/W2) and short windows (H1) use full-screen dialogs for
/// Help, Overview, Question Viewer and Categories. Compact prompts only go full-screen in H1.
bool dialogIsFullScreen(BuildContext context, {bool compact = false}) {
  final size = MediaQuery.sizeOf(context);
  if (compact) return size.height < 480;
  return size.width < 600 || size.height < 480;
}

/// Calls [showDialog] with safe area handling and no barrier dismissal by default.
Future<T?> showAppDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = false,
}) {
  return showDialog<T>(
    context: context,
    useSafeArea: true,
    barrierDismissible: barrierDismissible,
    builder: builder,
  );
}

/// Shared modal frame for content dialogs.
///
/// * Full-screen on W1/W2 and H1 (`Dialog.fullscreen` + safe area), with title and Close.
/// * Clamped dialog on tablet/desktop; width/height are constrained to the work area.
/// * Title bar, scrollable body and action bar (actions wrap on narrow widths).
/// * Focus enters the dialog, tab order is content -> actions -> Close, and Escape closes.
class AppDialogFrame extends StatelessWidget {
  /// Key of the constrained dialog panel (used by tests to check size clamps).
  static const Key panelKey = ValueKey<String>('app-dialog-panel');

  const AppDialogFrame({
    super.key,
    required this.title,
    required this.child,
    this.actions,
    this.fullScreen = false,
    this.width,
    this.height,
    this.insetPadding = const EdgeInsets.all(24),
    this.showClose = true,
    this.titleStyle,
    this.bodyPadding = EdgeInsets.zero,
    this.backgroundColor,
  });

  final String title;
  final Widget child;
  final List<Widget>? actions;
  final bool fullScreen;
  final double? width;
  final double? height;
  final EdgeInsets insetPadding;
  final bool showClose;
  final TextStyle? titleStyle;
  final EdgeInsetsGeometry bodyPadding;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final media = MediaQuery.sizeOf(context);
    final fixedHeight = fullScreen || height != null;

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              title,
              softWrap: true,
              style:
                  titleStyle ??
                  theme.textTheme.titleLarge?.copyWith(color: colors.text),
            ),
          ),
          if (showClose)
            FocusTraversalOrder(
              order: const NumericFocusOrder(1000),
              child: IconButton(
                tooltip: AppStrings.close,
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
        ],
      ),
    );

    final body = FocusTraversalOrder(
      order: const NumericFocusOrder(0),
      child: fixedHeight
          ? Expanded(
              child: Padding(padding: bodyPadding, child: child),
            )
          : Flexible(
              fit: FlexFit.loose,
              child: Padding(padding: bodyPadding, child: child),
            ),
    );

    final actionBar = actions == null || actions!.isEmpty
        ? null
        : FocusTraversalOrder(
            order: const NumericFocusOrder(500),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final scale =
                      MediaQuery.textScalerOf(context).scale(14) / 14.0;
                  final stack = constraints.maxWidth < 320 || scale > 1.8;
                  if (stack) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < actions!.length; i++) ...[
                          if (i > 0) const SizedBox(height: 8),
                          actions![i],
                        ],
                      ],
                    );
                  }
                  return Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: actions!,
                  );
                },
              ),
            ),
          );

    final panel = Material(
      key: AppDialogFrame.panelKey,
      color: backgroundColor ?? colors.card,
      child: Column(
        mainAxisSize: fixedHeight ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [header, body, ?actionBar],
      ),
    );

    final focusAndShortcuts = CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () {
          Navigator.of(context).maybePop();
        },
      },
      child: FocusTraversalGroup(
        policy: OrderedTraversalPolicy(),
        child: FocusScope(
          autofocus: true,
          debugLabel: 'AppDialog',
          child: panel,
        ),
      ),
    );

    if (fullScreen) {
      return Dialog.fullscreen(
        child: Material(
          color: backgroundColor ?? colors.card,
          child: SafeArea(child: focusAndShortcuts),
        ),
      );
    }

    final availableWidth = math.max(0.0, media.width - insetPadding.horizontal);
    final availableHeight = math.max(0.0, media.height - insetPadding.vertical);
    final dialogWidth = math.min(width ?? 520.0, availableWidth);
    final dialogHeight = height == null
        ? null
        : math.min(height!, availableHeight);
    final content = dialogHeight != null
        ? SizedBox(
            width: dialogWidth,
            height: dialogHeight,
            child: focusAndShortcuts,
          )
        : ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: dialogWidth,
              maxHeight: availableHeight,
            ),
            child: SizedBox(width: dialogWidth, child: focusAndShortcuts),
          );
    return Dialog(
      insetPadding: insetPadding,
      clipBehavior: Clip.antiAlias,
      backgroundColor: backgroundColor ?? colors.card,
      child: content,
    );
  }
}
