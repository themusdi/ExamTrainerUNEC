import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../strings.dart';
import '../theme/app_colors.dart';
import '../widgets/empty_state.dart';
import '../widgets/option_row.dart';
import '../widgets/question_card.dart';
import '../widgets/question_content.dart';
import 'adaptive_dialog.dart';
import 'confirm_dialogs.dart';
import 'note_dialog.dart';

/// Opens the read-only Question Viewer dialog (D-02).
///
/// The viewer itself does not touch the database. Callers pass [data] and persistence
/// callbacks; the dialog updates its local toggles optimistically and calls [onChanged]
/// after each successful toggle/note change, mirroring `QuestionViewer.toggle/edit_note`.
Future<void> showQuestionViewerDialog(
  BuildContext context, {
  required int num,
  required QuestionViewerData? data,
  FutureOr<void> Function(bool value)? onToggleFavorite,
  FutureOr<void> Function(bool value)? onToggleDifficult,
  FutureOr<void> Function(String note)? onSaveNote,
  VoidCallback? onChanged,
}) {
  return showAppDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (_) => QuestionViewerDialog(
      num: num,
      data: data,
      onToggleFavorite: onToggleFavorite,
      onToggleDifficult: onToggleDifficult,
      onSaveNote: onSaveNote,
      onChanged: onChanged,
    ),
  );
}

class QuestionViewerDialog extends StatefulWidget {
  const QuestionViewerDialog({
    super.key,
    required this.num,
    required this.data,
    this.onToggleFavorite,
    this.onToggleDifficult,
    this.onSaveNote,
    this.onChanged,
  });

  final int num;

  /// Null shows the "question not found" state (missing question in a changed PDF).
  final QuestionViewerData? data;
  final FutureOr<void> Function(bool value)? onToggleFavorite;
  final FutureOr<void> Function(bool value)? onToggleDifficult;
  final FutureOr<void> Function(String note)? onSaveNote;
  final VoidCallback? onChanged;

  @override
  State<QuestionViewerDialog> createState() => _QuestionViewerDialogState();
}

class _QuestionViewerDialogState extends State<QuestionViewerDialog> {
  late bool _favorite;
  late bool _difficult;
  late String _note;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _favorite = widget.data?.favorite ?? false;
    _difficult = widget.data?.difficult ?? false;
    _note = widget.data?.note ?? '';
  }

  Future<void> _toggleFavorite() async {
    if (_busy) return;
    final next = !_favorite;
    setState(() {
      _favorite = next;
      _busy = true;
    });
    try {
      await widget.onToggleFavorite?.call(next);
      if (!mounted) return;
      widget.onChanged?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() => _favorite = !next);
      await showAppMessageDialog(
        context,
        title: AppStrings.favourite,
        message: '$e',
        kind: AppMessageKind.error,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleDifficult() async {
    if (_busy) return;
    final next = !_difficult;
    setState(() {
      _difficult = next;
      _busy = true;
    });
    try {
      await widget.onToggleDifficult?.call(next);
      if (!mounted) return;
      widget.onChanged?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() => _difficult = !next);
      await showAppMessageDialog(
        context,
        title: AppStrings.difficult,
        message: '$e',
        kind: AppMessageKind.error,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editNote() async {
    if (_busy) return;
    final result = await showNoteDialog(
      context,
      title: AppStrings.noteTitle(widget.num),
      text: _note,
    );
    if (result == null || !mounted) return;
    final previous = _note;
    setState(() {
      _note = result;
      _busy = true;
    });
    try {
      await widget.onSaveNote?.call(result);
      if (!mounted) return;
      widget.onChanged?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() => _note = previous);
      await showAppMessageDialog(
        context,
        title: AppStrings.editNote,
        message: '$e',
        kind: AppMessageKind.error,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final data = widget.data;
    final fullScreen = dialogIsFullScreen(context);
    final media = MediaQuery.sizeOf(context);
    final dialogWidth = (media.width - 64).clamp(280.0, 760.0).toDouble();
    final dialogHeight = (media.height - 64).clamp(280.0, 640.0).toDouble();

    final body = data == null
        ? const Center(
            child: SingleChildScrollView(
              child: EmptyState(
                icon: Icons.search_off,
                title: 'Question not available',
                message: AppStrings.questionNotFound,
              ),
            ),
          )
        : Scrollbar(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  QuestionCard(
                    header: AppStrings.questionHeader(widget.num),
                    stem: data.stem,
                  ),
                  if (_note.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.edit_note, size: 18, color: colors.muted),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _note,
                              softWrap: true,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  for (var i = 0; i < data.options.length; i++) ...[
                    const SizedBox(height: 8),
                    OptionRow(
                      letter: optionLetters[i],
                      blocks: data.options[i].blocks,
                      state: data.options[i].correct
                          ? OptionState.correct
                          : OptionState.normal,
                    ),
                  ],
                ],
              ),
            ),
          );

    final toggleFavorite = OutlinedButton.icon(
      onPressed: data == null || _busy ? null : _toggleFavorite,
      icon: Icon(
        _favorite ? Icons.star : Icons.star_border,
        color: _favorite ? colors.flag : null,
      ),
      label: const Text(AppStrings.favourite),
    );
    final toggleDifficult = OutlinedButton.icon(
      onPressed: data == null || _busy ? null : _toggleDifficult,
      icon: Icon(
        _difficult
            ? Icons.local_fire_department
            : Icons.local_fire_department_outlined,
        color: _difficult ? colors.badb : null,
      ),
      label: const Text(AppStrings.difficult),
    );
    final noteButton = OutlinedButton.icon(
      onPressed: data == null || _busy ? null : _editNote,
      icon: const Icon(Icons.edit_note),
      label: Text(_note.isEmpty ? AppStrings.addNote : AppStrings.editNote),
    );

    return AppDialogFrame(
      title: AppStrings.questionTitle(widget.num),
      fullScreen: fullScreen,
      width: fullScreen ? null : dialogWidth,
      height: fullScreen ? null : dialogHeight,
      insetPadding: const EdgeInsets.all(32),
      bodyPadding: EdgeInsets.zero,
      actions: [
        Semantics(
          selected: _favorite,
          toggled: _favorite,
          label: AppStrings.favourite,
          child: toggleFavorite,
        ),
        Semantics(
          selected: _difficult,
          toggled: _difficult,
          label: AppStrings.difficult,
          child: toggleDifficult,
        ),
        noteButton,
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(AppStrings.close),
        ),
      ],
      child: body,
    );
  }
}
