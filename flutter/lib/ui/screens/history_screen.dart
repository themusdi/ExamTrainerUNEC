import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../controllers/exam_flow_controller.dart';
import '../../controllers/history_controller.dart';
import '../../controllers/results_controller.dart';
import '../../core/formatters.dart';
import '../../data/models/db_models.dart';
import '../../data/models/exam_models.dart';
import '../../pdf/question_bank.dart';
import '../../services/export/csv_exporter.dart';
import '../dialogs/confirm_dialogs.dart';
import '../shell/app_shell.dart';
import '../shell/navigation_destinations.dart';
import '../strings.dart';
import '../theme/app_colors.dart';
import '../widgets/adaptive_table.dart';
import '../widgets/app_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/page_body.dart';
import '../widgets/section_heading.dart';
import 'import_feedback.dart';

/// Exam history (`ui/history_screen.py::HistoryScreen`).
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  HistoryController? _controller;
  bool _unavailable = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null || _unavailable) return;
    final state = AppScope.read(context);
    final db = state.database;
    if (db == null) {
      _unavailable = true;
      return;
    }
    final controller = HistoryController(db: db);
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
    if (controller == null) {
      return const ShellScaffold(
        destination: AppDestination.history,
        child: PageBody(
          child: SectionHeading(
            title: AppStrings.historyTitle,
            subtitle: AppStrings.historySubtitle,
          ),
        ),
      );
    }
    return ShellScaffold(
      destination: AppDestination.history,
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
          return PageBody(child: _buildContent(context, controller));
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context, HistoryController controller) {
    final colors = context.colors;
    final theme = Theme.of(context);
    if (controller.error != null && !controller.hasAnyExams) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeading(
            title: AppStrings.historyTitle,
            subtitle: AppStrings.historySubtitle,
          ),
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
      );
    }
    if (!controller.hasAnyExams) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeading(
            title: AppStrings.historyTitle,
            subtitle: AppStrings.historySubtitle,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: EmptyState(
              icon: Icons.history,
              title: AppStrings.noExamsTitle,
              message: AppStrings.noExamsMessage,
              actionLabel: AppStrings.startAnExam,
              onAction: _startExam,
            ),
          ),
        ],
      );
    }
    final pdfField = KeyedSubtree(
      key: const ValueKey('history-pdf'),
      child: DropdownButtonFormField<int>(
        key: ValueKey(
          'history-pdf-${controller.pdfFilterIndex}-${controller.pdfs.length}',
        ),
        initialValue: controller.pdfFilterIndex,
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
                controller.pdfs[i].name,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: (value) {
          if (value != null) unawaited(controller.setPdfFilter(value));
        },
      ),
    );
    final selectedId = controller.selectedId;
    final table = AdaptiveTable<ExamRow>(
      key: const ValueKey('history-table'),
      rows: controller.exams,
      rowKey: (e) => e.id,
      selectedKeys: {?selectedId},
      onSelect: (e) => controller.selectExam(e.id),
      minTableWidth: 1050,
      emptyText: AppStrings.noDataYet,
      columns: [
        AppTableColumn<ExamRow>(
          label: AppStrings.colDate,
          width: 130,
          cell: (e) => Text(_dateText(e.finishedAt)),
        ),
        AppTableColumn<ExamRow>(
          label: AppStrings.colPdf,
          width: 190,
          cell: (e) =>
              Text(e.pdfName, maxLines: 2, overflow: TextOverflow.ellipsis),
        ),
        AppTableColumn<ExamRow>(
          label: AppStrings.colMode,
          width: 90,
          cell: (e) => Text(_modeText(e)),
        ),
        AppTableColumn<ExamRow>(
          label: AppStrings.colQuestions,
          width: 80,
          numeric: true,
          cell: (e) => Text('${e.nQuestions}'),
        ),
        AppTableColumn<ExamRow>(
          label: AppStrings.colCorrect,
          width: 70,
          numeric: true,
          cell: (e) => Text('${e.correct}'),
        ),
        AppTableColumn<ExamRow>(
          label: AppStrings.colWrong,
          width: 70,
          numeric: true,
          cell: (e) => Text('${e.wrong}'),
        ),
        AppTableColumn<ExamRow>(
          label: AppStrings.colUnanswered,
          width: 90,
          numeric: true,
          cell: (e) => Text('${e.unanswered}'),
        ),
        AppTableColumn<ExamRow>(
          label: AppStrings.colScore,
          width: 70,
          numeric: true,
          cell: (e) => Text('${e.score.toStringAsFixed(0)}%'),
        ),
        AppTableColumn<ExamRow>(
          label: AppStrings.colTime,
          width: 80,
          numeric: true,
          cell: (e) => Text(fmtClock(e.duration)),
        ),
      ],
      cardBuilder: (context, e, selected) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    e.pdfName,
                    style: theme.textTheme.labelLarge,
                    softWrap: true,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${e.score.toStringAsFixed(0)}%',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colors.accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${_dateText(e.finishedAt)}  ·  ${_modeText(e)}',
              style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
            ),
            const SizedBox(height: 4),
            Text(
              '${e.correct}/${e.nQuestions} correct   ·   '
              '${e.wrong} wrong   ·   ${e.unanswered} unanswered   ·   '
              '${fmtClock(e.duration)}',
              softWrap: true,
              style: theme.textTheme.bodySmall,
            ),
          ],
        );
      },
    );
    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        FilledButton(
          key: const ValueKey('history-open'),
          onPressed: _openSelected,
          child: const Text(AppStrings.openReview),
        ),
        OutlinedButton(
          key: const ValueKey('history-export'),
          onPressed: _exportCsv,
          child: const Text(AppStrings.exportHistoryCsv),
        ),
        OutlinedButton(
          key: const ValueKey('history-delete'),
          style: destructiveButtonStyle(context),
          onPressed: _deleteSelected,
          child: const Text(AppStrings.deleteSelected),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeading(
          title: AppStrings.historyTitle,
          subtitle: AppStrings.historySubtitle,
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: pdfField,
          ),
        ),
        const SizedBox(height: 10),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: table,
        ),
        const SizedBox(height: 12),
        actions,
      ],
    );
  }

  static String _dateText(String value) {
    final text = value.replaceAll('T', ' ');
    final points = text.runes.toList();
    if (points.length <= 16) return text;
    return String.fromCharCodes(points.take(16));
  }

  static String _modeText(ExamRow e) =>
      '${modeLabel(e.mode)}${e.kind == 'revision' ? ' ↻' : ''}';

  void _startExam() {
    Navigator.of(context).pushReplacementNamed(AppRoutes.setup);
  }

  Future<void> _openSelected() async {
    final controller = _controller;
    if (controller == null) return;
    final row = controller.selectedExam;
    if (row == null) {
      await showAppMessageDialog(
        context,
        title: AppStrings.history,
        message: AppStrings.selectExamFirst,
      );
      return;
    }
    final state = AppScope.read(context);
    final db = state.database;
    final flow = state.examFlow;
    if (db == null || flow == null) return;
    final exam = await db.examsDao.getExam(row.id);
    final pdfId = exam?.pdfId;
    final pdf = pdfId == null ? null : await db.pdfDao.getPdf(pdfId);
    if (exam == null || pdfId == null || pdf == null) {
      if (!mounted) return;
      await showAppMessageDialog(
        context,
        title: AppStrings.history,
        message: AppStrings.historyPdfGoneMessage,
        kind: AppMessageKind.warning,
      );
      return;
    }
    final QuestionBank openedBank;
    try {
      final result = await flow.openBank(pdfId);
      openedBank = result.bank;
      if (result.noticeMessage != null && mounted) {
        await showAppMessageDialog(
          context,
          title: result.noticeTitle ?? AppStrings.changedPdfTitle(pdf.name),
          message: result.noticeMessage!,
        );
      }
    } catch (e) {
      if (!mounted) return;
      await showAppMessageDialog(
        context,
        title: AppStrings.cannotOpenPdf(pdf.name),
        message: appErrorText(e),
        kind: AppMessageKind.error,
      );
      return;
    }
    if (!mounted) return;
    Session session;
    try {
      final answers = await db.examsDao.examAnswers(exam.id);
      session = Session.fromRecord(openedBank, exam.toMap(), [
        for (final a in answers) a.toMap(),
      ]);
    } catch (e) {
      if (!mounted) return;
      await showAppMessageDialog(
        context,
        title: AppStrings.history,
        message: appErrorText(e),
        kind: AppMessageKind.warning,
      );
      return;
    }
    if (!mounted) return;
    if (session.ids.isEmpty) {
      await showAppMessageDialog(
        context,
        title: AppStrings.history,
        message: AppStrings.historyQuestionsGoneMessage,
        kind: AppMessageKind.warning,
      );
      return;
    }
    final summary = <String, Object?>{
      'n': exam.nQuestions,
      'correct': exam.correct,
      'wrong': exam.wrong,
      'unanswered': exam.unanswered,
      'percent': exam.score,
      'duration': exam.duration,
    };
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(
      AppRoutes.results,
      arguments: ResultsArgs(
        session: session,
        examId: exam.id,
        summary: summary,
        review: true,
      ),
    );
  }

  Future<void> _exportCsv() async {
    final controller = _controller;
    if (controller == null) return;
    final state = AppScope.read(context);
    final savePicker = state.fileSavePicker;
    if (savePicker == null) return;
    final path = await savePicker.pickSavePath(
      title: AppStrings.exportHistoryTitle,
      suggestedName: defaultFilename('exam-history', 'csv'),
      typeLabel: AppStrings.exportHistoryType,
      extensions: const ['csv'],
      defaultExtension: 'csv',
    );
    if (path == null || path.isEmpty || !mounted) return;
    try {
      final n = await CsvExporter.exportHistoryCsv(path, controller.exams);
      if (!mounted) return;
      showAppToast(context, AppStrings.exportedExams(n, p.basename(path)));
    } on FileSystemException catch (e) {
      if (!mounted) return;
      await showAppMessageDialog(
        context,
        title: AppStrings.exportTitle,
        message: AppStrings.exportWriteError(e.osError?.message ?? e.message),
        kind: AppMessageKind.error,
      );
    } catch (e) {
      if (!mounted) return;
      await showAppMessageDialog(
        context,
        title: AppStrings.exportTitle,
        message: AppStrings.exportWriteError(e),
        kind: AppMessageKind.error,
      );
    }
  }

  Future<void> _deleteSelected() async {
    final controller = _controller;
    if (controller == null) return;
    if (controller.selectedExam == null) return;
    final ok = await showAppConfirmDialog(
      context,
      title: AppStrings.deleteExamTitle,
      message: AppStrings.deleteExamMessage,
      confirmLabel: AppStrings.deleteLabel,
      destructive: true,
    );
    if (!ok || !mounted) return;
    await controller.deleteSelected();
  }
}
