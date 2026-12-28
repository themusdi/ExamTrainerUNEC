import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:exam_trainer/controllers/results_controller.dart';
import 'package:exam_trainer/data/models/exam_models.dart';
import 'package:exam_trainer/pdf/pdfium_engine.dart';
import 'package:exam_trainer/pdf/question_bank.dart';
import 'package:exam_trainer/ui/screens/exam_screen.dart';
import 'package:exam_trainer/ui/screens/history_screen.dart';
import 'package:exam_trainer/ui/screens/home_screen.dart';
import 'package:exam_trainer/ui/screens/results_screen.dart';
import 'package:exam_trainer/ui/screens/setup_screen.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:exam_trainer/ui/widgets/option_row.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../m5_test_utils.dart';
import '../m6_test_utils.dart';
import '../m7_test_utils.dart';

/// Seeds a history exam of 4 questions where one question no longer exists in the bank
/// (`practice` mode, 1 correct, 1 wrong, 2 unanswered, 1 marked).
Future<int> _seedMissingExam(M5Env env, QuestionBank bank, int pdfId) {
  final config = {
    'pdf_id': pdfId,
    'mode': 'practice',
    'count': 4,
    'shuffle_options': false,
    'time_limit_min': null,
    'lives': 1,
    'revision': false,
    'source': 'pool',
    'source_label': '',
  };
  return env.db.examsDao.saveExam(
    {
      'pdf_id': pdfId,
      'pdf_name': 'Sample',
      'mode': 'practice',
      'kind': 'exam',
      'source': 'pool',
      'started_at': '2026-12-20T09:00:00',
      'finished_at': '2026-12-20T09:05:00',
      'n_questions': 4,
      'correct': 1,
      'wrong': 1,
      'unanswered': 2,
      'score': 25.0,
      'duration': 300.0,
      'config': jsonEncode(config),
    },
    [
      {
        'pos': 0,
        'qnum': 2,
        'fp': bank.fp(2),
        'chosen': 1,
        'correct': 1,
        'flagged': 1,
        'opt_order': [3, 1, 0, 2],
      },
      {
        'pos': 1,
        'qnum': 3,
        'fp': bank.fp(3),
        'chosen': 0,
        'correct': 0,
        'flagged': 0,
        'opt_order': [0, 1, 2, 3],
      },
      {
        'pos': 2,
        'qnum': 99,
        'fp': 'gone-fingerprint',
        'chosen': 1,
        'correct': 1,
        'flagged': 0,
        'opt_order': [0, 1, 2, 3],
      },
      {
        'pos': 3,
        'qnum': 5,
        'fp': '',
        'chosen': null,
        'correct': 0,
        'flagged': 0,
        'opt_order': [0, 1, 2, 3],
      },
    ],
  );
}

Future<ResultsArgs> _reviewArgs(
  M5Env env,
  QuestionBank bank,
  int examId,
) async {
  final exam = (await env.db.examsDao.getExam(examId))!;
  final session = await env.state.sessions!.loadHistorySession(bank, examId);
  return ResultsArgs(
    session: session,
    examId: examId,
    summary: {
      'n': exam.nQuestions,
      'correct': exam.correct,
      'wrong': exam.wrong,
      'unanswered': exam.unanswered,
      'percent': exam.score,
      'duration': exam.duration,
    },
    review: true,
  );
}

Finder _card(int i) => find.byKey(ValueKey('results-card-$i'));
Finder _resultsScrollable() => find.descendant(
  of: find.byKey(const ValueKey('results-scroll')),
  matching: find.byType(Scrollable),
);
Finder _option(int i, int k) => find.byKey(ValueKey('results-option-$i-$k'));

