import 'package:material_ui/material_ui.dart';

import '../strings.dart';
import 'adaptive_dialog.dart';

/// Single-line text prompt used for rename/new-category operations
/// (`simpledialog.askstring` in the Python app).
///
/// * Returns the entered text (not trimmed) on OK/Enter, or null on Cancel/Escape.
/// * Autofocuses the field, so the keyboard opens on phones.
/// * [validator] can return an error message; it is shown inline and the dialog stays open.
/// * Phone: width `min(screen - 32, 420)`, scrollable content. H1: full-screen route.
Future<String?> showTextPromptDialog(
  BuildContext context, {
  required String title,
  required String label,
  String initialValue = '',
  String confirmLabel = AppStrings.ok,
  String cancelLabel = AppStrings.cancel,
  String? Function(String value)? validator,
}) {
  return showAppDialog<String>(
    context: context,
    builder: (_) => _TextPromptDialog(
      title: title,
      label: label,
      initialValue: initialValue,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      validator: validator,
    ),
  );
}

class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.title,
    required this.label,
    required this.initialValue,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.validator,
  });

  final String title;
  final String label;
  final String initialValue;
  final String confirmLabel;
  final String cancelLabel;
  final String? Function(String value)? validator;

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
    _controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _controller.text.length,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _controller.text;
    final error = widget.validator?.call(value);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final fullScreen = dialogIsFullScreen(context, compact: true);
    final theme = Theme.of(context);
    return AppDialogFrame(
      title: widget.title,
      fullScreen: fullScreen,
      showClose: false,
      width: 420,
      insetPadding: const EdgeInsets.all(16),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.cancelLabel),
        ),
        FilledButton(onPressed: _submit, child: Text(widget.confirmLabel)),
      ],
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.label,
              softWrap: true,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              decoration: InputDecoration(
                labelText: widget.label,
                errorText: _error,
                errorMaxLines: 3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rename prompt for a PDF library row (D-06).
///
/// Name is trimmed; empty names show the Python warning text inline; names longer than 120
/// characters are truncated, as `LibraryScreen.rename` does.
Future<String?> showRenamePdfDialog(
  BuildContext context, {
  required String currentName,
}) async {
  final value = await showTextPromptDialog(
    context,
    title: AppStrings.renamePdfTitle,
    label: AppStrings.renamePdfPrompt,
    initialValue: currentName,
    validator: (value) {
      if (value.trim().isEmpty) return AppStrings.renamePdfEmptyError;
      return null;
    },
  );
  if (value == null) return null;
  final trimmed = value.trim();
  return trimmed.length > 120 ? trimmed.substring(0, 120) : trimmed;
}
