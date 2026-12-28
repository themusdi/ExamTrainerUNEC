import 'dart:convert';
import 'dart:io';

import 'package:exam_trainer/app/routes.dart';
import 'package:exam_trainer/core/formatters.dart';
import 'package:exam_trainer/services/file_save_service.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:exam_trainer/ui/widgets/app_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../m5_test_utils.dart';
import '../m7_test_utils.dart';
import '../m8_test_utils.dart';
import '../m9_test_utils.dart';

Future<M5Env> statsEnv({FileSavePicker? savePicker}) => M5Env.create(
  prefix: 'm9_ui_stats_',
  statsToday: () => DateTime(2026, 12, 24),
  fileSavePicker: savePicker,
);

void main() {
  testWidgets(
    'empty statistics shows the guide and Start an exam opens Setup',
    (tester) async {
      final env = await statsEnv();
      addTearDown(env.dispose);
      await pumpM8(tester, env, route: AppRoutes.stats, settle: false);
      await waitForM8(
        tester,
        () => find.text(AppStrings.noStatsTitle).evaluate().isNotEmpty,
        reason: 'empty stats',
      );
      expect(find.text(AppStrings.statistics), findsWidgets);
      expect(find.text(AppStrings.statsSubtitle), findsOneWidget);
      expect(find.text(AppStrings.noStatsMessage), findsOneWidget);
      expect(find.byKey(const ValueKey('stats-export')), findsNothing);
      await tapM8(tester, find.text(AppStrings.startAnExam));
      await waitForM8(
        tester,
        () => find.text(AppStrings.setupTitle).evaluate().isNotEmpty,
        reason: 'Setup screen',
      );
      expect(find.text(AppStrings.setupSubtitle), findsOneWidget);
    },
  );

  testWidgets(
    'populated statistics show tiles, periods, charts, table and switch',
    (tester) async {
      final env = await statsEnv();
      addTearDown(env.dispose);
      await seedM9Stats(env);
      await pumpM8(tester, env, route: AppRoutes.stats, settle: false);
      await waitForM8(
        tester,
        () => find
            .byKey(const ValueKey('stats-score-chart'))
            .evaluate()
            .isNotEmpty,
        reason: 'loaded stats',
      );

      // Tiles.
      expect(find.text('3'), findsWidgets);
      expect(find.text('18'), findsWidgets);
      expect(find.text(fmtPct(14 / 18 * 100)), findsWidgets);
      expect(find.text(fmtPct(220 / 3)), findsWidgets);
      expect(find.text(fmtPct(100)), findsWidgets);
      expect(find.text(fmtDuration(210)), findsWidgets);
      for (final caption in [
        AppStrings.examsCompleted,
        AppStrings.questionsAnswered,
        AppStrings.overallAccuracy,
        AppStrings.averageScore,
        AppStrings.highestScore,
        AppStrings.totalStudyTime,
      ]) {
        expect(find.text(caption), findsWidgets, reason: caption);
      }

      // 7/30 day summaries: last7 = today + 4 days ago; last30 adds 24 days ago.
      final last7 = AppStrings.statsPeriodSummary(
        exams: 2,
        answered: 14,
        accuracy: fmtPct(12 / 14 * 100),
        avgScore: fmtPct(85),
      );
      final last30 = AppStrings.statsPeriodSummary(
        exams: 3,
        answered: 18,
        accuracy: fmtPct(14 / 18 * 100),
        avgScore: fmtPct(220 / 3),
      );
      expect(find.text(AppStrings.last7Days), findsOneWidget);
      expect(find.text(AppStrings.last30Days), findsOneWidget);
      expect(find.text(last7), findsOneWidget);
      expect(find.text(last30), findsOneWidget);

      // Score line chart: oldest -> newest scores, fixed 0..100 axis.
      final scoreChart = tester.widget<AppChart>(
        find.byKey(const ValueKey('stats-score-chart')),
      );
      expect(scoreChart.kind, AppChartKind.line);
      expect(scoreChart.values, [50, 100, 70]);
      expect(scoreChart.labels, ['1', '2', '3']);
      expect(scoreChart.yMax, 100);
      expect(scoreChart.unit, '%');

      // Daily bar chart starts at 30 days with real per-day values.
      AppChart dailyChart() => tester.widget<AppChart>(
        find.byKey(const ValueKey('stats-daily-chart')),
      );
      expect(dailyChart().kind, AppChartKind.bar);
      expect(dailyChart().values.length, 30);
      expect(dailyChart().labels.first, '11-25');
      expect(dailyChart().labels.last, '12-24');
      expect(dailyChart().values.last, 9);
      expect(dailyChart().values[25], 5); // 2026-12-20
      expect(dailyChart().emptyText, AppStrings.dailyEmpty);
      expect(
        tester
            .widget<ChoiceChip>(find.byKey(const ValueKey('stats-days-30')))
            .selected,
        isTrue,
      );
      expect(
        tester
            .widget<ChoiceChip>(find.byKey(const ValueKey('stats-days-7')))
            .selected,
        isFalse,
      );

      await tester.pumpAndSettle();
      await tapM8(tester, find.byKey(const ValueKey('stats-days-7')));
      await waitForM8(
        tester,
        () => dailyChart().values.length == 7,
        reason: '7-day chart',
      );
      expect(dailyChart().labels.first, '12-18');
      expect(dailyChart().labels.last, '12-24');
      expect(dailyChart().values.last, 9);
      expect(
        tester
            .widget<ChoiceChip>(find.byKey(const ValueKey('stats-days-7')))
            .selected,
        isTrue,
      );
      await tapM8(tester, find.byKey(const ValueKey('stats-days-30')));
      await waitForM8(
        tester,
        () => dailyChart().values.length == 30,
        reason: '30-day chart',
      );

      // Per-PDF table includes the removed PDF name and its numbers.
      expect(find.text(AppStrings.perPdfTitle), findsOneWidget);
      expect(find.byKey(const ValueKey('stats-per-pdf-table')), findsOneWidget);
      expect(find.text('Algebra'), findsWidgets);
      expect(find.text('Old Physics (removed)'), findsOneWidget);
      expect(find.text(fmtPct(9 / 13 * 100)), findsWidgets);
      expect(find.text(fmtDuration(150)), findsWidgets);
      expect(find.text(fmtDuration(60)), findsWidgets);
      expect(find.text(AppStrings.exportStatsCsv), findsOneWidget);
    },
  );

  testWidgets('exams older than 30 days show "No exams in this period."', (
    tester,
  ) async {
    final env = await statsEnv();
    addTearDown(env.dispose);
    await env.seedExam(
      pdfId: null,
      pdfName: 'Ancient',
      finishedAt: '2026-09-01T10:00:00',
      score: 40,
      correct: 4,
      wrong: 6,
      unanswered: 0,
      n: 10,
    );
    await pumpM8(tester, env, route: AppRoutes.stats, settle: false);
    await waitForM8(
      tester,
      () =>
          find.byKey(const ValueKey('stats-score-chart')).evaluate().isNotEmpty,
      reason: 'loaded old stats',
    );
    expect(find.text(AppStrings.noExamsInPeriod), findsNWidgets(2));
    final daily = tester.widget<AppChart>(
      find.byKey(const ValueKey('stats-daily-chart')),
    );
    expect(daily.values.every((v) => v == 0), isTrue);
    expect(find.text('Ancient'), findsOneWidget);
  });

  testWidgets(
    'CSV export uses the save picker, writes fresh data and shows a toast',
    (tester) async {
      final picker = FakeFileSavePicker();
      final env = await statsEnv(savePicker: picker);
      addTearDown(env.dispose);
      await seedM9Stats(env);
      final out = p.join(env.dir.path, 'exported-stats.csv');
      picker.enqueue(out);
      await pumpM8(tester, env, route: AppRoutes.stats, settle: false);
      await waitForM8(
        tester,
        () => find.byKey(const ValueKey('stats-export')).evaluate().isNotEmpty,
        reason: 'loaded stats',
      );
      await tapM8(tester, find.byKey(const ValueKey('stats-export')));
      await waitForM8(
        tester,
        () => File(out).existsSync() && File(out).lengthSync() > 0,
        reason: 'CSV file written',
      );
      expect(picker.calls, hasLength(1));
      final call = picker.calls.single;
      expect(call['title'], AppStrings.exportStatsTitle);
      expect(call['typeLabel'], AppStrings.exportStatsType);
      expect(call['extensions'], ['csv']);
      expect(call['defaultExtension'], 'csv');
      expect(call['suggestedName'], startsWith('exam-statistics-'));
      expect(call['suggestedName'], endsWith('.csv'));
      final bytes = File(out).readAsBytesSync();
      expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
      final text = utf8.decode(bytes.sublist(3));
      expect(text, contains('Overall'));
      expect(text, contains('Exams,3'));
      expect(text, contains('Per PDF'));
      expect(text, contains('Algebra'));
      expect(text, contains('Old Physics (removed)'));
      expect(text, contains('Daily (last 30 days)'));
      expect(text, contains('Last 7 days'));
      await waitForM8(
        tester,
        () => find
            .text(AppStrings.savedFile(p.basename(out)))
            .evaluate()
            .isNotEmpty,
        reason: 'saved toast',
      );

      // Cancelling the picker writes nothing and shows no toast.
      final out2 = p.join(env.dir.path, 'cancelled.csv');
      picker.enqueue(null);
      await tapM8(tester, find.byKey(const ValueKey('stats-export')));
      await waitForM8(
        tester,
        () => picker.calls.length == 2,
        reason: 'second picker call',
      );
      expect(File(out2).existsSync(), isFalse);
      expect(picker.calls, hasLength(2));
    },
  );

  testWidgets('CSV write failure shows the export error dialog', (
    tester,
  ) async {
    final picker = FakeFileSavePicker();
    final env = await statsEnv(savePicker: picker);
    addTearDown(env.dispose);
    await seedM9Stats(env);
    // A directory path cannot be written as a file, triggering FileSystemException.
    picker.enqueue(env.dir.path);
    await pumpM8(tester, env, route: AppRoutes.stats, settle: false);
    await waitForM8(
      tester,
      () => find.byKey(const ValueKey('stats-export')).evaluate().isNotEmpty,
      reason: 'loaded stats',
    );
    await tapM8(tester, find.byKey(const ValueKey('stats-export')));
    await waitForM8(
      tester,
      () => find.text(AppStrings.exportTitle).evaluate().isNotEmpty,
      reason: 'export error dialog',
    );
    expect(
      find.textContaining('The file could not be written:'),
      findsOneWidget,
    );
    await tester.tap(find.text(AppStrings.ok));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.exportTitle), findsNothing);
  });
}