String _pdfText(String path) {
  final extraction = PdfiumEngine.extractFile(path);
  return [
    for (final page in extraction.pages)
      for (final line in page.lines) line.text,
  ].join('\n');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Results display and handoff', () {
    late M5Env env;
    late FakeFileSavePicker picker;
    late int pdfId;
    late QuestionBank bank;

    setUp(() async {
      picker = FakeFileSavePicker();
      env = await M5Env.create(prefix: 'm7_ui_', fileSavePicker: picker);
      pdfId = await seedDummyPdf(env);
      bank = syntheticBank(pdfId: pdfId, count: 6, correctIndex: 1);
    });

    tearDown(() async {
      await env.dispose();
    });

    testWidgets('finishing an exam opens Results with persisted data', (
      tester,
    ) async {
      final clock = FakeClock();
      addTearDown(() => disposeExam(tester));
      final s = makeSession(
        bank,
        clock: clock,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'sequential',
          pool: const [1, 2, 3],
          count: 3,
        ),
      );
      await pumpExam(tester, env, session: s, monotonic: clock.call);
      // Q1 correct, Q2 wrong, Q3 unanswered.
      await tapExam(tester, find.byKey(const ValueKey('exam-option-1')));
      await tapExam(tester, find.byKey(const ValueKey('exam-next')));
      await tapExam(tester, find.byKey(const ValueKey('exam-option-0')));
      await tapExam(tester, find.byKey(const ValueKey('exam-next')));
      await sendExamKey(tester, LogicalKeyboardKey.enter, control: true);
      expect(find.text(AppStrings.finishUnansweredMessage(1)), findsOneWidget);
      await tapExam(
        tester,
        find.widgetWithText(FilledButton, AppStrings.finishExam),
      );
      await tester.pump();

      expect(find.byType(ResultsScreen), findsOneWidget);
      expect(find.text('1 / 3 correct'), findsOneWidget);
      expect(find.text('Sample  ·  Sequential mode'), findsOneWidget);
      expect(textOfKey(tester, 'results-ring-text'), '33%');
      expect(textOfKey(tester, 'results-tile-correct'), contains('1'));
      expect(textOfKey(tester, 'results-tile-wrong'), contains('1'));
      expect(textOfKey(tester, 'results-tile-unanswered'), contains('1'));
      expect(find.text('All (3)'), findsOneWidget);
      expect(find.text('Wrong (1)'), findsOneWidget);
      expect(find.text('Unanswered (1)'), findsOneWidget);
      expect(find.text('Marked ⚑ (0)'), findsOneWidget);

      // The displayed results match the stored exam row and answers.
      final row = (await env.db.examsDao.listExams()).single;
      expect(row.nQuestions, 3);
      expect(row.correct, 1);
      expect(row.wrong, 1);
      expect(row.unanswered, 1);
      final answers = await env.db.examsDao.examAnswers(row.id);
      expect(answers.map((a) => a.chosen), [1, 0, null]);
      expect(row.pdfName, 'Sample');
      expect(env.state.examFlow!.lastFinishedExamId, row.id);
      final session = env.state.examFlow!.lastFinishedSession!;
      expect(session.ids, [1, 2, 3]);

      expect(_card(0), findsOneWidget);
      expect(
        find.descendant(
          of: _card(0),
          matching: find.text('1.   (#1)   ✔ correct'),
        ),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        _card(2),
        200,
        scrollable: _resultsScrollable(),
      );
      expect(
        find.descendant(
          of: _card(2),
          matching: find.text('3.   (#3)   – unanswered'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Results consumes the lastFinished handoff without arguments', (
      tester,
    ) async {
      final s = referenceResultsSession(bank);
      final result = await env.state.sessions!.saveFinished(s, 'Sample');
      env.state.examFlow!.recordFinished(s, result);
      await pumpResults(tester, env, args: null);
      expect(find.byType(ResultsScreen), findsOneWidget);
      expect(find.text('3 / 6 correct'), findsOneWidget);
      expect(textOfKey(tester, 'results-ring-text'), '50%');
      expect(_card(0), findsOneWidget);
      expect(env.state.examFlow!.lastFinishedExamId, result);
      expect(env.state.examFlow!.lastFinishedSession, same(s));
    });

    testWidgets(
      'route without session or handoff shows the empty state and Home',
      (tester) async {
        await pumpResults(tester, env);
        expect(find.text(AppStrings.resultsNoResults), findsOneWidget);
        expect(find.byType(ResultsScreen), findsOneWidget);
        await tapResults(tester, find.byKey(const ValueKey('results-go-home')));
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byType(ResultsScreen), findsNothing);
      },
    );

    testWidgets(
      'history review shows stored summary, missing warning and History link',
      (tester) async {
        final examId = await _seedMissingExam(env, bank, pdfId);
        final args = await _reviewArgs(env, bank, examId);
        await pumpResults(tester, env, args: args);

        expect(find.text('1 / 4 correct'), findsOneWidget);
        expect(
          find.text('Sample  ·  Practice mode  ·  review'),
          findsOneWidget,
        );
        expect(textOfKey(tester, 'results-ring-text'), '25%');
        expect(
          find.byKey(const ValueKey('results-missing-warning')),
          findsOneWidget,
        );
        expect(
          find.text(
            '1 question(s) of this exam no longer exist in the PDF and are not shown.',
          ),
          findsOneWidget,
        );
        expect(find.text('All (3)'), findsOneWidget);
        expect(find.text('Wrong (1)'), findsOneWidget);
        expect(find.text('Unanswered (1)'), findsOneWidget);
        expect(find.text('Marked ⚑ (1)'), findsOneWidget);
        // Only the three found questions are shown; shuffled option order is kept.
        expect(_card(0), findsOneWidget);
        expect(_card(1), findsOneWidget);
        expect(
          find.descendant(
            of: _card(0),
            matching: find.text('1.   (#2)   ✔ correct   ⚑ marked'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _option(0, 0),
            matching: find.text('Q2 option 3'),
          ),
          findsOneWidget,
        );
        expect(
          tester.widget<OptionRow>(_option(0, 1)).state,
          OptionState.correct,
        );
        // The review header offers a way back to History.
        expect(find.byKey(const ValueKey('results-history')), findsOneWidget);
        await tester.scrollUntilVisible(
          _card(2),
          240,
          scrollable: _resultsScrollable(),
        );
        await tester.pumpAndSettle();
        expect(_card(2), findsOneWidget);
        expect(_card(3), findsNothing);
      },
    );

    testWidgets('history review back button opens History', (tester) async {
      final examId = await _seedMissingExam(env, bank, pdfId);
      final args = await _reviewArgs(env, bank, examId);
      await pumpResults(tester, env, args: args);
      await tapResults(tester, find.byKey(const ValueKey('results-history')));
      await tester.pumpAndSettle();
      expect(find.byType(HistoryScreen), findsOneWidget);
      expect(find.text('Exam history'), findsOneWidget);
      expect(find.byType(ResultsScreen), findsNothing);
    });

    testWidgets('empty record shows Nothing to show here and disables retry', (
      tester,
    ) async {
      final config = jsonEncode({'pdf_id': pdfId, 'mode': 'sequential'});
      final examId = await env.db.examsDao.saveExam({
        'pdf_id': pdfId,
        'pdf_name': 'Sample',
        'mode': 'sequential',
        'kind': 'exam',
        'source': 'pool',
        'started_at': '2026-12-20T09:00:00',
        'finished_at': '2026-12-20T09:05:00',
        'n_questions': 0,
        'correct': 0,
        'wrong': 0,
        'unanswered': 0,
        'score': 0.0,
        'duration': 0.0,
        'config': config,
      }, const []);
      final args = await _reviewArgs(env, bank, examId);
      await pumpResults(tester, env, args: args);
      expect(find.text('0 / 0 correct'), findsOneWidget);
      expect(textOfKey(tester, 'results-ring-text'), '0%');
      expect(find.text(AppStrings.resultsNothingToShow), findsOneWidget);
      expect(_card(0), findsNothing);
      expect(
        tester
            .widget<OutlinedButton>(find.byKey(const ValueKey('results-retry')))
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.byKey(const ValueKey('results-copy-numbers')),
            )
            .onPressed,
        isNull,
      );
      // Every filter also shows the empty text.
      for (final f in ['wrong', 'skipped', 'marked']) {
        await tapResults(tester, find.byKey(ValueKey('results-filter-$f')));
        expect(find.text(AppStrings.resultsNothingToShow), findsOneWidget);
      }
    });

    testWidgets('saved exam reopens from the database with the same results', (
      tester,
    ) async {
      final s = referenceResultsSession(bank);
      final examId = await env.state.sessions!.saveFinished(s, 'Sample');
      env.state.examFlow!.recordFinished(s, examId);
      await pumpResults(tester, env);
      expect(find.text('3 / 6 correct'), findsOneWidget);

      // Rebuild the review screen from the persisted record in a fresh app tree.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      final args = await _reviewArgs(env, bank, examId);
      await pumpResults(tester, env, args: args);
      expect(find.text('3 / 6 correct'), findsOneWidget);
      expect(textOfKey(tester, 'results-ring-text'), '50%');
      expect(
        find.text('Sample  ·  Sequential mode  ·  review'),
        findsOneWidget,
      );
      final row = (await env.db.examsDao.getExam(examId))!;
      expect(row.correct, 3);
      expect(row.wrong, 2);
      expect(row.unanswered, 1);
      expect(row.nQuestions, 6);
      expect(row.score, closeTo(50.0, 1e-9));
      final answers = await env.db.examsDao.examAnswers(examId);
      expect(answers.map((a) => a.chosen), [1, 0, null, 1, 2, 1]);
      expect(answers.map((a) => a.flagged), [0, 0, 1, 0, 1, 0]);
    });
  });

  group('Filters and review of questions', () {
    late M5Env env;
    late int pdfId;
    late QuestionBank bank;

    setUp(() async {
      env = await M5Env.create(prefix: 'm7_ui_filters_');
      pdfId = await seedDummyPdf(env);
      bank = syntheticBank(pdfId: pdfId, count: 6, correctIndex: 1);
    });

    tearDown(() async {
      await env.dispose();
    });

    testWidgets(
      'header, tiles, filter counts and verdict styling match Python',
      (tester) async {
        await pumpResults(
          tester,
          env,
          args: ResultsArgs(session: referenceResultsSession(bank)),
        );
        expect(find.text('3 / 6 correct'), findsOneWidget);
        expect(textOfKey(tester, 'results-ring-text'), '50%');
        expect(find.text('Sample  ·  Sequential mode'), findsOneWidget);
        expect(textOfKey(tester, 'results-tile-correct'), contains('Correct'));
        expect(textOfKey(tester, 'results-tile-wrong'), contains('Wrong'));
        expect(
          textOfKey(tester, 'results-tile-unanswered'),
          contains('Unanswered'),
        );
        expect(textOfKey(tester, 'results-tile-time'), contains('00:12'));
        expect(
          textOfKey(tester, 'results-tile-time'),
          isNot(contains('Unanswered')),
        );
        expect(find.text('Show:'), findsOneWidget);
        expect(find.text('All (6)'), findsOneWidget);
        expect(find.text('Wrong (2)'), findsOneWidget);
        expect(find.text('Unanswered (1)'), findsOneWidget);
        expect(find.text('Marked ⚑ (2)'), findsOneWidget);
        expect(
          tester
              .widget<ChoiceChip>(
                find.byKey(const ValueKey('results-filter-all')),
              )
              .selected,
          isTrue,
        );

        // Card 0: correct answer, chosen correct -> chosen option is green.
        expect(
          find.descendant(
            of: _card(0),
            matching: find.text('1.   (#1)   ✔ correct'),
          ),
          findsOneWidget,
        );
        expect(
          tester.widget<OptionRow>(_option(0, 1)).state,
          OptionState.correct,
        );
        expect(
          tester.widget<OptionRow>(_option(0, 0)).state,
          OptionState.normal,
        );
        expect(tester.widget<OptionRow>(_option(0, 1)).onTap, isNull);

        // Card 1: wrong answer -> chosen option red, correct option green.
        expect(
          tester.widget<OptionRow>(_option(1, 0)).state,
          OptionState.wrong,
        );
        expect(
          tester.widget<OptionRow>(_option(1, 1)).state,
          OptionState.correct,
        );
        expect(
          tester.widget<OptionRow>(_option(1, 2)).state,
          OptionState.normal,
        );
        expect(
          find.descendant(
            of: _card(1),
            matching: find.text('2.   (#2)   ✘ wrong'),
          ),
          findsOneWidget,
        );

        // Card 2: unanswered but marked -> only the correct option is highlighted.
        await tester.scrollUntilVisible(
          _card(2),
          200,
          scrollable: _resultsScrollable(),
        );
        expect(
          find.descendant(
            of: _card(2),
            matching: find.text('3.   (#3)   – unanswered   ⚑ marked'),
          ),
          findsOneWidget,
        );
        expect(
          tester.widget<OptionRow>(_option(2, 1)).state,
          OptionState.correct,
        );
        expect(
          tester.widget<OptionRow>(_option(2, 0)).state,
          OptionState.normal,
        );
      },
    );

    testWidgets('filters show only matching questions', (tester) async {
      await pumpResults(
        tester,
        env,
        args: ResultsArgs(session: referenceResultsSession(bank)),
      );

      await tapResults(
        tester,
        find.byKey(const ValueKey('results-filter-wrong')),
      );
      expect(find.text('2.   (#2)   ✘ wrong'), findsOneWidget);
      expect(find.text('5.   (#5)   ✘ wrong   ⚑ marked'), findsOneWidget);
      await tester.scrollUntilVisible(
        _card(4),
        200,
        scrollable: _resultsScrollable(),
      );
      expect(_card(4), findsOneWidget);
      expect(_card(0), findsNothing);
      expect(_card(2), findsNothing);

      await tester.drag(_resultsScrollable(), const Offset(0, 600));
      await tester.pumpAndSettle();
      await tapResults(
        tester,
        find.byKey(const ValueKey('results-filter-skipped')),
      );
      expect(find.text('3.   (#3)   – unanswered   ⚑ marked'), findsOneWidget);
      expect(_card(2), findsOneWidget);
      expect(_card(1), findsNothing);
      await tester.drag(_resultsScrollable(), const Offset(0, 600));
      await tester.pumpAndSettle();

      await tapResults(
        tester,
        find.byKey(const ValueKey('results-filter-marked')),
      );
      expect(find.text('3.   (#3)   – unanswered   ⚑ marked'), findsOneWidget);
      expect(find.text('5.   (#5)   ✘ wrong   ⚑ marked'), findsOneWidget);
      expect(_card(2), findsOneWidget);

      await tester.drag(_resultsScrollable(), const Offset(0, 600));
      await tester.pumpAndSettle();
      await tapResults(
        tester,
        find.byKey(const ValueKey('results-filter-all')),
      );
      expect(_card(0), findsOneWidget);
      expect(
        tester
            .widget<ChoiceChip>(
              find.byKey(const ValueKey('results-filter-all')),
            )
            .selected,
        isTrue,
      );
    });

    testWidgets('filter with no matches shows Nothing to show here', (
      tester,
    ) async {
      final s = Session(
        bank: bank,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'sequential',
          pool: const [1, 2, 3],
          count: 3,
        ),
        ids: const [1, 2, 3],
        order: const [
          [0, 1, 2, 3],
          [0, 1, 2, 3],
          [0, 1, 2, 3],
        ],
        ans: const [1, 1, 1],
        elapsed: 4.0,
        startedAt: '2026-12-24T12:00:00',
        monotonic: () => 0.0,
        clock: () => DateTime(2026, 12, 24, 12),
      );
      s.finalize();
      await pumpResults(tester, env, args: ResultsArgs(session: s));
      expect(find.text('3 / 3 correct'), findsOneWidget);
      expect(find.text('Wrong (0)'), findsOneWidget);
      await tapResults(
        tester,
        find.byKey(const ValueKey('results-filter-wrong')),
      );
      expect(find.text(AppStrings.resultsNothingToShow), findsOneWidget);
      expect(_card(0), findsNothing);
      await tapResults(
        tester,
        find.byKey(const ValueKey('results-filter-marked')),
      );
      expect(find.text(AppStrings.resultsNothingToShow), findsOneWidget);
      await tapResults(
        tester,
        find.byKey(const ValueKey('results-filter-all')),
      );
      expect(_card(0), findsOneWidget);
    });

    testWidgets(
      'shuffled options are shown in session order with correct states',
      (tester) async {
        final s = Session(
          bank: bank,
          config: ExamConfig(
            pdfId: pdfId,
            mode: 'sequential',
            pool: const [1, 2],
            count: 2,
            shuffleOptions: true,
          ),
          ids: const [1, 2],
          order: const [
            [3, 1, 0, 2],
            [2, 0, 3, 1],
          ],
          ans: const [1, 0],
          elapsed: 3.0,
          startedAt: '2026-12-24T12:00:00',
          monotonic: () => 0.0,
          clock: () => DateTime(2026, 12, 24, 12),
        );
        s.finalize();
        await pumpResults(tester, env, args: ResultsArgs(session: s));
        // Q1: display order 3,1,0,2. Chosen original option 1 (correct).
        expect(
          find.descendant(
            of: _option(0, 0),
            matching: find.text('Q1 option 3'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _option(0, 1),
            matching: find.text('Q1 option 1'),
          ),
          findsOneWidget,
        );
        expect(
          tester.widget<OptionRow>(_option(0, 0)).state,
          OptionState.normal,
        );
        expect(
          tester.widget<OptionRow>(_option(0, 1)).state,
          OptionState.correct,
        );
        expect(tester.widget<OptionRow>(_option(0, 1)).letter, 'B');
        // Q2: display order 2,0,3,1. Chosen original option 0 (wrong).
        expect(
          find.descendant(
            of: _option(1, 0),
            matching: find.text('Q2 option 2'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _option(1, 1),
            matching: find.text('Q2 option 0'),
          ),
          findsOneWidget,
        );
        expect(
          tester.widget<OptionRow>(_option(1, 1)).state,
          OptionState.wrong,
        );
        expect(
          find.descendant(
            of: _option(1, 3),
            matching: find.text('Q2 option 1'),
          ),
          findsOneWidget,
        );
        expect(
          tester.widget<OptionRow>(_option(1, 3)).state,
          OptionState.correct,
        );
      },
    );

    testWidgets('image question content is rendered in results and review', (
      tester,
    ) async {
      final imagePdf = await env.seedPdf(
        fixture: 'images_formulas.pdf',
        name: 'Images',
      );
      final opened = await env.state.examFlow!.openBank(imagePdf.id);
      final ibank = opened.bank;
      // Pick questions that carry picture blocks if any, else the first two.
      final withImages = ibank.numbers
          .where((n) => ibank.load(n).stem.any((b) => b is BankImageBlock))
          .take(2)
          .toList();
      final ids = withImages.isNotEmpty
          ? withImages
          : ibank.numbers.take(2).toList();
      final s = Session(
        bank: ibank,
        config: ExamConfig(
          pdfId: imagePdf.id,
          mode: 'sequential',
          pool: ids,
          count: ids.length,
        ),
        ids: ids,
        order: [
          for (final _ in ids) const [0, 1, 2, 3],
        ],
        ans: [for (final _ in ids) null],
        elapsed: 5.0,
        startedAt: '2026-12-24T12:00:00',
        monotonic: () => 0.0,
        clock: () => DateTime(2026, 12, 24, 12),
      );
      s.finalize();
      await pumpResults(tester, env, args: ResultsArgs(session: s));
      expect(_card(0), findsOneWidget);
      if (withImages.isNotEmpty) {
        // Image blocks decode asynchronously; let the picture load.
        await waitForResults(
          tester,
          () => find.byType(RawImage).evaluate().isNotEmpty,
          reason: 'image question render',
        );
        expect(find.byType(RawImage), findsWidgets);
      }
    });
  });

  group('Question tools and notes', () {
    late M5Env env;
    late int pdfId;
    late QuestionBank bank;

    setUp(() async {
      env = await M5Env.create(prefix: 'm7_ui_tools_');
      pdfId = await seedDummyPdf(env);
      bank = syntheticBank(pdfId: pdfId, count: 6, correctIndex: 1);
      await env.seedQstate(pdfId, bank.fp(1), 1, favorite: true, note: 'old');
      await env.seedQstate(pdfId, bank.fp(5), 5, difficult: true);
    });

    tearDown(() async {
      await env.dispose();
    });

    testWidgets(
      'favourite, difficult and note tools persist and update the card',
      (tester) async {
        await pumpResults(
          tester,
          env,
          args: ResultsArgs(session: referenceResultsSession(bank)),
        );
        // Stored note is shown on question 1.
        expect(find.byKey(const ValueKey('results-note-0')), findsOneWidget);
        expect(textOfKey(tester, 'results-note-0'), contains('old'));
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('results-fav-0')),
            matching: find.byIcon(Icons.star),
          ),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('results-note-1')), findsNothing);

        // Un-favourite then favourite again.
        await tapResults(tester, find.byKey(const ValueKey('results-fav-0')));
        expect((await env.db.qStateDao.getQ(pdfId, bank.fp(1)))!.favorite, 0);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('results-fav-0')),
            matching: find.byIcon(Icons.star_border),
          ),
          findsOneWidget,
        );
        await tapResults(tester, find.byKey(const ValueKey('results-fav-0')));
        expect((await env.db.qStateDao.getQ(pdfId, bank.fp(1)))!.favorite, 1);
        expect((await env.db.qStateDao.getQ(pdfId, bank.fp(1)))!.note, 'old');

        // Difficult toggle on question 5 (already difficult -> turns off, then on).
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('results-diff-4')),
          200,
          scrollable: _resultsScrollable(),
        );
        expect(textOfKey(tester, 'results-diff-4'), contains('Hard ✓'));
        await tapResults(tester, find.byKey(const ValueKey('results-diff-4')));
        expect((await env.db.qStateDao.getQ(pdfId, bank.fp(5)))!.difficult, 0);
        await tapResults(tester, find.byKey(const ValueKey('results-diff-4')));
        expect((await env.db.qStateDao.getQ(pdfId, bank.fp(5)))!.difficult, 1);
        expect(textOfKey(tester, 'results-diff-4'), contains('Hard ✓'));

        // Edit an existing note: trim, persist, keep favourite.
        await tester.scrollUntilVisible(
          _card(0),
          -200,
          scrollable: _resultsScrollable(),
        );
        await tapResults(
          tester,
          find.byKey(const ValueKey('results-tool-note-0')),
        );
        expect(find.text('Note for question #1'), findsOneWidget);
        final field = find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(TextField),
        );
        expect(tester.widget<TextField>(field).controller!.text, 'old');
        await tester.enterText(field, '  new note  ');
        await tapResults(
          tester,
          find.widgetWithText(FilledButton, AppStrings.save),
        );
        expect(find.text('Note for question #1'), findsNothing);
        expect(textOfKey(tester, 'results-note-0'), contains('new note'));
        expect(textOfKey(tester, 'results-note-0'), isNot(contains('old')));
        final row = (await env.db.qStateDao.getQ(pdfId, bank.fp(1)))!;
        expect(row.note, 'new note');
        expect(row.favorite, 1);

        // Cancel leaves the note unchanged.
        await tapResults(
          tester,
          find.byKey(const ValueKey('results-tool-note-0')),
        );
        await tester.enterText(field, 'cancelled text');
        await tapResults(
          tester,
          find.widgetWithText(OutlinedButton, AppStrings.cancel),
        );
        expect(textOfKey(tester, 'results-note-0'), contains('new note'));
        expect(
          (await env.db.qStateDao.getQ(pdfId, bank.fp(1)))!.note,
          'new note',
        );

        // Delete removes the note line and clears the DB value.
        await tapResults(
          tester,
          find.byKey(const ValueKey('results-tool-note-0')),
        );
        await tapResults(
          tester,
          find.widgetWithText(OutlinedButton, AppStrings.deleteNote),
        );
        expect(find.byKey(const ValueKey('results-note-0')), findsNothing);
        expect((await env.db.qStateDao.getQ(pdfId, bank.fp(1)))!.note, '');
        expect((await env.db.qStateDao.getQ(pdfId, bank.fp(1)))!.favorite, 1);

        // Add a note on another question and reload it from the database.
        await tapResults(
          tester,
          find.byKey(const ValueKey('results-tool-note-1')),
        );
        expect(find.text('Note for question #2'), findsOneWidget);
        await tester.enterText(field, 'second note');
        await tapResults(
          tester,
          find.widgetWithText(FilledButton, AppStrings.save),
        );
        expect(textOfKey(tester, 'results-note-1'), contains('second note'));
        expect((await env.db.qStateDao.getQ(pdfId, bank.fp(2)))!.qnum, 2);
        expect(
          (await env.db.qStateDao.getQ(pdfId, bank.fp(2)))!.note,
          'second note',
        );
      },
    );

    testWidgets('Escape closes the note dialog without saving', (tester) async {
      await pumpResults(
        tester,
        env,
        args: ResultsArgs(session: referenceResultsSession(bank)),
      );
      await tapResults(
        tester,
        find.byKey(const ValueKey('results-tool-note-1')),
      );
      expect(find.text('Note for question #2'), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(TextField),
        ),
        'not saved',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Note for question #2'), findsNothing);
      expect(await env.db.qStateDao.getQ(pdfId, bank.fp(2)), isNull);
      expect(find.byKey(const ValueKey('results-note-1')), findsNothing);
    });

    testWidgets('note line stays on the same question after saving mid-list', (
      tester,
    ) async {
      await pumpResults(
        tester,
        env,
        args: ResultsArgs(session: referenceResultsSession(bank)),
      );
      final scrollable = _resultsScrollable();
      await tester.scrollUntilVisible(_card(3), 200, scrollable: scrollable);
      await tester.pumpAndSettle();
      final before = tester.state<ScrollableState>(scrollable).position.pixels;
      await tapResults(
        tester,
        find.byKey(const ValueKey('results-tool-note-3')),
      );
      await tester.enterText(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(TextField),
        ),
        'mid note',
      );
      await tapResults(
        tester,
        find.widgetWithText(FilledButton, AppStrings.save),
      );
      await tester.pumpAndSettle();
      final after = tester.state<ScrollableState>(scrollable).position.pixels;
      expect((after - before).abs(), lessThan(60));
      expect(_card(3), findsOneWidget);
    });
  });

  group('Actions: clipboard, new exam, retry, navigation', () {
    late M5Env env;
    late int pdfId;
    late QuestionBank bank;

    setUp(() async {
      env = await M5Env.create(prefix: 'm7_ui_actions_');
      pdfId = await seedDummyPdf(env);
      bank = syntheticBank(pdfId: pdfId, count: 6, correctIndex: 1);
    });

    tearDown(() async {
      await env.dispose();
    });

    testWidgets(
      'copy numbers and copy summary write Python texts and show info',
      (tester) async {
        final writes = mockClipboard(tester);
        await pumpResults(
          tester,
          env,
          args: ResultsArgs(session: referenceResultsSession(bank)),
        );
        expect(find.byKey(const ValueKey('results-info')), findsNothing);
        await tapResults(
          tester,
          find.byKey(const ValueKey('results-copy-numbers')),
        );
        expect(writes, ['2,3,5']);
        expect(
          textOfKey(tester, 'results-info'),
          AppStrings.resultsCopiedNumbersInfo,
        );

        await tapResults(
          tester,
          find.byKey(const ValueKey('results-copy-summary')),
        );
        expect(writes, hasLength(2));
        expect(
          writes.last,
          'Exam Trainer - Sample\n'
          'Sequential mode   00:12\n'
          'Score: 3 / 6 (50.0%)\n'
          'Correct 3   Wrong 2   Unanswered 1\n'
          'Wrong / unanswered: 2,3,5',
        );
        expect(
          textOfKey(tester, 'results-info'),
          AppStrings.resultsCopiedSummaryInfo,
        );
      },
    );

    testWidgets('all-correct results disable Retry and Copy numbers', (
      tester,
    ) async {
      final s = Session(
        bank: bank,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'sequential',
          pool: const [1, 2],
          count: 2,
        ),
        ids: const [1, 2],
        order: const [
          [0, 1, 2, 3],
          [0, 1, 2, 3],
        ],
        ans: const [1, 1],
        elapsed: 2.0,
        startedAt: '2026-12-24T12:00:00',
        monotonic: () => 0.0,
        clock: () => DateTime(2026, 12, 24, 12),
      );
      s.finalize();
      await pumpResults(tester, env, args: ResultsArgs(session: s));
      expect(
        tester
            .widget<OutlinedButton>(find.byKey(const ValueKey('results-retry')))
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.byKey(const ValueKey('results-copy-numbers')),
            )
            .onPressed,
        isNull,
      );
      expect(find.text('2 / 2 correct'), findsOneWidget);
    });

    testWidgets('New exam opens Setup and Home navigation works from Results', (
      tester,
    ) async {
      await pumpResults(
        tester,
        env,
        args: ResultsArgs(session: referenceResultsSession(bank)),
      );
      await tapResults(tester, find.byKey(const ValueKey('results-new-exam')));
      expect(find.byType(SetupScreen), findsOneWidget);

      await pumpResults(
        tester,
        env,
        args: ResultsArgs(session: referenceResultsSession(bank)),
      );
      // The shell stays usable: Home in the sidebar navigates to the Home screen.
      await tapResults(tester, find.text(AppStrings.home));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(ResultsScreen), findsNothing);
    });

    testWidgets('system Back on Results goes to Home', (tester) async {
      await pumpResults(
        tester,
        env,
        args: ResultsArgs(session: referenceResultsSession(bank)),
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(ResultsScreen), findsNothing);
    });

    testWidgets(
      'Retry starts a revision exam directly when no snapshot exists',
      (tester) async {
        addTearDown(() => disposeExam(tester));
        await pumpResults(
          tester,
          env,
          args: ResultsArgs(session: referenceResultsSession(bank)),
        );
        await tapResults(tester, find.byKey(const ValueKey('results-retry')));
        expect(find.byType(ExamScreen), findsOneWidget);
        expect(find.text('Question 2 stem text'), findsWidgets);
        final retry = env.state.examFlow!.currentSession!;
        expect(retry.config.revision, isTrue);
        expect(retry.config.source, 'retry');
        expect(retry.config.pool, [2, 3, 5]);
        expect(retry.ids, [2, 3, 5]);
        final snap = await env.db.snapshotDao.loadState();
        expect(snap, isNotNull);
        expect(((snap as Map)['ids'] as List), [2, 3, 5]);
        // (The old route is removed after the transition completes.)
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        expect(find.byType(ResultsScreen), findsNothing);
      },
    );

    testWidgets(
      'Retry asks the unfinished-exam guard; Cancel stays, Discard starts',
      (tester) async {
        await pumpResults(
          tester,
          env,
          args: ResultsArgs(session: referenceResultsSession(bank)),
        );
        await env.db.snapshotDao.saveState({'existing': true});
        await tapResults(tester, find.byKey(const ValueKey('results-retry')));
        expect(find.text(AppStrings.unfinishedExamTitle), findsOneWidget);
        await tapResults(
          tester,
          find.widgetWithText(OutlinedButton, AppStrings.cancel),
        );
        expect(find.byType(ResultsScreen), findsOneWidget);
        expect(find.byType(ExamScreen), findsNothing);
        expect(await env.db.snapshotDao.loadState(), {'existing': true});

        await tapResults(tester, find.byKey(const ValueKey('results-retry')));
        expect(find.text(AppStrings.unfinishedExamTitle), findsOneWidget);
        await tapResults(
          tester,
          find.widgetWithText(OutlinedButton, AppStrings.discard),
        );
        // The Exam screen has a periodic timer: clear it before the test ends.
        expect(find.byType(ExamScreen), findsOneWidget);
        expect(find.text('Question 2 stem text'), findsWidgets);
        final snap = (await env.db.snapshotDao.loadState()) as Map;
        expect(snap['ids'], [2, 3, 5]);
        expect(env.state.examFlow!.currentSession!.config.revision, isTrue);
        await disposeExam(tester);
      },
    );

    testWidgets(
      'keyboard Tab reaches Results controls and Enter activates a filter',
      (tester) async {
        await pumpResults(
          tester,
          env,
          args: ResultsArgs(session: referenceResultsSession(bank)),
        );
        var focusedWrong = false;
        for (var i = 0; i < 40; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          final ctx = FocusManager.instance.primaryFocus?.context;
          if (ctx == null) continue;
          final chip = ctx.findAncestorWidgetOfExactType<ChoiceChip>();
          if (chip?.key == const ValueKey('results-filter-wrong')) {
            focusedWrong = true;
            break;
          }
        }
        expect(
          focusedWrong,
          isTrue,
          reason: 'Tab reaches the Wrong filter chip',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<ChoiceChip>(
                find.byKey(const ValueKey('results-filter-wrong')),
              )
              .selected,
          isTrue,
          reason: 'Enter activates the focused filter chip',
        );
        expect(_card(0), findsNothing);
        expect(find.text('2.   (#2)   ✘ wrong'), findsOneWidget);
      },
    );
  });

  group('PDF export from Results screen', () {
    late M5Env env;
    late FakeFileSavePicker picker;
    late int pdfId;
    late QuestionBank bank;

    setUp(() async {
      picker = FakeFileSavePicker();
      env = await M5Env.create(prefix: 'm7_ui_export_', fileSavePicker: picker);
      pdfId = await seedDummyPdf(env);
      bank = syntheticBank(pdfId: pdfId, count: 6, correctIndex: 1);
      await env.seedQstate(pdfId, bank.fp(2), 2, note: 'export note');
    });

    tearDown(() async {
      await env.dispose();
    });

    testWidgets('Export saves the current filter, shows info and toast', (
      tester,
    ) async {
      final out = p.join(env.dir.path, 'results.pdf');
      picker.enqueue(out);
      await pumpResults(
        tester,
        env,
        args: ResultsArgs(session: referenceResultsSession(bank)),
      );
      await tapResults(tester, find.byKey(const ValueKey('results-export')));
      await waitForResults(
        tester,
        () =>
            File(out).existsSync() &&
            find.text(AppStrings.resultsPdfSavedInfo).evaluate().isNotEmpty,
        reason: 'PDF export to finish',
      );
      final call = picker.calls.single;
      expect(call['title'], AppStrings.resultsExportTitle);
      expect(call['suggestedName'], startsWith('exam-results-'));
      expect(call['suggestedName'], endsWith('.pdf'));
      expect(call['typeLabel'], 'PDF');
      expect(call['extensions'], ['pdf']);
      expect(call['defaultExtension'], 'pdf');
      expect(textOfKey(tester, 'results-info'), AppStrings.resultsPdfSavedInfo);
      final pages = PdfiumEngine.pageCountFile(out);
      expect(
        find.text(AppStrings.resultsSavedToast('results.pdf', pages)),
        findsOneWidget,
      );
      expect(File(out).readAsBytesSync().sublist(0, 4), ascii.encode('%PDF'));
      final flat = _pdfText(out).replaceAll(RegExp(r'\s+'), '');
      expect(flat, contains('Examresults'));
      expect(flat, contains('3/6correct'));
      expect(flat, contains('Note:exportnote'));

      // Export again with the Unanswered filter -> report "wrong" selection.
      final out2 = p.join(env.dir.path, 'unanswered.pdf');
      picker.enqueue(out2);
      await tapResults(
        tester,
        find.byKey(const ValueKey('results-filter-skipped')),
      );
      await tapResults(tester, find.byKey(const ValueKey('results-export')));
      await waitForResults(
        tester,
        () =>
            File(out2).existsSync() &&
            picker.calls.length == 2 &&
            env.state.tasks.busy == false,
        reason: 'second PDF export',
      );
      final flat2 = _pdfText(out2).replaceAll(RegExp(r'\s+'), '');
      expect(flat2, contains('Showingonlywrongandunansweredquestions.'));
      expect(flat2, contains('Note:exportnote'));
    });

    testWidgets('cancelled save dialog writes nothing', (tester) async {
      picker.enqueue(null);
      await pumpResults(
        tester,
        env,
        args: ResultsArgs(session: referenceResultsSession(bank)),
      );
      await tapResults(tester, find.byKey(const ValueKey('results-export')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(picker.calls, hasLength(1));
      expect(find.byKey(const ValueKey('results-info')), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(
        Directory(env.dir.path)
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.pdf')),
        isEmpty,
      );
    });

    testWidgets('save dialog error shows the error dialog', (tester) async {
      picker.error = StateError('dialog failed');
      await pumpResults(
        tester,
        env,
        args: ResultsArgs(session: referenceResultsSession(bank)),
      );
      await tapResults(tester, find.byKey(const ValueKey('results-export')));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.somethingWentWrong), findsOneWidget);
      expect(find.textContaining('dialog failed'), findsOneWidget);
      await tester.tap(find.text(AppStrings.ok).last);
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.somethingWentWrong), findsNothing);
    });

    testWidgets('export write failure shows the error dialog', (tester) async {
      picker.enqueue(p.join(env.dir.path, 'missing-folder', 'out.pdf'));
      await pumpResults(
        tester,
        env,
        args: ResultsArgs(session: referenceResultsSession(bank)),
      );
      await tapResults(tester, find.byKey(const ValueKey('results-export')));
      await waitForResults(
        tester,
        () => find.text(AppStrings.somethingWentWrong).evaluate().isNotEmpty,
        reason: 'export failure dialog',
      );
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.somethingWentWrong), findsOneWidget);
      expect(find.byKey(const ValueKey('results-info')), findsNothing);
      await tester.tap(find.text(AppStrings.ok).last);
      await tester.pumpAndSettle();
    });

    testWidgets('busy task blocks a second export with the busy toast', (
      tester,
    ) async {
      final blocker = Completer<int>();
      final handle = env.state.tasks.start<int>(
        label: 'Other task',
        work: (progress) async => blocker.future,
      );
      addTearDown(() {
        if (!blocker.isCompleted) blocker.complete(0);
      });
      expect(handle, isNotNull);
      await pumpResults(
        tester,
        env,
        args: ResultsArgs(session: referenceResultsSession(bank)),
        settle: false,
      );
      picker.enqueue(p.join(env.dir.path, 'busy.pdf'));
      await tapResults(tester, find.byKey(const ValueKey('results-export')));
      expect(find.text(AppStrings.busyMessage), findsOneWidget);
      expect(File(p.join(env.dir.path, 'busy.pdf')).existsSync(), isFalse);
      blocker.complete(1);
      await waitForResults(
        tester,
        () => !env.state.tasks.busy,
        reason: 'blocking task to finish',
      );
    });
  });
}
