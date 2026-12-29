import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../controllers/exam_controller.dart';
import '../../controllers/exam_flow_controller.dart';
import '../../controllers/home_controller.dart';
import '../../core/formatters.dart';
import '../../core/result.dart';
import '../../data/models/db_models.dart';
import '../../data/models/exam_models.dart';
import '../../services/import_service.dart';
import '../../services/task_service.dart';
import '../dialogs/confirm_dialogs.dart';
import '../shell/app_shell.dart';
import '../shell/navigation_destinations.dart';
import '../strings.dart';
import '../theme/app_colors.dart';
import '../widgets/app_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/flow_grid.dart';
import '../widgets/page_body.dart';
import '../widgets/section_heading.dart';
import '../widgets/stat_card.dart';
import 'import_feedback.dart';

/// Home (`ui/dashboard.py::HomeScreen`): welcome heading, unfinished-exam banner, empty state,
/// stat tiles, quick actions, recent PDFs and the last exam summary.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  HomeController? _controller;
  bool _actionBusy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    final state = AppScope.read(context);
    final controller = HomeController(
      db: state.database,
      stats: state.stats,
      revision: state.revision,
    );
    _controller = controller;
    unawaited(controller.load());
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    await _controller?.load();
  }

  Future<void> _discard() async {
    if (_actionBusy) return;
    final state = AppScope.read(context);
    final sessions = state.sessions;
    if (sessions == null) {
      await _showUnavailable();
      return;
    }
    final confirmed = await showAppConfirmDialog(
      context,
      title: AppStrings.discardExamTitle,
      message: AppStrings.discardExamMessage,
      confirmLabel: AppStrings.discard,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _actionBusy = true);
    try {
      await sessions.clearState();
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
    await _reload();
  }

  Future<void> _resume() async {
    if (_actionBusy) return;
    final state = AppScope.read(context);
    final flow = state.examFlow;
    if (flow == null) {
      await _showUnavailable();
      return;
    }
    setState(() => _actionBusy = true);
    ExamFlowResult? result;
    try {
      result = await flow.resumeInterrupted();
    } catch (e) {
      if (mounted) {
        await showAppMessageDialog(
          context,
          title: AppStrings.resumeExamTitle,
          message: appErrorText(e),
          kind: AppMessageKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
    if (!mounted || result == null) return;
    await showExamFlowResult(context, result);
    if (!mounted) return;
    if (result.succeeded && result.session != null) {
      Navigator.of(context).pushReplacementNamed(
        AppRoutes.exam,
        arguments: ExamArgs(session: result.session),
      );
      return;
    }
    await _reload();
  }

  Future<void> _addFirstPdf() async {
    if (_actionBusy) return;
    final state = AppScope.read(context);
    final picker = state.filePicker;
    final imports = state.importService;
    if (picker == null || imports == null) {
      await _showUnavailable();
      return;
    }
    setState(() => _actionBusy = true);
    ImportOutcome? outcome;
    try {
      final paths = await picker.pickPdfPaths();
      if (paths.isEmpty) return;
      outcome = await imports.importPaths(paths);
    } on CancelledError {
      if (mounted) showAppToast(context, AppStrings.cancelled);
      return;
    } on TaskBusyException catch (e) {
      if (mounted) showAppToast(context, e.message);
      return;
    } catch (e) {
      if (mounted) {
        await showAppMessageDialog(
          context,
          title: AppStrings.importTitle,
          message: appErrorText(e),
          kind: AppMessageKind.error,
        );
      }
      return;
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
    if (!mounted) return;
    await showImportOutcome(context, outcome);
    await _reload();
  }

  Future<void> _showUnavailable() async {
    if (!mounted) return;
    await showAppMessageDialog(
      context,
      title: AppStrings.appName,
      message: AppStrings.dataUnavailableMessage,
      kind: AppMessageKind.error,
    );
  }

  void _openSetup({int? pdfId}) {
    Navigator.of(context).pushReplacementNamed(
      AppRoutes.setup,
      arguments: pdfId == null ? null : {'pdf_id': pdfId},
    );
  }

  void _open(AppDestination destination) {
    Navigator.of(context)
        .pushReplacementNamed(destinationInfo(destination).route);
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    return ShellScaffold(
      destination: AppDestination.home,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          if (controller.loading && controller.data == null) {
            return const PageBody(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              ),
            );
          }
          if (controller.error != null && controller.data == null) {
            return PageBody(
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      controller.error!,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _reload,
                      child: const Text(AppStrings.ok),
                    ),
                  ],
                ),
              ),
            );
          }
          return _buildContent(context, controller.data!);
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context, HomeData data) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final w1 = screenWidth < 360;
    final compact = screenWidth < 600;
    final gap = compact ? 12.0 : 16.0;
    return PageBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeading(
            title: data.firstTime
                ? AppStrings.welcomeFirstTime
                : AppStrings.welcomeBack,
            subtitle: AppStrings.homeSubtitle,
          ),
          if (data.unfinished != null) ...[
            _buildUnfinishedBanner(context, data.unfinished!, w1),
            SizedBox(height: gap),
          ],
          if (data.pdfs.isEmpty)
            EmptyState(
              icon: Icons.library_books_outlined,
              title: AppStrings.emptyLibraryTitle,
              message: AppStrings.emptyLibraryMessage,
              actionLabel: AppStrings.addFirstPdf,
              onAction: _addFirstPdf,
            )
          else ...[
            FlowGrid(
              minItemWidth: 190,
              spacing: 10,
              runSpacing: 10,
              children: [
                StatCard(
                  value: '${data.exams}',
                  caption: AppStrings.examsCompleted,
                ),
                StatCard(
                  value: fmtPct(data.accuracy),
                  caption: AppStrings.overallAccuracy,
                  color: context.colors.okb,
                ),
                StatCard(
                  value: '${data.mistakes}',
                  caption: AppStrings.activeMistakes,
                  color: context.colors.badb,
                ),
                StatCard(
                  value: fmtDuration(data.time),
                  caption: AppStrings.studyTime,
                  color: context.colors.accent,
                ),
              ],
            ),
            SizedBox(height: gap),
            _buildQuickActions(context, data, w1),
            SizedBox(height: gap),
            _buildRecentPdfs(context, data, w1),
            if (data.lastExam != null) ...[
              SizedBox(height: gap),
              _buildLastExam(context, data.lastExam!),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildUnfinishedBanner(
    BuildContext context,
    UnfinishedSummary summary,
    bool w1,
  ) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final title = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.pause_circle_outline, color: colors.accent),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            AppStrings.unfinishedBannerTitle,
            softWrap: true,
            style: theme.textTheme.titleMedium,
          ),
        ),
      ],
    );
    final description = Text(
      AppStrings.unfinishedBannerSummary(
        modeLabel(summary.mode),
        summary.answered,
        summary.total,
      ),
      softWrap: true,
      style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
    );
    final discard = OutlinedButton(
      key: const ValueKey('home-discard'),
      onPressed: _actionBusy ? null : _discard,
      child: const Text(AppStrings.discard),
    );
    final resume = FilledButton(
      key: const ValueKey('home-resume'),
      onPressed: _actionBusy ? null : _resume,
      child: const Text(AppStrings.resume),
    );
    if (w1) {
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            title,
            const SizedBox(height: 4),
            description,
            const SizedBox(height: 10),
            discard,
            const SizedBox(height: 8),
            resume,
          ],
        ),
      );
    }
    if (MediaQuery.sizeOf(context).width < 600) {
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            title,
            const SizedBox(height: 4),
            description,
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [discard, resume],
            ),
          ],
        ),
      );
    }
    return AppCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [title, const SizedBox(height: 4), description],
            ),
          ),
          const SizedBox(width: 12),
          discard,
          const SizedBox(width: 8),
          resume,
        ],
      ),
    );
  }

  Widget _buildQuickActions(BuildContext context, HomeData data, bool w1) {
    final newExam = FilledButton.icon(
      onPressed: _openSetup,
      icon: const Icon(Icons.play_arrow),
      label: const Text(AppStrings.newExam),
    );
    final revise = OutlinedButton.icon(
      onPressed: () => _open(AppDestination.revision),
      icon: const Icon(Icons.repeat),
      label: Text(AppStrings.reviseMistakes(data.mistakes + data.skipped)),
    );
    final stats = OutlinedButton.icon(
      onPressed: () => _open(AppDestination.stats),
      icon: const Icon(Icons.bar_chart),
      label: const Text(AppStrings.statistics),
    );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppStrings.quickActions,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (w1) ...[
            SizedBox(width: double.infinity, child: newExam),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [revise, stats]),
          ] else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [newExam, revise, stats],
            ),
        ],
      ),
    );
  }

  Widget _buildRecentPdfs(BuildContext context, HomeData data, bool w1) {
    final colors = context.colors;
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(AppStrings.recentPdfs, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          for (var i = 0; i < data.recent.length; i++) ...[
            if (i > 0) Divider(height: 1, color: colors.border),
            _buildRecentRow(context, data.recent[i], w1),
          ],
        ],
      ),
    );
  }

  Widget _buildRecentRow(BuildContext context, PdfRow pdf, bool w1) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final name = Tooltip(
      message: pdf.name,
      child: Text(
        pdf.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    final meta = Text(
      AppStrings.recentPdfMeta(pdf.qCount, pdf.category),
      softWrap: true,
      style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
    );
    final start = OutlinedButton(
      key: ValueKey('home-start-${pdf.id}'),
      onPressed: () => _openSetup(pdfId: pdf.id),
      child: const Text(AppStrings.start),
    );
    const padding = EdgeInsets.symmetric(vertical: 10);
    if (w1) {
      return Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            name,
            const SizedBox(height: 2),
            meta,
            const SizedBox(height: 8),
            start,
          ],
        ),
      );
    }
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [name, const SizedBox(height: 2), meta],
            ),
          ),
          const SizedBox(width: 8),
          start,
        ],
      ),
    );
  }

  Widget _buildLastExam(BuildContext context, ExamRow exam) {
    final theme = Theme.of(context);
    final colors = context.colors;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(AppStrings.lastExam, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            AppStrings.lastExamSummary(
              pdfName: exam.pdfName,
              mode: modeLabel(exam.mode),
              correct: exam.correct,
              total: exam.nQuestions,
              score: exam.score.toStringAsFixed(0),
              finishedAt: displayTimestamp(exam.finishedAt),
            ),
            softWrap: true,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
          ),
        ],
      ),
    );
  }
}
