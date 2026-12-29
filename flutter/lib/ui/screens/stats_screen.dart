import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../controllers/stats_controller.dart';
import '../../core/formatters.dart';
import '../dialogs/confirm_dialogs.dart';
import '../shell/app_shell.dart';
import '../shell/navigation_destinations.dart';
import '../strings.dart';
import '../theme/app_colors.dart';
import '../widgets/adaptive_table.dart';
import '../widgets/app_card.dart';
import '../widgets/app_chart.dart';
import '../widgets/empty_state.dart';
import '../widgets/page_body.dart';
import '../widgets/section_heading.dart';
import '../widgets/stat_card.dart';
import 'import_feedback.dart';

/// Statistics dashboard (`ui/stats_screen.py`): six overall tiles, 7/30-day summaries,
/// latest-score line chart, daily answered bar chart with 30/7 switch, per-PDF table and CSV.
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  StatsController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    final state = AppScope.read(context);
    final controller = StatsController(stats: state.stats);
    _controller = controller;
    unawaited(controller.load());
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return ShellScaffold(
      destination: AppDestination.stats,
      child: AnimatedBuilder(
        animation: controller ?? const AlwaysStoppedAnimation(0),
        builder: (context, _) {
          if (controller == null || controller.loading) {
            return const PageBody(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionHeading(
                    title: AppStrings.statistics,
                    subtitle: AppStrings.statsSubtitle,
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ],
              ),
            );
          }
          return PageBody(child: _content(context, controller));
        },
      ),
    );
  }

  Widget _content(BuildContext context, StatsController controller) {
    if (controller.error != null && !controller.hasExams) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeading(
            title: AppStrings.statistics,
            subtitle: AppStrings.statsSubtitle,
          ),
          AppCard(
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(controller.error!),
                OutlinedButton(
                  key: const ValueKey('stats-retry'),
                  onPressed: controller.load,
                  child: const Text(AppStrings.tryAgain),
                ),
              ],
            ),
          ),
        ],
      );
    }
    if (!controller.hasExams) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeading(
            title: AppStrings.statistics,
            subtitle: AppStrings.statsSubtitle,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: EmptyState(
              icon: Icons.bar_chart,
              title: AppStrings.noStatsTitle,
              message: AppStrings.noStatsMessage,
              actionLabel: AppStrings.startAnExam,
              onAction: _startExam,
            ),
          ),
        ],
      );
    }
    final colors = context.colors;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final phone = width < 600;
        final overview = controller.overview;
        final tiles = <Widget>[
          StatCard(
            value: '${overview['exams'] ?? 0}',
            caption: AppStrings.examsCompleted,
          ),
          StatCard(
            value: '${overview['answered'] ?? 0}',
            caption: AppStrings.questionsAnswered,
          ),
          StatCard(
            value: fmtPct(overview['accuracy'] as num?),
            caption: AppStrings.overallAccuracy,
            color: colors.okb,
          ),
          StatCard(
            value: fmtPct(overview['avg_score'] as num?),
            caption: AppStrings.averageScore,
          ),
          StatCard(
            value: fmtPct(overview['best'] as num?),
            caption: AppStrings.highestScore,
            color: colors.okb,
          ),
          StatCard(
            value: fmtDuration(overview['time'] as num?),
            caption: AppStrings.totalStudyTime,
            color: colors.accent,
          ),
        ];
        final scoreLabels = <String>[
          for (var i = 0; i < controller.recent.length; i++) '${i + 1}',
        ];
        final scoreValues = <num?>[
          for (final e in controller.recent) e['score'] as num?,
        ];
        final daily = controller.daily;
        final dailyLabels = <String>[
          for (final d in daily)
            (d['date'] as String? ?? '').length >= 10
                ? (d['date'] as String).substring(5)
                : (d['date'] as String? ?? ''),
        ];
        final dailyValues = <num?>[
          for (final d in daily) d['answered'] as num?,
        ];
        final scoreSummary = _chartSummary(
          'Line',
          scoreLabels,
          scoreValues,
          '%',
        );
        final dailySummary = _chartSummary('Bar', dailyLabels, dailyValues, '');
        final table = AdaptiveTable<Map<String, Object?>>(
          key: const ValueKey('stats-per-pdf-table'),
          rows: controller.perPdf,
          rowKey: (row) => row,
          minTableWidth: 760,
          emptyText: AppStrings.noDataYet,
          columns: [
            AppTableColumn<Map<String, Object?>>(
              label: AppStrings.colPdf,
              width: 220,
              cell: (d) => Text(
                '${d['name'] ?? ''}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            AppTableColumn<Map<String, Object?>>(
              label: AppStrings.colExams,
              width: 70,
              numeric: true,
              cell: (d) => Text('${d['exams'] ?? 0}'),
            ),
            AppTableColumn<Map<String, Object?>>(
              label: AppStrings.colAnswered,
              width: 85,
              numeric: true,
              cell: (d) => Text('${d['answered'] ?? 0}'),
            ),
            AppTableColumn<Map<String, Object?>>(
              label: AppStrings.colAccuracy,
              width: 85,
              numeric: true,
              cell: (d) => Text(fmtPct(d['accuracy'] as num?)),
            ),
            AppTableColumn<Map<String, Object?>>(
              label: AppStrings.colAvgScore,
              width: 85,
              numeric: true,
              cell: (d) => Text(fmtPct(d['avg_score'] as num?)),
            ),
            AppTableColumn<Map<String, Object?>>(
              label: AppStrings.colBest,
              width: 70,
              numeric: true,
              cell: (d) => Text(fmtPct(d['best'] as num?)),
            ),
            AppTableColumn<Map<String, Object?>>(
              label: AppStrings.colStudyTime,
              width: 95,
              numeric: true,
              cell: (d) => Text(fmtDuration(d['time'] as num?)),
            ),
          ],
          cardBuilder: (context, d, _) {
            final theme = Theme.of(context);
            final muted = theme.textTheme.bodySmall?.copyWith(
              color: colors.muted,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${d['name'] ?? ''}',
                  style: theme.textTheme.labelLarge,
                  softWrap: true,
                ),
                const SizedBox(height: 4),
                Text(
                  '${d['exams'] ?? 0} ${AppStrings.colExams.toLowerCase()}'
                  '   ·   ${d['answered'] ?? 0} answered'
                  '   ·   ${AppStrings.colAccuracy.toLowerCase()} '
                  '${fmtPct(d['accuracy'] as num?)}',
                  style: muted,
                  softWrap: true,
                ),
                const SizedBox(height: 2),
                Text(
                  '${AppStrings.colAvgScore} ${fmtPct(d['avg_score'] as num?)}'
                  '   ·   ${AppStrings.colBest} ${fmtPct(d['best'] as num?)}'
                  '   ·   ${fmtDuration(d['time'] as num?)}',
                  style: muted,
                  softWrap: true,
                ),
              ],
            );
          },
        );
        final exportButton = OutlinedButton.icon(
          key: const ValueKey('stats-export'),
          onPressed: _exportCsv,
          icon: const Icon(Icons.download_outlined),
          label: const Text(AppStrings.exportStatsCsv),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeading(
              title: AppStrings.statistics,
              subtitle: AppStrings.statsSubtitle,
            ),
            _statGrid(tiles, width),
            const SizedBox(height: 8),
            _periodPair(context, controller, width),
            const SizedBox(height: 12),
            AppCard(
              margin: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    AppStrings.scoreLatestTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  AppChart(
                    key: const ValueKey('stats-score-chart'),
                    kind: AppChartKind.line,
                    labels: scoreLabels,
                    values: scoreValues,
                    yMax: 100,
                    unit: '%',
                    height: phone ? 170 : 200,
                    semanticSummary: scoreSummary,
                  ),
                ],
              ),
            ),
            AppCard(
              margin: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(
                        AppStrings.dailyQuestionsTitle,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          ChoiceChip(
                            key: const ValueKey('stats-days-30'),
                            label: const Text(AppStrings.days30),
                            selected: controller.dailyDays == 30,
                            onSelected: (_) =>
                                unawaited(controller.setDailyDays(30)),
                          ),
                          ChoiceChip(
                            key: const ValueKey('stats-days-7'),
                            label: const Text(AppStrings.days7),
                            selected: controller.dailyDays == 7,
                            onSelected: (_) =>
                                unawaited(controller.setDailyDays(7)),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AppChart(
                    key: const ValueKey('stats-daily-chart'),
                    kind: AppChartKind.bar,
                    labels: dailyLabels,
                    values: dailyValues,
                    height: phone ? 170 : 200,
                    emptyText: AppStrings.dailyEmpty,
                    semanticSummary: dailySummary,
                  ),
                ],
              ),
            ),
            AppCard(
              margin: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    AppStrings.perPdfTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  table,
                ],
              ),
            ),
            if (phone)
              SizedBox(width: double.infinity, child: exportButton)
            else
              Align(alignment: Alignment.centerLeft, child: exportButton),
          ],
        );
      },
    );
  }

  static String _chartSummary(
    String kind,
    List<String> labels,
    List<num?> values,
    String unit,
  ) {
    final parts = <String>[];
    final n = labels.length < values.length ? labels.length : values.length;
    for (var i = 0; i < n; i++) {
      final v = values[i];
      parts.add(
        '${labels[i]}: ${v == null ? 'no data' : '${ChartMath.formatAxisValue(v)}$unit'}',
      );
    }
    return '$kind chart. ${parts.join(', ')}';
  }

  static Widget _statGrid(List<Widget> tiles, double width) {
    final cols = width >= 1000 ? 6 : (width >= 600 ? 3 : 2);
    final rows = <Widget>[];
    for (var start = 0; start < tiles.length; start += cols) {
      final slice = tiles.sublist(
        start,
        start + cols > tiles.length ? tiles.length : start + cols,
      );
      rows.add(
        Padding(
          padding: EdgeInsets.only(
            bottom: start + cols < tiles.length ? 10 : 0,
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < cols; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: i < slice.length
                        ? slice[i]
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: rows,
    );
  }

  static Widget _periodCard(
    BuildContext context,
    String title,
    Map<String, Object?> d,
  ) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final exams = (d['exams'] as num?)?.toInt() ?? 0;
    final answered = (d['answered'] as num?)?.toInt() ?? 0;
    final line = exams == 0
        ? AppStrings.noExamsInPeriod
        : AppStrings.statsPeriodSummary(
            exams: exams,
            answered: answered,
            accuracy: fmtPct(d['accuracy'] as num?),
            avgScore: fmtPct(d['avg_score'] as num?),
          );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(
            line,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
            softWrap: true,
          ),
        ],
      ),
    );
  }

  static Widget _periodPair(
    BuildContext context,
    StatsController controller,
    double width,
  ) {
    final left = _periodCard(context, AppStrings.last7Days, controller.last7);
    final right = _periodCard(
      context,
      AppStrings.last30Days,
      controller.last30,
    );
    if (width >= 680) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: left),
            const SizedBox(width: 10),
            Expanded(child: right),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [left, const SizedBox(height: 10), right],
    );
  }

  void _startExam() {
    Navigator.of(context).pushReplacementNamed(AppRoutes.setup);
  }

  Future<void> _exportCsv() async {
    final controller = _controller;
    if (controller == null) return;
    final savePicker = AppScope.read(context).fileSavePicker;
    if (savePicker == null) return;
    final path = await savePicker.pickSavePath(
      title: AppStrings.exportStatsTitle,
      suggestedName: defaultFilename('exam-statistics', 'csv'),
      typeLabel: AppStrings.exportStatsType,
      extensions: const ['csv'],
      defaultExtension: 'csv',
    );
    if (path == null || path.isEmpty || !mounted) return;
    try {
      await controller.exportCsv(path);
      if (!mounted) return;
      showAppToast(context, AppStrings.savedFile(p.basename(path)));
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
}
