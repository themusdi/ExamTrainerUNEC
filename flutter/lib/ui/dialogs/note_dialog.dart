import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../strings.dart';
import '../theme/app_colors.dart';
import 'adaptive_dialog.dart';

/// Personal note editor, matching `ui/widgets.py::NoteDialog`.
///
/// Result semantics:
/// * `null` when cancelled (Cancel, Escape, barrier);
/// * `''` when "Delete note" is pressed, or when an empty text is saved;
/// * the trimmed text otherwise.
///
/// The delete button is shown only when there was initial text (like Python `if text:`).
/// The draft is kept when the window is resized/rotated because it lives in widget state.
Future<String?> showNoteDialog(
  BuildContext context, {
  String title = 'Note',
  String text = '',
}) {
  return showAppDialog<String>(
    context: context,
    builder: (_) => NoteDialog(title: title, initialText: text),
  );
}

class NoteDialog extends StatefulWidget {
  const NoteDialog({super.key, required this.title, this.initialText = ''});

  final String title;
  final String initialText;

  @override
  State<NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<NoteDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    Navigator.of(context).pop(_controller.text.trim());
  }

  void _delete() {
    Navigator.of(context).pop('');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final media = MediaQuery.sizeOf(context);
    final isPhone = media.width < 600;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14.0;
    // Short landscape windows and short phones with large text use the full screen so the
    // title, prompt, field and all actions always fit.
    final fullScreen =
        (media.height < 480 && media.width < 600) ||
        (isPhone && scale > 1.4 && media.height < 700);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final availableHeight = math.max(180.0, media.height - keyboard - 32);
    final targetHeight = isPhone
        ? math.min(media.height * (scale > 1.4 ? 0.85 : 0.6), availableHeight)
        : math.min(scale > 1.4 ? 420.0 : 320.0, availableHeight);
    final hasDelete = widget.initialText.isNotEmpty;

    final body = Material(
      color: colors.card,
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): () {
            Navigator.of(context).maybePop();
          },
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
              child: Text(
                widget.title,
                softWrap: true,
                style: theme.textTheme.titleLarge,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              child: Text(
                AppStrings.notePrompt,
                softWrap: true,
                style: theme.textTheme.bodyMedium?.copyWith(color: colors.text),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _controller,
                  autofocus: true,
                  expands: true,
                  maxLines: null,
                  minLines: null,
                  textAlignVertical: TextAlignVertical.top,
                  keyboardType: TextInputType.multiline,
                  style: theme.textTheme.bodyMedium,
                  decoration: const InputDecoration(
                    contentPadding: EdgeInsets.all(10),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final narrow = constraints.maxWidth < 420 || scale > 1.4;
                  final actions = <Widget>[
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text(AppStrings.cancel),
                    ),
                    FilledButton(
                      onPressed: _save,
                      child: const Text(AppStrings.save),
                    ),
                  ];
                  if (narrow) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (hasDelete) ...[
                          OutlinedButton(
                            onPressed: _delete,
                            child: const Text(AppStrings.deleteNote),
                          ),
                          const SizedBox(height: 8),
                        ],
                        Wrap(
                          alignment: WrapAlignment.end,
                          spacing: 8,
                          runSpacing: 8,
                          children: actions,
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      if (hasDelete)
                        OutlinedButton(
                          onPressed: _delete,
                          child: const Text(AppStrings.deleteNote),
                        ),
                      const Spacer(),
                      actions[0],
                      const SizedBox(width: 8),
                      actions[1],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );

    if (fullScreen) {
      return Dialog.fullscreen(
        child: SafeArea(child: FocusScope(autofocus: true, child: body)),
      );
    }

    final width = isPhone
        ? math.max(0.0, media.width - 32)
        : math.min(520.0, math.max(0.0, media.width - 64));
    final height = fullScreen ? media.height : targetHeight;
    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: isPhone ? 16 : 24,
        vertical: 16,
      ),
      clipBehavior: Clip.antiAlias,
      backgroundColor: colors.card,
      child: FocusScope(
        autofocus: true,
        child: SizedBox(width: width, height: height, child: body),
      ),
    );
  }
}
