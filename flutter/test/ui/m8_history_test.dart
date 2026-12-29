import 'dart:convert';
import 'dart:io';

import 'package:exam_trainer/app/routes.dart';
import 'package:exam_trainer/ui/screens/history_screen.dart';
import 'package:exam_trainer/ui/screens/results_screen.dart';
import 'package:exam_trainer/ui/screens/setup_screen.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../m5_test_utils.dart';
import '../m7_test_utils.dart';
import '../m8_test_utils.dart';

const _config = {
  'pdf_id': 1,
  'mode': 'standard',
  'count': 3,
  'shuffle_options': false,
  'time_limit_min': null,
  'lives': 1,
  'revision': false,
  'source': 'pool',
  'source_label': '',
};

Future<int> _seedReviewExam(
  M5Env env,
  int pdfId,
  dynamic bank, {
  String pdfName = 'Sample',
  String finishedAt = '2026-12-26T12:00:00',
}) {
  return env.db.examsDao.saveExam(
    {
      'pdf_id': pdfId,
      'pdf_name': pdfName,
      'mode': 'standard',
      'kind': 'exam',
      'source': 'pool',
      'started_at': '2026-12-26T11:50:00',
      'finished_at': finishedAt,
      'n_questions': 3,
      'correct': 2,
      'wrong': 1,
      'unanswered': 0,
      'score': 66.7,
      'duration': 65.0,
      'config': jsonEncode({..._config, 'pdf_id': pdfId}),
    },
    [
      {
        'pos': 0,
        'qnum': 1,
        'fp': bank.fp(1),
        'chosen': 1,
        'correct': 1,
        'flagged': 1,
        'opt_order': [0, 1, 2, 3],
      },
      {
        'pos': 1,
        'qnum': 2,
        'fp': bank.fp(2),
        'chosen': 0,
        'correct': 1,
        'flagged': 0,
        'opt_order': [0, 1, 2, 3],
      },
      {
        'pos': 2,
        'qnum': 3,
        'fp': bank.fp(3),
        'chosen': 0,
        'correct': 0,
        'flagged': 0,
        'opt_order': [0, 1, 2, 3],
      },
    ],
  );
}

