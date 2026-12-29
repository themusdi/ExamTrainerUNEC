import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../controllers/exam_controller.dart';
import '../../controllers/exam_flow_controller.dart';
import '../../controllers/results_controller.dart';
import '../../core/formatters.dart';
import '../../core/result.dart';
import '../../data/models/exam_models.dart';
import '../../services/task_service.dart';
import '../dialogs/confirm_dialogs.dart';
import '../dialogs/note_dialog.dart';
import '../shell/app_shell.dart';
import '../strings.dart';
import '../theme/app_colors.dart';
import '../widgets/app_card.dart';
import '../widgets/flow_grid.dart';
import '../widgets/option_row.dart';
import '../widgets/page_body.dart';
import '../widgets/question_card.dart';
import '../widgets/question_content.dart';
import '../widgets/stat_card.dart';
import 'import_feedback.dart';

/// Results of a finished exam, also used to review an exam from the history
/// (`ui/results_screen.py::ResultsScreen`).
///
/// Shows the score ring, PDF name/mode/review tag, stat tiles, missing-question warning,
/// actions (History for review, New exam, Retry, Copy numbers, Copy summary, Export PDF),
/// filters and the lazy question list with favourite/difficult/note tools.
class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key, this.args});

  final ResultsArgs? args;

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  ResultsController? _controller;
  bool _unavailable = false;
  bool _busy = false;
  final ScrollController _scroll = ScrollController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null || _unavailable) return;
    final state = AppScope.read(context);
    final database = state.database;
    final flow = state.examFlow;
    final args = widget.args;
    var session = args?.session;
    var examId = args?.examId;
    // Consume the finished-exam handoff when the route was opened without arguments.
    if (session == null && flow != null) {
      session = flow.lastFinishedSession;
      examId ??= flow.lastFinishedExamId;
    }
    if (session == null || database == null || flow == null) {
      _unavailable = true;
      return;
    }
    final controller = ResultsController(
      session: session,
      db: database,
      flow: flow,
      examId: examId,
      summary: args?.summary,
      review: args?.review ?? false,
    );
    _controller = controller;
    unawaited(controller.load());
  }

  @override
  void dispose() {
    _controller?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) return _buildUnavailable(context);
    return ShellScaffold(
      destination: null,
      title: AppStrings.resultsTitle,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          if (!controller.loaded) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(48),
                child: CircularProgressIndicator(),
              ),
            );
          }
          return LayoutBuilder(
            builder: (context, constraints) =>
                _buildBody(context, controller, constraints.maxWidth),
          );
        },
      ),
    );
  }

  Widget _buildUnavailable(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.resultsTitle)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: AppCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.assignment_outlined,
                    size: 36,
                    color: colors.muted,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    AppStrings.resultsNoResults,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    key: const ValueKey('results-go-home'),
                    onPressed: () =>
                        Navigator.of(context)
                            .pushReplacementNamed(AppRoutes.home),
                    child: const Text(AppStrings.backToHome),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- actions
  Future<void> _showError(Object error) async {
    if (!mounted) return;
    await showAppMessageDialog(
      context,
      title: AppStrings.somethingWentWrong,
      message: appErrorText(error),
      kind: AppMessageKind.error,
    );
  }

  void _openSetup() {
    Navigator.of(context).pushReplacementNamed(AppRoutes.setup);
  }

  void _openHistory() {
    Navigator.of(context).pushReplacementNamed(AppRoutes.history);
  }

  Future<void> _copyNumbers() async {
    final controller = _controller;
    if (controller == null || !controller.canRetry) return;
    try {
      await Clipboard.setData(ClipboardData(text: controller.wrongNumbersText));
      if (!mounted) return;
      controller.setInfo(AppStrings.resultsCopiedNumbersInfo);
    } catch (e) {
      await _showError(e);
    }
  }

  Future<void> _copySummary() async {
    final controller = _controller;
    if (controller == null) return;
    try {
      await Clipboard.setData(ClipboardData(text: controller.summaryText));
      if (!mounted) return;
      controller.setInfo(AppStrings.resultsCopiedSummaryInfo);
    } catch (e) {
      await _showError(e);
    }
  }

  Future<void> _toggleField(int i, String field) async {
    final controller = _controller;
    if (controller == null) return;
    try {
      await controller.toggleField(i, field);
    } catch (e) {
      await _showError(e);
    }
  }

  Future<void> _editNote(int i) async {
    final controller = _controller;
    if (controller == null) return;
    final num = controller.session.ids[i];
    final result = await showNoteDialog(
      context,
      title: AppStrings.noteTitle(num),
      text: controller.noteFor(i),
    );
    if (result == null || !mounted) return;
    try {
      await controller.setNote(i, result);
    } catch (e) {
      await _showError(e);
    }
  }

  Future<void> _retry() async {
    final controller = _controller;
    if (controller == null || _busy || !controller.canRetry) return;
    setState(() => _busy = true);
    try {
      final result = await controller.retry(
        askGuard: () => showUnfinishedExamGuardDialog(context),
      );
      if (!mounted) return;
      await showExamFlowResult(context, result);
      if (!mounted) return;
      if (result.succeeded && result.session != null) {
        Navigator.of(context).pushReplacementNamed(
          AppRoutes.exam,
          arguments: ExamArgs(session: result.session),
        );
      }
    } catch (e) {
      await _showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportPdf() async {
    final controller = _controller;
    if (controller == null || _busy) return;
    final state = AppScope.read(context);
    final picker = state.fileSavePicker;
    if (picker == null) return;
    String? path;
    try {
      path = await picker.pickSavePath(
        title: AppStrings.resultsExportTitle,
        suggestedName: defaultFilename('exam-results', 'pdf'),
        typeLabel: AppStrings.resultsExportPdfType,
        extensions: const ['pdf'],
        defaultExtension: 'pdf',
      );
    } catch (e) {
      await _showError(e);
      return;
    }
    if (path == null || path.isEmpty || !mounted) return;
    final chosenFilter = controller.filter;
    try {
      final handle = state.tasks.start<int>(
        label: AppStrings.resultsTaskCreatingPdf,
        work: (progress) => controller.exportReport(
          path!,
          chosenFilter,
          progress: (fraction, text) => progress(fraction, text),
        ),
      );
      final pages = await handle.future;
      if (!mounted) return;
      controller.setInfo(AppStrings.resultsPdfSavedInfo);
      showAppToast(
        context,
        AppStrings.resultsSavedToast(p.basename(path), pages),
      );
    } on TaskBusyException catch (e) {
      if (mounted) showAppToast(context, e.message);
    } on CancelledError {
      if (mounted) showAppToast(context, AppStrings.cancelled);
    } catch (e) {
      await _showError(e);
    }
  }

  // ---------------------------------------------------------------- build
  Widget _buildBody(
    BuildContext context,
    ResultsController controller,
    double width,
  ) {
    final hPad = pageHorizontalPadding(width);
    final shown = controller.visibleIndices;
    return Scrollbar(
      controller: _scroll,
      child: CustomScrollView(
        key: const ValueKey('results-scroll'),
        controller: _scroll,
        slivers: [
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1280),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(hPad, 20, hPad, 12),
                  child: _buildHeader(context, controller, width),
                ),
              ),
            ),
          ),
          if (shown.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 40,
                  horizontal: 16,
                ),
                child: Center(
                  child: Text(
                    AppStrings.resultsNothingToShow,
                    key: const ValueKey('results-empty'),
                    textAlign: TextAlign.center,
                    softWrap: true,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: context.colors.muted),
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 24),
              sliver: SliverList.builder(
                itemCount: shown.length,
                itemBuilder: (context, pos) {
                  final i = shown[pos];
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1280),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _buildQuestion(context, controller, i),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    ResultsController controller,
    double width,
  ) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14.0;
    final compact = width < 600;
    final ringSize =
        (compact ? 110.0 : 118.0) + 12.0 * (scale.clamp(1.0, 2.0) - 1.0);
    final ring = _ScoreRing(
      percent: controller.percent,
      ringText: controller.ringText,
      color: _scoreColor(colors, controller.percent),
      size: ringSize,
    );
    final summaryColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppStrings.resultsCorrectTitle(controller.correct, controller.n),
          key: const ValueKey('results-title'),
          softWrap: true,
          style: theme.textTheme.displaySmall,
        ),
        const SizedBox(height: 2),
        Text(
          AppStrings.resultsSubtitle(
            controller.pdfName,
            modeLabel(controller.session.mode),
            review: controller.review,
          ),
          key: const ValueKey('results-subtitle'),
          softWrap: true,
          style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final avail = constraints.maxWidth;
            final minItem = compact ? math.max(120.0, (avail - 10) / 2) : 150.0;
            return FlowGrid(
              minItemWidth: minItem,
              spacing: 10,
              runSpacing: 10,
              children: [
                StatCard(
                  key: const ValueKey('results-tile-correct'),
                  value: '${controller.correct}',
                  caption: AppStrings.resultsCorrect,
                  color: colors.okb,
                ),
                StatCard(
                  key: const ValueKey('results-tile-wrong'),
                  value: '${controller.wrong}',
                  caption: AppStrings.resultsWrong,
                  color: colors.badb,
                ),
                StatCard(
                  key: const ValueKey('results-tile-unanswered'),
                  value: '${controller.unanswered}',
                  caption: AppStrings.resultsUnanswered,
                  color: colors.muted,
                ),
                StatCard(
                  key: const ValueKey('results-tile-time'),
                  value: fmtClock(controller.duration),
                  caption: AppStrings.resultsTime,
                  color: colors.accent,
                ),
              ],
            );
          },
        ),
        if (controller.missing > 0) ...[
          const SizedBox(height: 8),
          Text(
            AppStrings.resultsMissingWarning(controller.missing),
            key: const ValueKey('results-missing-warning'),
            softWrap: true,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.warn),
          ),
        ],
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (compact) ...[
          Align(alignment: Alignment.centerLeft, child: ring),
          const SizedBox(height: 12),
          summaryColumn,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ring,
              const SizedBox(width: 22),
              Expanded(child: summaryColumn),
            ],
          ),
        const SizedBox(height: 14),
        _buildActions(context, controller, width),
        if (controller.info.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            controller.info,
            key: const ValueKey('results-info'),
            softWrap: true,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.okb),
          ),
        ],
        const SizedBox(height: 12),
        _buildFilters(context, controller, width),
      ],
    );
  }

  Color _scoreColor(AppColors colors, double pct) {
    if (pct >= 70) return colors.okb;
    if (pct >= 50) return colors.warn;
    return colors.badb;
  }

  Widget _buildActions(
    BuildContext context,
    ResultsController controller,
    double width,
  ) {
    final w1 = width < 360;
    final history = controller.review
        ? OutlinedButton(
            key: const ValueKey('results-history'),
            onPressed: _openHistory,
            child: const Text(AppStrings.resultsBackToHistory),
          )
        : null;
    final newExam = FilledButton.icon(
      key: const ValueKey('results-new-exam'),
      onPressed: _openSetup,
      icon: const Icon(Icons.play_arrow, size: 18),
      label: const Text(AppStrings.resultsNewExam),
    );
    final retry = OutlinedButton(
      key: const ValueKey('results-retry'),
      onPressed: controller.canRetry && !_busy ? _retry : null,
      child: const Text(AppStrings.resultsRetry),
    );
    final copyNumbers = OutlinedButton(
      key: const ValueKey('results-copy-numbers'),
      onPressed: controller.canRetry ? _copyNumbers : null,
      child: const Text(AppStrings.resultsCopyNumbers),
    );
    final copySummary = OutlinedButton(
      key: const ValueKey('results-copy-summary'),
      onPressed: _copySummary,
      child: const Text(AppStrings.resultsCopySummary),
    );
    final export = OutlinedButton(
      key: const ValueKey('results-export'),
      onPressed: _exportPdf,
      child: const Text(AppStrings.resultsExportPdf),
    );
    if (w1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (history != null) ...[history, const SizedBox(height: 8)],
          newExam,
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [retry, copyNumbers, copySummary, export],
          ),
        ],
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [?history, newExam, retry, copyNumbers, copySummary, export],
    );
  }

  Widget _buildFilters(
    BuildContext context,
    ResultsController controller,
    double width,
  ) {
    final colors = context.colors;
    final theme = Theme.of(context);
    String labelFor(ResultsFilter f) => switch (f) {
      ResultsFilter.all => AppStrings.resultsFilterAll,
      ResultsFilter.wrong => AppStrings.resultsFilterWrong,
      ResultsFilter.skipped => AppStrings.resultsFilterUnanswered,
      ResultsFilter.marked => AppStrings.resultsFilterMarked,
    };
    final chips = <Widget>[
      for (final f in ResultsFilter.values)
        ChoiceChip(
          key: ValueKey('results-filter-${f.value}'),
          label: Text(
            AppStrings.resultsFilterLabel(labelFor(f), controller.countFor(f)),
          ),
          selected: controller.filter == f,
          showCheckmark: false,
          materialTapTargetSize: MaterialTapTargetSize.padded,
          visualDensity: VisualDensity.standard,
          backgroundColor: colors.card,
          selectedColor: colors.sel,
          side: BorderSide(
            color: controller.filter == f ? colors.accent : colors.border,
            width: controller.filter == f ? 2 : 1,
          ),
          labelStyle: theme.textTheme.labelLarge?.copyWith(
            color: controller.filter == f ? colors.accent : colors.text,
          ),
          onSelected: (_) => controller.setFilter(f),
        ),
    ];
    if (width < 360) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppStrings.resultsShow,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
          ),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: chips),
        ],
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          AppStrings.resultsShow,
          style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
        ),
        ...chips,
      ],
    );
  }

  Widget _buildQuestion(
    BuildContext context,
    ResultsController controller,
    int i,
  ) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final session = controller.session;
    final num = session.ids[i];
    final view = controller.questionView(i);
    final status = session.status(i);
    final verdictColor = status == 'correct'
        ? colors.okb
        : status == 'wrong'
        ? colors.badb
        : colors.muted;
    final marked = session.flags.contains(i);
    final favorite = controller.isFavorite(i);
    final difficult = controller.isDifficult(i);
    final note = controller.noteFor(i);
    final order = session.order[i];

    final children = <Widget>[
      QuestionCard(
        key: ValueKey('results-card-$i'),
        header: AppStrings.resultsHeader(
          index: i,
          num: num,
          status: status,
          marked: marked,
        ),
        headerStyle: theme.textTheme.labelLarge?.copyWith(
          color: verdictColor,
          fontWeight: FontWeight.w700,
        ),
        headerTrailing: [
          IconButton(
            key: ValueKey('results-fav-$i'),
            tooltip: favorite
                ? AppStrings.resultsFavouriteActive
                : AppStrings.resultsFavourite,
            onPressed: () => unawaited(_toggleField(i, 'favorite')),
            icon: Icon(
              favorite ? Icons.star : Icons.star_border,
              color: favorite ? colors.flag : null,
            ),
          ),
          OutlinedButton.icon(
            key: ValueKey('results-diff-$i'),
            onPressed: () => unawaited(_toggleField(i, 'difficult')),
            icon: Icon(
              difficult
                  ? Icons.local_fire_department
                  : Icons.local_fire_department_outlined,
              size: 18,
              color: difficult ? colors.badb : null,
            ),
            label: Text(
              difficult ? AppStrings.resultsHardActive : AppStrings.resultsHard,
            ),
          ),
          OutlinedButton.icon(
            key: ValueKey('results-tool-note-$i'),
            onPressed: () => unawaited(_editNote(i)),
            icon: const Icon(Icons.edit_note, size: 18),
            label: const Text(AppStrings.resultsNoteTool),
          ),
        ],
        stem: _mapBlocks(view.stem),
        padding: const EdgeInsets.all(14),
      ),
    ];
    for (var k = 0; k < order.length; k++) {
      final oi = order[k];
      final option = oi >= 0 && oi < view.options.length
          ? view.options[oi]
          : null;
      final isCorrect = option?.correct ?? false;
      final chosen = session.ans[i] == oi;
      final state = isCorrect
          ? OptionState.correct
          : (chosen ? OptionState.wrong : OptionState.normal);
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: OptionRow(
            key: ValueKey('results-option-$i-$k'),
            letter: k < optionLetters.length ? optionLetters[k] : '?',
            blocks: _mapBlocks(option?.blocks ?? const []),
            state: state,
          ),
        ),
      );
    }
    if (note.isNotEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
          child: Row(
            key: ValueKey('results-note-$i'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.edit_note, size: 18, color: colors.muted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  note,
                  softWrap: true,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }

  static List<QuestionBlock> _mapBlocks(List<ResultsBlock> blocks) => [
    for (final block in blocks)
      switch (block) {
        ResultsTextBlock(:final text) => QuestionTextBlock(text),
        ResultsImageBlock(:final width, :final height, :final rgba) =>
          QuestionImageBlock(width: width, height: height, rgba: rgba),
      },
  ];
}

/// Score ring: track circle, coloured progress arc and the percentage in the centre
/// (`ResultsScreen.ring`).
class _ScoreRing extends StatelessWidget {
  const _ScoreRing({
    required this.percent,
    required this.ringText,
    required this.color,
    required this.size,
  });

  final double percent;
  final String ringText;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      label: AppStrings.resultsScoreSemantics(ringText),
      child: ExcludeSemantics(
        child: SizedBox(
          key: const ValueKey('results-ring'),
          width: size,
          height: size,
          child: CustomPaint(
            painter: _ScoreRingPainter(
              percent: percent,
              color: color,
              track: colors.border,
            ),
            child: Center(
              child: Text(
                ringText,
                key: const ValueKey('results-ring-text'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScoreRingPainter extends CustomPainter {
  const _ScoreRingPainter({
    required this.percent,
    required this.color,
    required this.track,
  });

  final double percent;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final inset = side * 12 / 130;
    final stroke = side * 12 / 130;
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: math.max(0.0, side / 2 - inset),
    );
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawCircle(rect.center, rect.width / 2, trackPaint);
    if (percent > 0) {
      final deg = math.min(359.9, 3.6 * percent);
      final arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt
        ..color = color;
      canvas.drawArc(rect, -math.pi / 2, deg * math.pi / 180, false, arcPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ScoreRingPainter oldDelegate) =>
      oldDelegate.percent != percent ||
      oldDelegate.color != color ||
      oldDelegate.track != track;
}
