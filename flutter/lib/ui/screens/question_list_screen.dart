import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../controllers/exam_flow_controller.dart';
import '../../controllers/library_controller.dart';
import '../../controllers/question_list_controller.dart';
import '../../data/models/db_models.dart';
import '../../pdf/question_bank.dart';
import '../../services/revision_service.dart';
import '../../services/viewer_data.dart';
import '../dialogs/confirm_dialogs.dart';
import '../dialogs/question_viewer_dialog.dart';
import '../shell/app_shell.dart';
import '../shell/navigation_destinations.dart';
import '../strings.dart';
import '../theme/app_colors.dart';
import '../widgets/adaptive_table.dart';
import '../widgets/app_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/page_body.dart';
import '../widgets/section_heading.dart';

/// Shared list screen for Revision and Bookmarks & notes (`ui/revision_screen.py`).
class QuestionListScreen extends StatefulWidget {
  const QuestionListScreen({super.key, required this.mode, this.pdfId});

  final QuestionListMode mode;
  final int? pdfId;

  @override
  State<QuestionListScreen> createState() => _QuestionListScreenState();
}

class _QuestionListScreenState extends State<QuestionListScreen> {
  QuestionListController? _controller;
  bool _unavailable = false;

  QuestionListMode get _mode => widget.mode;
  bool get _isRevision => _mode == QuestionListMode.revision;
  String get _prefix => _isRevision ? 'revision' : 'bookmarks';
  String get _title =>
      _isRevision ? AppStrings.revision : AppStrings.bookmarksTitle;
  String get _subtitle =>
      _isRevision ? AppStrings.revisionSubtitle : AppStrings.bookmarksSubtitle;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null || _unavailable) return;
    final state = AppScope.read(context);
    final db = state.database;
    final flow = state.examFlow;
    if (db == null || flow == null) {
      _unavailable = true;
      return;
    }
    final controller = QuestionListController(
      db: db,
      flow: flow,
      mode: _mode,
      settings: state.settings,
      pdfId: widget.pdfId,
      onNotice: (title, message) {
        if (!mounted) return;
        unawaited(
          showAppMessageDialog(context, title: title, message: message),
        );
      },
      onError: (title, message) {
        if (!mounted) return;
        unawaited(
          showAppMessageDialog(
            context,
            title: title,
            message: message,
            kind: AppMessageKind.error,
          ),
        );
      },
    );
    _controller = controller;
    unawaited(controller.init());
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final destination = _isRevision
        ? AppDestination.revision
        : AppDestination.bookmarks;
    if (controller == null) {
      return ShellScaffold(
        destination: destination,
        child: PageBody(
          child: SectionHeading(title: _title, subtitle: _subtitle),
        ),
      );
    }
    return ShellScaffold(
      destination: destination,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          if (controller.loading) {
            return const PageBody(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              ),
            );
          }
          if (controller.error != null && !controller.hasPdfs) {
            return PageBody(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionHeading(title: _title, subtitle: _subtitle),
                  AppCard(
                    child: Row(
                      children: [
                        Expanded(child: Text(controller.error!)),
                        const SizedBox(width: 12),
                        OutlinedButton(
                          onPressed: controller.init,
                          child: const Text(AppStrings.ok),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }
          if (!controller.hasPdfs) {
            return PageBody(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionHeading(title: _title, subtitle: _subtitle),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: EmptyState(
                      icon: Icons.menu_book_outlined,
                      title: AppStrings.noPdfInLibraryTitle,
                      message: AppStrings.addPdfFirst,
                      actionLabel: AppStrings.openPdfLibrary,
                      onAction: _openLibrary,
                    ),
                  ),
                ],
              ),
            );
          }
          return PageBody(child: _buildContent(context, controller));
        },
      ),
    );
  }

  void _openLibrary() {
    Navigator.of(context).pushReplacementNamed(
      AppRoutes.library,
      arguments: const LibraryArgs(add: true),
    );
  }

  Widget _buildContent(
    BuildContext context,
    QuestionListController controller,
  ) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final selectedPdf = controller.selectedPdf;
    final pdfField = KeyedSubtree(
      key: ValueKey('$_prefix-pdf'),
      child: DropdownButtonFormField<int>(
        key: ValueKey(
          '$_prefix-pdf-${controller.pdfIndex}-${controller.pdfs.length}',
        ),
        initialValue: controller.pdfIndex,
        isExpanded: true,
        itemHeight: 48,
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          constraints: BoxConstraints(minHeight: 48),
        ),
        items: [
          const DropdownMenuItem<int>(
            value: 0,
            child: Text(AppStrings.allPdfs, overflow: TextOverflow.ellipsis),
          ),
          for (var i = 0; i < controller.pdfs.length; i++)
            DropdownMenuItem<int>(
              value: i + 1,
              child: Text(
                controller.pdfText(controller.pdfs[i]),
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: (value) {
          if (value != null) unawaited(controller.selectPdfIndex(value));
        },
      ),
    );
    final sourceChecks = Wrap(
      spacing: 16,
      runSpacing: 0,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final key in _mode.sources)
          _CheckItem(
            key: ValueKey('$_prefix-source-$key'),
            label: revisionSources[key]!.label,
            value: controller.isChecked(key),
            onChanged: (_) => unawaited(controller.toggleSource(key)),
          ),
      ],
    );
    final controls = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final label = Text(
                AppStrings.pdfLabel,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colors.text,
                ),
              );
              if (constraints.maxWidth >= 520) {
                return Row(
                  children: [
                    label,
                    const SizedBox(width: 10),
                    Expanded(child: pdfField),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [label, const SizedBox(height: 6), pdfField],
              );
            },
          ),
          const SizedBox(height: 8),
          sourceChecks,
          if (_isRevision) ...[
            const SizedBox(height: 4),
            _CheckItem(
              key: const ValueKey('revision-missed'),
              label: AppStrings.mostMissedFirst,
              value: controller.mostMissed,
              onChanged: (value) =>
                  unawaited(controller.setMostMissed(value ?? false)),
            ),
          ],
        ],
      ),
    );
    final countText = controller.sources.isEmpty
        ? AppStrings.tickAtLeastOne
        : AppStrings.questionCount(controller.rows.length);
    final hasRows = controller.rows.isNotEmpty;
    final emptyMessage = _isRevision
        ? AppStrings.revisionEmptyMessage
        : AppStrings.bookmarksEmptyMessage;
    final table = AdaptiveTable<QStateRow>(
      key: ValueKey('$_prefix-table'),
      rows: controller.rows,
      rowKey: QuestionListController.rowKey,
      selectedKeys: controller.selectedKeys,
      onSelect: controller.toggleRow,
      minTableWidth: 1020,
      emptyText: emptyMessage,
      columns: [
        AppTableColumn<QStateRow>(
          label: AppStrings.colPdf,
          width: 170,
          cell: (r) => Text(
            r.pdfName ?? '',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        AppTableColumn<QStateRow>(
          label: '#',
          width: 60,
          numeric: true,
          cell: (r) => Text('${r.qnum}'),
        ),
        AppTableColumn<QStateRow>(
          label: 'Question',
          width: 380,
          cell: (r) => Text(
            controller.preview(r),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        AppTableColumn<QStateRow>(
          label: 'Flags',
          width: 90,
          cell: (r) => Text(QuestionListController.flags(r)),
        ),
        AppTableColumn<QStateRow>(
          label: 'Wrong',
          width: 60,
          numeric: true,
          cell: (r) => Text('${r.timesWrong}'),
        ),
        AppTableColumn<QStateRow>(
          label: 'Right',
          width: 60,
          numeric: true,
          cell: (r) => Text('${r.timesCorrect}'),
        ),
        AppTableColumn<QStateRow>(
          label: 'Note',
          width: 200,
          cell: (r) => Text(
            QuestionListController.notePreview(r),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
      cardBuilder: (context, r, selected) {
        final note = QuestionListController.notePreview(r);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${r.pdfName ?? ''}  ·  #${r.qnum}',
                    style: theme.textTheme.labelLarge,
                    softWrap: true,
                  ),
                ),
                if (QuestionListController.flags(r).isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Text(
                    QuestionListController.flags(r),
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            Text(controller.preview(r), softWrap: true),
            if (note.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                note,
                softWrap: true,
                style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
              ),
            ],
            const SizedBox(height: 6),
            Wrap(
              spacing: 14,
              runSpacing: 2,
              children: [
                Text(
                  'Wrong ${r.timesWrong}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.muted,
                  ),
                ),
                Text(
                  'Right ${r.timesCorrect}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.muted,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FilledButton(
          key: ValueKey('$_prefix-start'),
          onPressed: hasRows ? _start : null,
          child: const Text(AppStrings.practiseThese),
        ),
        OutlinedButton(
          key: ValueKey('$_prefix-view'),
          onPressed: selectedPdf == null && controller.rows.isEmpty
              ? null
              : _view,
          child: const Text(AppStrings.viewEdit),
        ),
        OutlinedButton(
          key: ValueKey('$_prefix-clear'),
          onPressed: _clearOrUnbookmark,
          child: Text(
            _isRevision
                ? AppStrings.clearMistakesButton
                : AppStrings.unbookmarkButton,
          ),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeading(title: _title, subtitle: _subtitle),
        controls,
        const SizedBox(height: 10),
        Text(
          countText,
          key: ValueKey('$_prefix-count'),
          style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
        ),
        const SizedBox(height: 8),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: table,
        ),
        const SizedBox(height: 12),
        actions,
      ],
    );
  }

  Future<void> _view() async {
    final controller = _controller;
    if (controller == null) return;
    final row = controller.viewRow;
    if (row == null) return;
    final state = AppScope.read(context);
    final flow = state.examFlow;
    final db = state.database;
    final qnum = row.qnum;
    if (flow == null || db == null || qnum == null) return;
    final QuestionBank bank;
    try {
      final opened = await flow.openBank(row.pdfId);
      bank = opened.bank;
      if (opened.noticeMessage != null && mounted) {
        await showAppMessageDialog(
          context,
          title:
              opened.noticeTitle ??
              AppStrings.changedPdfTitle(row.pdfName ?? ''),
          message: opened.noticeMessage!,
        );
      }
    } catch (e) {
      if (!mounted) return;
      await showAppMessageDialog(
        context,
        title: AppStrings.cannotOpenPdf(row.pdfName ?? ''),
        message: appErrorText(e),
        kind: AppMessageKind.error,
      );
      return;
    }
    if (!mounted) return;
    final fp = bank.fp(qnum);
    final qstate = await db.qStateDao.getQ(row.pdfId, fp);
    if (!mounted) return;
    final data = viewerDataFromBank(bank, qnum, qstate: qstate);
    final exists = bank.q.containsKey(qnum);
    await showQuestionViewerDialog(
      context,
      num: qnum,
      data: data,
      onToggleFavorite: exists
          ? (value) =>
                db.qStateDao.setQField(row.pdfId, fp, qnum, 'favorite', value)
          : null,
      onToggleDifficult: exists
          ? (value) =>
                db.qStateDao.setQField(row.pdfId, fp, qnum, 'difficult', value)
          : null,
      onSaveNote: exists
          ? (note) => db.qStateDao.setQField(row.pdfId, fp, qnum, 'note', note)
          : null,
      onChanged: () => unawaited(controller.reload()),
    );
    if (mounted) await controller.reload();
  }

  Future<void> _clearOrUnbookmark() async {
    final controller = _controller;
    if (controller == null) return;
    final rows = controller.selectedRows;
    if (rows.isEmpty) {
      await showAppMessageDialog(
        context,
        title: _title,
        message: AppStrings.selectFirstMessage,
      );
      return;
    }
    final ok = await showAppConfirmDialog(
      context,
      title: _title,
      message: _isRevision
          ? AppStrings.clearMistakesConfirm(rows.length)
          : AppStrings.unbookmarkConfirm(rows.length),
      confirmLabel: AppStrings.remove,
      destructive: true,
    );
    if (!ok || !mounted) return;
    if (_isRevision) {
      await controller.clearMistakes(rows);
    } else {
      await controller.unbookmark(rows);
    }
  }

  Future<void> _start() async {
    final controller = _controller;
    if (controller == null) return;
    final pdf = controller.selectedPdf;
    if (pdf == null) {
      await showAppMessageDialog(
        context,
        title: _title,
        message: AppStrings.chooseOnePdfMessage,
      );
      return;
    }
    final selected = controller.selectedRows;
    final sourceRows = selected.isNotEmpty ? selected : controller.rows;
    if (sourceRows.isEmpty) return;
    final preset = controller.preset();
    if (preset.pool.isEmpty) return;
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(
      AppRoutes.setup,
      arguments: {'pdf_id': pdf.id, 'preset': preset},
    );
  }
}

class _CheckItem extends StatelessWidget {
  const _CheckItem({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Checkbox(value: value, onChanged: onChanged),
          Flexible(
            child: Text(
              label,
              softWrap: true,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }
}