Future<(int, int)> _seedExams(M5Env env) async {
  final alpha = await env.seedPdf(name: 'Alpha');
  final beta = await env.seedPdfCopy(
    fixture: 'azerbaijani.pdf',
    fileName: 'beta.pdf',
    name: 'Beta',
  );
  final e1 = await env.seedExam(
    pdfId: alpha.id,
    pdfName: 'Alpha',
    mode: 'standard',
    finishedAt: '2026-12-24T10:30:00',
    score: 80.0,
    duration: 125.0,
  );
  final e2 = await env.db.examsDao.saveExam({
    'pdf_id': beta.id,
    'pdf_name': 'Beta',
    'mode': 'survival',
    'kind': 'revision',
    'source': 'mistakes',
    'started_at': '2026-12-25T08:55:30',
    'finished_at': '2026-12-25T09:00:00',
    'n_questions': 4,
    'correct': 3,
    'wrong': 1,
    'unanswered': 0,
    'score': 66.0,
    'duration': 270.0,
    'config': '{}',
  }, const []);
  return (e1, e2);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('History empty state', () {
    testWidgets('shows No exams yet and Start an exam opens Setup', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm8_hist_empty_');
      addTearDown(env.dispose);
      await pumpM8(tester, env, route: AppRoutes.history);
      expect(find.byType(HistoryScreen), findsOneWidget);
      expect(find.text(AppStrings.historyTitle), findsWidgets);
      expect(find.text(AppStrings.historySubtitle), findsOneWidget);
      expect(find.text(AppStrings.noExamsTitle), findsOneWidget);
      expect(find.text(AppStrings.noExamsMessage), findsOneWidget);
      await tapM8(tester, find.text(AppStrings.startAnExam));
      await tester.pumpAndSettle();
      expect(find.byType(SetupScreen), findsOneWidget);
    });
  });

  group('History list', () {
    testWidgets(
      'lists records newest first with Python columns and formatting',
      (tester) async {
        final env = await M5Env.create(prefix: 'm8_hist_rows_');
        addTearDown(env.dispose);
        await _seedExams(env);
        await pumpM8(tester, env, route: AppRoutes.history);
        for (final header in [
          AppStrings.colDate,
          AppStrings.colPdf,
          AppStrings.colMode,
          AppStrings.colQuestions,
          AppStrings.colCorrect,
          AppStrings.colWrong,
          AppStrings.colUnanswered,
          AppStrings.colScore,
          AppStrings.colTime,
        ]) {
          expect(find.text(header), findsOneWidget);
        }
        expect(find.text('2026-12-25 09:00'), findsOneWidget);
        expect(find.text('2026-12-24 10:30'), findsOneWidget);
        expect(find.text('Beta'), findsOneWidget);
        expect(find.text('Alpha'), findsOneWidget);
        expect(find.text('Survival ↻'), findsOneWidget);
        expect(find.text('Standard'), findsOneWidget);
        expect(find.text('66%'), findsOneWidget);
        expect(find.text('80%'), findsOneWidget);
        expect(find.text('04:30'), findsOneWidget);
        expect(find.text('02:05'), findsOneWidget);
        // Newest first: Beta row is above Alpha row.
        final yBeta = tester.getTopLeft(find.text('2026-12-25 09:00')).dy;
        final yAlpha = tester.getTopLeft(find.text('2026-12-24 10:30')).dy;
        expect(yBeta, lessThan(yAlpha));
      },
    );

    testWidgets('PDF filter limits rows and includes soft-removed PDFs', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm8_hist_filter_');
      addTearDown(env.dispose);
      await _seedExams(env);
      final removedId = await env.db.pdfDao.addPdf(
        path: p.join(env.dir.path, 'removed.pdf'),
        name: 'Removed PDF',
        sha256: 'removed-sha',
        size: 100,
        mtime: 1.0,
        qCount: 1,
      );
      await env.db.pdfDao.removePdf(removedId);
      await pumpM8(tester, env, route: AppRoutes.history);

      await tapM8(tester, find.byKey(const ValueKey('history-pdf')));
      await tester.pumpAndSettle();
      expect(find.text('Removed PDF'), findsWidgets);
      await tester.tap(find.text('Beta').last);
      await tester.pumpAndSettle();
      expect(find.text('Beta'), findsWidgets);
      expect(find.text('Alpha'), findsNothing);
      expect(find.text('2026-12-25 09:00'), findsOneWidget);
      expect(find.text('2026-12-24 10:30'), findsNothing);
    });
  });

  group('History review and invalid records', () {
    testWidgets(
      'selecting an exam and Open / review opens Results in review mode',
      (tester) async {
        final env = await M5Env.create(prefix: 'm8_hist_review_');
        addTearDown(env.dispose);
        final pdf = await env.seedPdf(name: 'Sample');
        final bank = (await env.state.examFlow!.openBank(pdf.id)).bank;
        final examId = await _seedReviewExam(env, pdf.id, bank);
        await pumpM8(tester, env, route: AppRoutes.history);

        // No selection first -> Python info dialog.
        await tapM8(tester, find.byKey(const ValueKey('history-open')));
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.selectExamFirst), findsOneWidget);
        await dismissMessageDialog(tester);

        await tapM8(tester, find.text('2026-12-26 12:00'));
        await tapM8(tester, find.byKey(const ValueKey('history-open')));
        await waitForM8(
          tester,
          () => find.byType(ResultsScreen).evaluate().isNotEmpty,
          reason: 'Results review',
        );
        expect(find.textContaining('review'), findsWidgets);
        expect(find.text('2 / 3 correct'), findsOneWidget);
        expect(find.byKey(const ValueKey('results-history')), findsOneWidget);
        expect(examId, greaterThan(0));
      },
    );

    testWidgets('deleted PDF reference shows the Python warning', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm8_hist_gone_pdf_');
      addTearDown(env.dispose);
      final pdf = await env.seedPdf(name: 'Sample');
      final examId = await env.seedExam(
        pdfId: pdf.id,
        pdfName: 'Sample',
        finishedAt: '2026-12-26T12:00:00',
      );
      await env.db.execute('UPDATE exams SET pdf_id=9999 WHERE id=?', [examId]);
      await pumpM8(tester, env, route: AppRoutes.history);
      await tapM8(tester, find.text('2026-12-26 12:00'));
      await tapM8(tester, find.byKey(const ValueKey('history-open')));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.historyPdfGoneMessage), findsOneWidget);
      await dismissMessageDialog(tester);
    });

    testWidgets('vanished questions show the Python warning', (tester) async {
      final env = await M5Env.create(prefix: 'm8_hist_gone_q_');
      addTearDown(env.dispose);
      final pdf = await env.seedPdf(name: 'Sample');
      await env.db.examsDao.saveExam(
        {
          'pdf_id': pdf.id,
          'pdf_name': 'Sample',
          'mode': 'standard',
          'kind': 'exam',
          'source': 'pool',
          'started_at': '2026-12-26T11:50:00',
          'finished_at': '2026-12-26T12:00:00',
          'n_questions': 1,
          'correct': 0,
          'wrong': 0,
          'unanswered': 1,
          'score': 0.0,
          'duration': 60.0,
          'config': jsonEncode({..._config, 'pdf_id': pdf.id, 'count': 1}),
        },
        [
          {
            'pos': 0,
            'qnum': 99,
            'fp': 'gone-fp',
            'chosen': null,
            'correct': 0,
            'flagged': 0,
            'opt_order': [0, 1, 2, 3],
          },
        ],
      );
      await pumpM8(tester, env, route: AppRoutes.history);
      await tapM8(tester, find.text('2026-12-26 12:00'));
      await tapM8(tester, find.byKey(const ValueKey('history-open')));
      await waitForM8(
        tester,
        () => find
            .text(AppStrings.historyQuestionsGoneMessage)
            .evaluate()
            .isNotEmpty,
        reason: 'vanished questions warning',
      );
      await dismissMessageDialog(tester);
    });

    testWidgets('missing PDF file shows the Cannot open error', (tester) async {
      final env = await M5Env.create(prefix: 'm8_hist_missing_file_');
      addTearDown(env.dispose);
      final copy = copyFixture(env, 'sample_40.pdf', 'gone.pdf');
      final pdf = await env.seedPdf(name: 'Moved', sourcePath: copy);
      final bank = (await env.state.examFlow!.openBank(pdf.id)).bank;
      await _seedReviewExam(
        env,
        pdf.id,
        bank,
        pdfName: 'Moved',
        finishedAt: '2026-12-26T12:00:00',
      );
      File(copy).deleteSync();
      env.library.forget(pdf.id);
      await pumpM8(tester, env, route: AppRoutes.history);
      await tapM8(tester, find.text('2026-12-26 12:00'));
      await tapM8(tester, find.byKey(const ValueKey('history-open')));
      await waitForM8(
        tester,
        () =>
            find.text(AppStrings.cannotOpenPdf('Moved')).evaluate().isNotEmpty,
        reason: 'open error dialog',
      );
      expect(find.textContaining('The file was not found.'), findsOneWidget);
      await dismissMessageDialog(tester);
    });
  });

  group('History export CSV', () {
    testWidgets(
      'exports the current filtered list with Python CSV format and toast',
      (tester) async {
        final save = FakeFileSavePicker();
        final env = await M5Env.create(
          prefix: 'm8_hist_csv_',
          fileSavePicker: save,
        );
        addTearDown(env.dispose);
        await _seedExams(env);
        await pumpM8(tester, env, route: AppRoutes.history);
        // Filter to Beta only; CSV must contain the one filtered exam.
        await tapM8(tester, find.byKey(const ValueKey('history-pdf')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Beta').last);
        await tester.pumpAndSettle();
        final out = p.join(env.dir.path, 'history.csv');
        save.enqueue(out);
        await tapM8(tester, find.byKey(const ValueKey('history-export')));
        await waitForM8(
          tester,
          () =>
              File(out).existsSync() &&
              find
                  .text(AppStrings.exportedExams(1, 'history.csv'))
                  .evaluate()
                  .isNotEmpty,
          reason: 'history CSV export',
        );
        final call = save.calls.single;
        expect(call['title'], AppStrings.exportHistoryTitle);
        expect(call['typeLabel'], AppStrings.exportHistoryType);
        expect(call['suggestedName'], startsWith('exam-history-'));
        expect(call['suggestedName'], endsWith('.csv'));
        final bytes = File(out).readAsBytesSync();
        expect(bytes.take(3), [0xEF, 0xBB, 0xBF]);
        final text = utf8.decode(bytes.skip(3).toList());
        final lines = text.split('\r\n');
        expect(
          lines.first,
          'Date,PDF,Mode,Kind,Questions,Correct,Wrong,Unanswered,Score %,'
          'Time (seconds),Time',
        );
        expect(
          lines[1],
          startsWith('2026-12-25 09:00:00,Beta,Survival,revision,'),
        );
        expect(lines[1], endsWith(',66.0,270,04:30'));
        expect(
          find.text(AppStrings.exportedExams(1, 'history.csv')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'cancel writes nothing; write failure shows Export error dialog',
      (tester) async {
        final save = FakeFileSavePicker();
        final env = await M5Env.create(
          prefix: 'm8_hist_csv_err_',
          fileSavePicker: save,
        );
        addTearDown(env.dispose);
        await _seedExams(env);
        await pumpM8(tester, env, route: AppRoutes.history);
        save.enqueue(null);
        await tapM8(tester, find.byKey(const ValueKey('history-export')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Exported'), findsNothing);

        final dirPath = p.join(env.dir.path, 'dir');
        Directory(dirPath).createSync();
        save.enqueue(dirPath);
        await tapM8(tester, find.byKey(const ValueKey('history-export')));
        await waitForM8(
          tester,
          () => find.text(AppStrings.exportTitle).evaluate().isNotEmpty,
          reason: 'history export error',
        );
        expect(
          find.textContaining('The file could not be written:'),
          findsOneWidget,
        );
        await dismissMessageDialog(tester);
      },
    );
  });

  group('History delete', () {
    testWidgets(
      'Delete selected needs a selection; confirm deletes the record',
      (tester) async {
        final env = await M5Env.create(prefix: 'm8_hist_delete_');
        addTearDown(env.dispose);
        final (e1, e2) = await _seedExams(env);
        await pumpM8(tester, env, route: AppRoutes.history);

        // No selection: silently does nothing.
        await tapM8(tester, find.byKey(const ValueKey('history-delete')));
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.deleteExamTitle), findsNothing);
        expect((await env.db.examsDao.listExams()).length, 2);

        // Select Alpha record and cancel.
        await tapM8(tester, find.text('2026-12-24 10:30'));
        await tapM8(tester, find.byKey(const ValueKey('history-delete')));
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.deleteExamTitle), findsOneWidget);
        expect(find.text(AppStrings.deleteExamMessage), findsOneWidget);
        await tester.tap(
          find.widgetWithText(OutlinedButton, AppStrings.cancel),
        );
        await tester.pumpAndSettle();
        expect((await env.db.examsDao.listExams()).length, 2);

        // Confirm deletes only the selected record.
        await tapM8(tester, find.byKey(const ValueKey('history-delete')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(OutlinedButton, AppStrings.deleteLabel).last,
        );
        await tester.pumpAndSettle();
        expect(find.text('2026-12-24 10:30'), findsNothing);
        expect(find.text('2026-12-25 09:00'), findsOneWidget);
        final remaining = await env.db.examsDao.listExams();
        expect(remaining.map((e) => e.id), [e2]);
        expect(remaining.any((e) => e.id == e1), isFalse);
      },
    );
  });
}
