import 'dart:math';

import 'package:exam_trainer/app/app.dart';
import 'package:exam_trainer/app/routes.dart';
import 'package:exam_trainer/data/models/exam_models.dart';
import 'package:exam_trainer/pdf/question_bank.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:exam_trainer/ui/widgets/option_row.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../m5_test_utils.dart';
import '../m6_test_utils.dart';
import 'm4_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Exam screen display and answer interaction', () {
    late M5Env env;
    late FakeClock clock;
    late int pdfId;
    late QuestionBank bank;

    setUp(() async {
      env = await M5Env.create(prefix: 'm6_exam_');
      pdfId = await seedDummyPdf(env);
      clock = FakeClock(0);
      bank = syntheticBank(pdfId: pdfId, count: 6);
    });

    tearDown(() async {
      await env.dispose();
    });

    Session sequential({
      int count = 4,
      List<int>? pool,
      Iterable<int> marked = const [],
    }) => makeSession(
      bank,
      clock: clock,
      config: ExamConfig(
        pdfId: pdfId,
        mode: 'sequential',
        pool: pool ?? [1, 2, 3, 4, 5, 6],
        count: count,
      ),
      markedNumbers: marked,
    );

    testWidgets(
      'renders header, question, options and toolbar without the shell',
      (tester) async {
        final s = sequential(count: 4);
        await pumpExam(tester, env, session: s);

        expect(find.text('Question 1 / 4'), findsOneWidget);
        expect(find.byKey(const ValueKey('exam-mode-label')), findsOneWidget);
        expect(find.text('Sequential'), findsOneWidget);
        expect(find.byKey(const ValueKey('exam-marked-chip')), findsNothing);
        expect(find.byKey(const ValueKey('exam-hearts')), findsNothing);
        expect(find.text('0 / 4 answered'), findsOneWidget);
        expect(textOfKey(tester, 'exam-timer'), '00:00');
        final progress = tester.widget<LinearProgressIndicator>(
          find.byKey(const ValueKey('exam-progress')),
        );
        expect(progress.value, 0);

        // Full screen: no app shell navigation chrome.
        expect(find.byType(NavigationBar), findsNothing);
        expect(find.byType(NavigationRail), findsNothing);
        expect(find.byKey(const ValueKey('app-rail')), findsNothing);

        expect(find.text('Question 1 stem text'), findsOneWidget);
        for (final letter in ['A', 'B', 'C', 'D']) {
          expect(find.text(letter), findsOneWidget);
        }
        for (var k = 0; k < 4; k++) {
          expect(find.byKey(ValueKey('exam-option-$k')), findsOneWidget);
          expect(find.text('Q1 option $k'), findsOneWidget);
          expect(
            tester
                .widget<OptionRow>(find.byKey(ValueKey('exam-option-$k')))
                .state,
            OptionState.normal,
          );
        }
        final prev = tester.widget<OutlinedButton>(
          find.byKey(const ValueKey('exam-prev')),
        );
        expect(prev.onPressed, isNull);
        expect(find.text('Next'), findsOneWidget);
        for (final key in [
          'exam-mark',
          'exam-fav',
          'exam-diff',
          'exam-note',
          'exam-overview',
          'exam-exit',
          'exam-finish',
        ]) {
          expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
        }
      },
    );

    testWidgets(
      'tap selects, changes and deselects; progress and snapshot update',
      (tester) async {
        final s = sequential(count: 4);
        await pumpExam(tester, env, session: s);

        await tapExam(tester, find.byKey(const ValueKey('exam-option-1')));
        expect(s.ans[0], 1);
        expect(
          tester
              .widget<OptionRow>(find.byKey(const ValueKey('exam-option-1')))
              .state,
          OptionState.selected,
        );
        expect(find.text('1 / 4 answered'), findsOneWidget);
        expect(
          tester
              .widget<LinearProgressIndicator>(
                find.byKey(const ValueKey('exam-progress')),
              )
              .value,
          0.25,
        );
        var snap = (await env.db.snapshotDao.loadState()) as Map;
        expect(snap['ans'], [1, null, null, null]);

        // Standard mode allows changing the answer.
        await tapExam(tester, find.byKey(const ValueKey('exam-option-0')));
        expect(s.ans[0], 0);
        expect(
          tester
              .widget<OptionRow>(find.byKey(const ValueKey('exam-option-1')))
              .state,
          OptionState.normal,
        );
        expect(
          tester
              .widget<OptionRow>(find.byKey(const ValueKey('exam-option-0')))
              .state,
          OptionState.selected,
        );
        expect(find.text('1 / 4 answered'), findsOneWidget);

        // Tapping the chosen option again clears it.
        await tapExam(tester, find.byKey(const ValueKey('exam-option-0')));
        expect(s.ans[0], isNull);
        expect(find.text('0 / 4 answered'), findsOneWidget);
        expect(
          tester
              .widget<LinearProgressIndicator>(
                find.byKey(const ValueKey('exam-progress')),
              )
              .value,
          0,
        );
        snap = (await env.db.snapshotDao.loadState()) as Map;
        expect(snap['ans'], [null, null, null, null]);
      },
    );

    testWidgets(
      'Previous/Next, numbering and visited position; snapshot tracks position',
      (tester) async {
        final s = sequential(count: 4);
        await pumpExam(tester, env, session: s);

        await tapExam(tester, find.byKey(const ValueKey('exam-next')));
        expect(find.text('Question 2 / 4'), findsOneWidget);
        expect(find.text('Question 2 stem text'), findsOneWidget);
        expect(
          tester
              .widget<OutlinedButton>(find.byKey(const ValueKey('exam-prev')))
              .onPressed,
          isNotNull,
        );
        expect(((await env.db.snapshotDao.loadState()) as Map)['cur'], 1);

        await tapExam(tester, find.byKey(const ValueKey('exam-prev')));
        expect(find.text('Question 1 / 4'), findsOneWidget);
        expect(find.text('Question 1 stem text'), findsOneWidget);

        for (var i = 0; i < 3; i++) {
          await tapExam(tester, find.byKey(const ValueKey('exam-next')));
        }
        expect(find.text('Question 4 / 4'), findsOneWidget);
        expect(find.text('Difficulty'), findsNothing);
        expect(find.text(AppStrings.examFinish), findsOneWidget);
        expect(find.text(AppStrings.examNext), findsNothing);
        expect(((await env.db.snapshotDao.loadState()) as Map)['cur'], 3);
      },
    );

    testWidgets('mark toggles the chip and saves flags in the snapshot', (
      tester,
    ) async {
      final s = sequential(count: 4);
      await pumpExam(tester, env, session: s);
      expect(find.byKey(const ValueKey('exam-marked-chip')), findsNothing);
      await tapExam(tester, find.byKey(const ValueKey('exam-mark')));
      expect(s.flags, {0});
      expect(find.byKey(const ValueKey('exam-marked-chip')), findsOneWidget);
      expect(find.text(AppStrings.examMarked), findsOneWidget);
      expect(find.text(AppStrings.examMarkAction(true)), findsOneWidget);
      expect(((await env.db.snapshotDao.loadState()) as Map)['flags'], [0]);
      await tapExam(tester, find.byKey(const ValueKey('exam-mark')));
      expect(s.flags, isEmpty);
      expect(find.byKey(const ValueKey('exam-marked-chip')), findsNothing);
      expect(((await env.db.snapshotDao.loadState()) as Map)['flags'], isEmpty);
    });

    testWidgets('pre-marked questions show the marked chip from the start', (
      tester,
    ) async {
      final s = sequential(count: 4, marked: [1, 3]);
      await pumpExam(tester, env, session: s);
      expect(s.flags, {0, 2});
      expect(find.byKey(const ValueKey('exam-marked-chip')), findsOneWidget);
    });

    testWidgets(
      'favourite, difficult and note buttons persist qstate and labels',
      (tester) async {
        final s = sequential(count: 4);
        await pumpExam(tester, env, session: s);

        await tapExam(tester, find.byKey(const ValueKey('exam-fav')));
        expect(find.text(AppStrings.examFavouriteAction(true)), findsOneWidget);
        expect((await env.db.qStateDao.getQ(pdfId, bank.fp(1)))!.favorite, 1);
        await tapExam(tester, find.byKey(const ValueKey('exam-fav')));
        expect(
          find.text(AppStrings.examFavouriteAction(false)),
          findsOneWidget,
        );
        expect((await env.db.qStateDao.getQ(pdfId, bank.fp(1)))!.favorite, 0);

        await tapExam(tester, find.byKey(const ValueKey('exam-diff')));
        expect(find.text(AppStrings.examDifficultAction(true)), findsOneWidget);
        expect((await env.db.qStateDao.getQ(pdfId, bank.fp(1)))!.difficult, 1);
        expect(find.text(AppStrings.examDifficultAction(true)), findsOneWidget);

        // Add a note through the dialog.
        await tapExam(tester, find.byKey(const ValueKey('exam-note')));
        expect(find.text(AppStrings.noteTitle(1)), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'remember this');
        await tester.pump();
        await tapExam(tester, find.text(AppStrings.save));
        expect(find.byKey(const ValueKey('exam-note-line')), findsOneWidget);
        expect(find.text('remember this'), findsOneWidget);
        expect(find.text(AppStrings.examNoteAction(true)), findsOneWidget);
        expect(
          (await env.db.qStateDao.getQ(pdfId, bank.fp(1)))!.note,
          'remember this',
        );

        // Cancel keeps the note unchanged.
        await tapExam(tester, find.byKey(const ValueKey('exam-note')));
        await tester.enterText(find.byType(TextField), 'changed');
        await tester.pump();
        await tapExam(tester, find.text(AppStrings.cancel));
        expect(
          (await env.db.qStateDao.getQ(pdfId, bank.fp(1)))!.note,
          'remember this',
        );
        expect(find.text('remember this'), findsOneWidget);

        // Delete removes the note line.
        await tapExam(tester, find.byKey(const ValueKey('exam-note')));
        await tapExam(tester, find.text(AppStrings.deleteNote));
        expect(find.byKey(const ValueKey('exam-note-line')), findsNothing);
        expect(find.text(AppStrings.examNoteAction(false)), findsOneWidget);
        expect((await env.db.qStateDao.getQ(pdfId, bank.fp(1)))!.note, '');

        // Qstate already saved for another question is loaded when navigating there.
        await env.seedQstate(
          pdfId,
          bank.fp(2),
          2,
          favorite: true,
          difficult: true,
          note: 'q2 note',
        );
        await tapExam(tester, find.byKey(const ValueKey('exam-next')));
        expect(find.text('q2 note'), findsOneWidget);
        expect(find.text(AppStrings.examFavouriteAction(true)), findsOneWidget);
        expect(find.text(AppStrings.examDifficultAction(true)), findsOneWidget);
      },
    );

    testWidgets(
      'keyboard A-H/1-8, arrows, Home/End and M/S/X/N shortcuts work',
      (tester) async {
        final s = sequential(count: 4);
        await pumpExam(tester, env, session: s);

        await sendExamKey(tester, LogicalKeyboardKey.keyA);
        expect(s.ans[0], 0);
        await sendExamKey(tester, LogicalKeyboardKey.digit2);
        expect(s.ans[0], 1);
        await sendExamKey(tester, LogicalKeyboardKey.keyM);
        expect(s.flags, {0});
        expect(find.byKey(const ValueKey('exam-marked-chip')), findsOneWidget);

        await sendExamKey(tester, LogicalKeyboardKey.keyS);
        expect((await env.db.qStateDao.getQ(pdfId, bank.fp(1)))!.favorite, 1);
        await sendExamKey(tester, LogicalKeyboardKey.keyX);
        expect((await env.db.qStateDao.getQ(pdfId, bank.fp(1)))!.difficult, 1);

        await sendExamKey(tester, LogicalKeyboardKey.keyN);
        expect(find.text(AppStrings.noteTitle(1)), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'a note');
        await tester.pump();
        await tapExam(tester, find.text(AppStrings.save));
        expect(
          (await env.db.qStateDao.getQ(pdfId, bank.fp(1)))!.note,
          'a note',
        );
        expect(find.text('a note'), findsOneWidget);

        await sendExamKey(tester, LogicalKeyboardKey.arrowRight);
        expect(find.text('Question 2 / 4'), findsOneWidget);
        await sendExamKey(tester, LogicalKeyboardKey.enter);
        expect(find.text('Question 3 / 4'), findsOneWidget);
        await sendExamKey(tester, LogicalKeyboardKey.arrowLeft);
        expect(find.text('Question 2 / 4'), findsOneWidget);
        await sendExamKey(tester, LogicalKeyboardKey.end);
        expect(find.text('Question 4 / 4'), findsOneWidget);
        await sendExamKey(tester, LogicalKeyboardKey.home);
        expect(find.text('Question 1 / 4'), findsOneWidget);

        await sendExamKey(tester, LogicalKeyboardKey.keyO);
        expect(find.text(AppStrings.overviewTitle), findsOneWidget);
        expect(find.text(AppStrings.legendAnswered), findsOneWidget);
        await sendExamKey(tester, LogicalKeyboardKey.escape);
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump();
        expect(find.text(AppStrings.overviewTitle), findsNothing);

        await sendExamKey(tester, LogicalKeyboardKey.enter, control: true);
        expect(
          find.text(AppStrings.finishUnansweredMessage(3)),
          findsOneWidget,
        );
        await tapExam(
          tester,
          find.widgetWithText(FilledButton, AppStrings.finishExam),
        );
        await tester.pump();
        expect(find.byKey(const ValueKey('results-title')), findsOneWidget);
        expect(await env.db.snapshotDao.loadState(), isNull);
        final exams = await env.db.examsDao.listExams();
        expect(exams, hasLength(1));
        expect(exams.single.correct, 1);
        expect(exams.single.unanswered, 3);
        expect(s.finalized, isTrue);
        expect(env.state.examFlow!.lastFinishedExamId, exams.single.id);
      },
    );

    testWidgets('keyboard option keys follow the shuffled display order', (
      tester,
    ) async {
      final s = makeSession(
        bank,
        clock: clock,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'sequential',
          pool: [1, 2, 3],
          count: 3,
          shuffleOptions: true,
        ),
        rng: Random(7),
      );
      expect(s.order.first, isNot([0, 1, 2, 3]));
      await pumpExam(tester, env, session: s);
      final shownCorrect = s.order.first.indexOf(1);
      expect(shownCorrect, isNot(1));
      final letter = String.fromCharCode(65 + shownCorrect);
      final key = switch (letter) {
        'A' => LogicalKeyboardKey.keyA,
        'B' => LogicalKeyboardKey.keyB,
        'C' => LogicalKeyboardKey.keyC,
        _ => LogicalKeyboardKey.keyD,
      };
      await sendExamKey(tester, key);
      expect(s.ans[0], 1);
      expect(s.isCorrect(0), isTrue);
    });

    testWidgets('overview grid shows state, marks current and jumps on tap', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final s = sequential(count: 5);
      await pumpExam(tester, env, session: s);
      await tapExam(tester, find.byKey(const ValueKey('exam-option-1')));
      await tapExam(tester, find.byKey(const ValueKey('exam-next')));
      await tapExam(tester, find.byKey(const ValueKey('exam-mark')));

      await tapExam(tester, find.byKey(const ValueKey('exam-overview')));
      expect(find.text(AppStrings.overviewTitle), findsOneWidget);
      expect(find.text(AppStrings.legendAnswered), findsOneWidget);
      expect(find.text(AppStrings.legendMarked), findsWidgets);
      expect(find.text(AppStrings.legendOpen), findsOneWidget);
      expect(
        find.bySemanticsLabel('Question 2, marked, current'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Question 1, answered'), findsOneWidget);
      expect(find.bySemanticsLabel('Question 3'), findsOneWidget);

      await tester.tap(find.text('5'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text(AppStrings.overviewTitle), findsNothing);
      expect(find.text('Question 5 / 5'), findsOneWidget);
      expect(find.text('Question 5 stem text'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('overview reaches a large bank by scrolling on a small phone', (
      tester,
    ) async {
      final big = syntheticBank(pdfId: pdfId, count: 60);
      final s = makeSession(
        big,
        clock: clock,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'sequential',
          pool: big.numbers,
          count: 60,
        ),
      );
      await pumpExam(
        tester,
        env,
        session: s,
        size: const Size(320, 568),
        textScale: 1.5,
      );
      await tapExam(tester, find.byKey(const ValueKey('exam-overview')));
      expect(find.text(AppStrings.overviewTitle), findsOneWidget);
      expect(tester.takeException(), isNull);
      final tile = find.text('60');
      await tester.scrollUntilVisible(
        tile,
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pump();
      await tester.tap(tile);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Question 60 / 60'), findsOneWidget);
    });
  });

  group('Exam completion flow', () {
    late M5Env env;
    late FakeClock clock;
    late int pdfId;
    late QuestionBank bank;

    setUp(() async {
      env = await M5Env.create(prefix: 'm6_finish_');
      pdfId = await seedDummyPdf(env);
      clock = FakeClock(0);
      bank = syntheticBank(pdfId: pdfId, count: 6);
    });

    tearDown(() async {
      await env.dispose();
    });

    Session sequential({int count = 4}) => makeSession(
      bank,
      clock: clock,
      config: ExamConfig(
        pdfId: pdfId,
        mode: 'sequential',
        pool: [1, 2, 3, 4, 5, 6],
        count: count,
      ),
    );

    testWidgets(
      'Finish asks about unanswered questions; Cancel stays; confirm saves and opens Results',
      (tester) async {
        final s = sequential(count: 4);
        await pumpExam(tester, env, session: s);
        await sendExamKey(tester, LogicalKeyboardKey.end);
        expect(find.text('Question 4 / 4'), findsOneWidget);

        await tapExam(tester, find.byKey(const ValueKey('exam-next')));
        expect(
          find.text(AppStrings.finishUnansweredMessage(4)),
          findsOneWidget,
        );
        await tapExam(
          tester,
          find.widgetWithText(OutlinedButton, AppStrings.cancel),
        );
        expect(find.text(AppStrings.finishUnansweredMessage(4)), findsNothing);
        expect(find.text('Question 4 / 4'), findsOneWidget);
        expect(await env.db.examsDao.listExams(), isEmpty);
        expect(s.finalized, isFalse);

        // The toolbar Finish exam button opens the same prompt.
        await tapExam(tester, find.byKey(const ValueKey('exam-finish')));
        expect(
          find.text(AppStrings.finishUnansweredMessage(4)),
          findsOneWidget,
        );
        await tapExam(
          tester,
          find.widgetWithText(FilledButton, AppStrings.finishExam),
        );
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump();
        expect(find.byKey(const ValueKey('results-title')), findsOneWidget);
        expect(await env.db.snapshotDao.loadState(), isNull);
        final exams = await env.db.examsDao.listExams();
        expect(exams, hasLength(1));
        final row = exams.single;
        expect(row.nQuestions, 4);
        expect(row.correct, 0);
        expect(row.wrong, 0);
        expect(row.unanswered, 4);
        expect(row.score, 0);
        expect(row.pdfName, 'Sample');
        expect(row.mode, 'sequential');
        final answers = await env.db.examsDao.examAnswers(row.id);
        expect(answers.map((a) => a.chosen), [null, null, null, null]);
        expect(s.finalized, isTrue);
        expect(env.state.examFlow!.lastFinishedExamId, row.id);
        expect(env.state.examFlow!.lastFinishedSession, same(s));
        // The Results screen shows the finished exam with the handoff data.
        expect(find.text('0 / 4 correct'), findsOneWidget);
        expect(find.byKey(const ValueKey('results-card-0')), findsOneWidget);
      },
    );

    testWidgets('all answered finishes without the confirm prompt', (
      tester,
    ) async {
      final s = sequential(count: 2);
      await pumpExam(tester, env, session: s);
      await tapExam(tester, find.byKey(const ValueKey('exam-option-1')));
      await tapExam(tester, find.byKey(const ValueKey('exam-next')));
      await tapExam(tester, find.byKey(const ValueKey('exam-option-1')));
      await tapExam(tester, find.byKey(const ValueKey('exam-next')));
      expect(find.textContaining('Finish anyway?'), findsNothing);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(find.byKey(const ValueKey('results-title')), findsOneWidget);
      final row = (await env.db.examsDao.listExams()).single;
      expect(row.correct, 2);
      expect(row.wrong, 0);
      expect(row.unanswered, 0);
      expect(row.score, 100);
      expect(await env.db.snapshotDao.loadState(), isNull);
    });

    testWidgets('confirm_finish=false finishes immediately with unanswered', (
      tester,
    ) async {
      await env.settings.set('confirm_finish', false);
      final s = sequential(count: 3);
      await pumpExam(tester, env, session: s);
      await sendExamKey(tester, LogicalKeyboardKey.end);
      await tapExam(tester, find.byKey(const ValueKey('exam-next')));
      expect(find.textContaining('Finish anyway?'), findsNothing);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(find.byKey(const ValueKey('results-title')), findsOneWidget);
      final row = (await env.db.examsDao.listExams()).single;
      expect(row.unanswered, 3);
    });

    testWidgets(
      'starting from Setup opens the Exam screen with the chosen mode',
      (tester) async {
        final realEnv = await M5Env.create(prefix: 'm6_setup_flow_');
        addTearDown(realEnv.dispose);
        await realEnv.seedPdf(name: 'Algebra');
        await pumpM5App(
          tester,
          realEnv,
          size: const Size(390, 844),
          route: AppRoutes.setup,
        );
        await tester.tap(find.byKey(const ValueKey('mode-timed')));
        await tester.pump();
        final start = find.byKey(const ValueKey('setup-start'));
        await tester.ensureVisible(start);
        await tester.pump();
        await tester.tap(start);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();
        expect(
          find.byKey(const ValueKey('exam-question-counter')),
          findsOneWidget,
        );
        expect(find.text('Timed'), findsOneWidget);
        expect(textOfKey(tester, 'exam-timer'), anyOf('30:00', '29:59'));
        expect(find.byKey(const ValueKey('exam-overflow')), findsOneWidget);
        expect(realEnv.state.currentSession, isNotNull);
        await disposeExam(tester);
      },
    );
  });

  group('All exam modes', () {
    late M5Env env;
    late FakeClock clock;
    late int pdfId;
    late QuestionBank bank;

    setUp(() async {
      env = await M5Env.create(prefix: 'm6_modes_');
      pdfId = await seedDummyPdf(env);
      clock = FakeClock(0);
      bank = syntheticBank(pdfId: pdfId, count: 6);
    });

    tearDown(() async {
      await env.dispose();
    });

    testWidgets(
      'timed mode shows a countdown, turns red under 60 s and auto-finishes',
      (tester) async {
        clock.now = 100;
        final s = makeSession(
          bank,
          clock: clock,
          config: ExamConfig(
            pdfId: pdfId,
            mode: 'timed',
            pool: [1, 2, 3],
            count: 3,
            timeLimitMin: 2,
          ),
        );
        await pumpExam(tester, env, session: s, monotonic: clock.call);
        expect(find.text('Timed'), findsOneWidget);
        expect(textOfKey(tester, 'exam-timer'), '02:00');
        Text timerText() => tester.widget<Text>(
          find.descendant(
            of: find.byKey(const ValueKey('exam-timer')),
            matching: find.byType(Text),
          ),
        );
        Color? timerColor() => tester
            .widget<Icon>(
              find.descendant(
                of: find.byKey(const ValueKey('exam-timer')),
                matching: find.byType(Icon),
              ),
            )
            .color;
        final normalColor = timerColor();
        expect(normalColor, isNotNull);

        clock.now = 105; // 115 s left, still above 60
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        expect(textOfKey(tester, 'exam-timer'), '01:55');
        expect(timerColor(), normalColor);

        // Jump under 60 seconds remaining and check the warning colour changed.
        clock.now = 162; // 62 s elapsed, 58 s left
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        expect(textOfKey(tester, 'exam-timer'), '00:58');
        expect(timerText().data, '00:58');
        final lowColor = timerColor();
        expect(lowColor, isNotNull);
        expect(lowColor, isNot(normalColor));

        // Advance past the limit: info dialog then automatic finish.
        clock.now = 221;
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text(AppStrings.timeUpTitle), findsOneWidget);
        expect(find.text(AppStrings.timeUpMessage), findsOneWidget);
        expect(await env.db.examsDao.listExams(), isEmpty);
        await tapExam(tester, find.text(AppStrings.ok));
        await tester.pump(const Duration(milliseconds: 250));
        expect(await env.db.snapshotDao.loadState(), isNull);
        final row = (await env.db.examsDao.listExams()).single;
        expect(row.mode, 'timed');
        expect(row.nQuestions, 3);
        expect(row.unanswered, 3);
        expect(row.duration, closeTo(121, 0.1));
        await tester.pump();
        expect(find.byKey(const ValueKey('results-title')), findsOneWidget);
      },
    );

    testWidgets('non-timed mode shows elapsed time', (tester) async {
      clock.now = 50;
      final s = makeSession(
        bank,
        clock: clock,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'standard',
          pool: [1, 2],
          count: 2,
        ),
      );
      await pumpExam(tester, env, session: s, monotonic: clock.call);
      expect(textOfKey(tester, 'exam-timer'), '00:00');
      clock.now = 115;
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(textOfKey(tester, 'exam-timer'), '01:05');
    });

    testWidgets('practice mode locks the answer and shows right/wrong states', (
      tester,
    ) async {
      final s = makeSession(
        bank,
        clock: clock,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'practice',
          pool: [1, 2, 3],
          count: 3,
        ),
      );
      await pumpExam(tester, env, session: s);
      expect(find.text('Practice'), findsOneWidget);
      await tapExam(
        tester,
        find.byKey(const ValueKey('exam-option-0')),
      ); // wrong
      expect(s.ans[0], 0);
      expect(
        tester
            .widget<OptionRow>(find.byKey(const ValueKey('exam-option-0')))
            .state,
        OptionState.wrong,
      );
      expect(
        tester
            .widget<OptionRow>(find.byKey(const ValueKey('exam-option-1')))
            .state,
        OptionState.correct,
      );
      expect(
        tester
            .widget<OptionRow>(find.byKey(const ValueKey('exam-option-2')))
            .state,
        OptionState.normal,
      );
      expect(find.byIcon(Icons.cancel), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(find.text('1 / 3 answered'), findsOneWidget);

      // Locked: tapping another option does nothing.
      await tapExam(tester, find.byKey(const ValueKey('exam-option-1')));
      expect(s.ans[0], 0);
      expect(
        tester
            .widget<OptionRow>(find.byKey(const ValueKey('exam-option-0')))
            .state,
        OptionState.wrong,
      );

      await tapExam(tester, find.byKey(const ValueKey('exam-next')));
      await tapExam(
        tester,
        find.byKey(const ValueKey('exam-option-1')),
      ); // correct
      expect(s.ans[1], 1);
      expect(s.score(), 1);
      await sendExamKey(tester, LogicalKeyboardKey.enter, control: true);
      expect(find.text(AppStrings.finishUnansweredMessage(1)), findsOneWidget);
      await tapExam(
        tester,
        find.widgetWithText(FilledButton, AppStrings.finishExam),
      );
      await tester.pump(const Duration(milliseconds: 200));
      final row = (await env.db.examsDao.listExams()).single;
      expect(row.mode, 'practice');
      expect(row.nQuestions, 3);
      expect(row.correct, 1);
      expect(row.wrong, 1);
      expect(row.unanswered, 1);
    });

    testWidgets('survival mode shows hearts, ends at game over and truncates', (
      tester,
    ) async {
      final s = makeSession(
        bank,
        clock: clock,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'survival',
          pool: [1, 2, 3, 4],
          count: 4,
          lives: 2,
        ),
      );
      await pumpExam(tester, env, session: s);
      expect(find.text('Survival'), findsOneWidget);
      expect(find.byKey(const ValueKey('exam-hearts')), findsOneWidget);
      List<IconData?> heartIcons() => tester
          .widgetList<Icon>(
            find.descendant(
              of: find.byKey(const ValueKey('exam-hearts')),
              matching: find.byType(Icon),
            ),
          )
          .map((i) => i.icon)
          .toList();
      expect(heartIcons(), [Icons.favorite, Icons.favorite]);
      expect(find.byKey(const ValueKey('exam-game-over')), findsNothing);

      // First wrong answer: one life left, not over.
      await tapExam(tester, find.byKey(const ValueKey('exam-option-0')));
      expect(heartIcons(), [Icons.favorite, Icons.favorite_border]);
      expect(find.byKey(const ValueKey('exam-game-over')), findsNothing);
      await tapExam(tester, find.byKey(const ValueKey('exam-next')));
      // Correct answer keeps the remaining life.
      await tapExam(tester, find.byKey(const ValueKey('exam-option-1')));
      expect(heartIcons(), [Icons.favorite, Icons.favorite_border]);
      expect(find.text('2 / 4 answered'), findsOneWidget);
      await tapExam(tester, find.byKey(const ValueKey('exam-next')));
      // Second wrong answer: game over.
      await tapExam(tester, find.byKey(const ValueKey('exam-option-0')));
      expect(heartIcons(), [Icons.favorite_border, Icons.favorite_border]);
      expect(find.byKey(const ValueKey('exam-game-over')), findsOneWidget);
      expect(find.text(AppStrings.gameOverMessage), findsOneWidget);
      expect(find.text(AppStrings.examFinish), findsOneWidget);

      // Survival never asks about unanswered questions.
      await tapExam(tester, find.byKey(const ValueKey('exam-next')));
      expect(find.textContaining('Finish anyway?'), findsNothing);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(find.byKey(const ValueKey('results-title')), findsOneWidget);
      final row = (await env.db.examsDao.listExams()).single;
      expect(row.mode, 'survival');
      expect(row.nQuestions, 3);
      expect(row.correct, 1);
      expect(row.wrong, 2);
      expect(row.unanswered, 0);
    });

    testWidgets('survival with one life ends on the first wrong answer', (
      tester,
    ) async {
      final s = makeSession(
        bank,
        clock: clock,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'survival',
          pool: [1, 2, 3],
          count: 3,
          lives: 1,
        ),
      );
      await pumpExam(tester, env, session: s);
      await tapExam(tester, find.byKey(const ValueKey('exam-option-0')));
      expect(find.byKey(const ValueKey('exam-game-over')), findsOneWidget);
      expect(find.text(AppStrings.examFinish), findsOneWidget);
      await tapExam(tester, find.byKey(const ValueKey('exam-next')));
      await tester.pump(const Duration(milliseconds: 200));
      final row = (await env.db.examsDao.listExams()).single;
      expect(row.nQuestions, 1);
      expect(row.wrong, 1);
    });

    testWidgets('endless mode extends on Next and finishes without confirm', (
      tester,
    ) async {
      final s = makeSession(
        bank,
        clock: clock,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'endless',
          pool: [1, 2, 3],
          count: 0,
        ),
      );
      await pumpExam(tester, env, session: s);
      expect(find.text('Endless'), findsOneWidget);
      expect(find.text('Question 1'), findsOneWidget);
      expect(find.text('0 answered'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);

      await tapExam(tester, find.byKey(const ValueKey('exam-next')));
      expect(find.text('Question 2'), findsOneWidget);
      expect(find.text('Question 2 stem text'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
      final snap = (await env.db.snapshotDao.loadState()) as Map;
      expect((snap['ids'] as List).length, 2);
      expect((snap['remaining'] as List).length, 1);

      await tapExam(tester, find.byKey(const ValueKey('exam-next')));
      expect(find.text('Question 3'), findsOneWidget);
      expect(find.text(AppStrings.examFinish), findsOneWidget);
      final progress = tester.widget<LinearProgressIndicator>(
        find.byKey(const ValueKey('exam-progress')),
      );
      expect(progress.value, 0);

      await tapExam(tester, find.byKey(const ValueKey('exam-next')));
      expect(find.text(AppStrings.finishUnansweredMessage(3)), findsNothing);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(find.byKey(const ValueKey('results-title')), findsOneWidget);
      final row = (await env.db.examsDao.listExams()).single;
      expect(row.mode, 'endless');
      expect(row.nQuestions, 3);
      expect(row.unanswered, 3);
    });

    testWidgets(
      'endless keeps Next while questions remain and totals the pool',
      (tester) async {
        final s = makeSession(
          bank,
          clock: clock,
          config: ExamConfig(
            pdfId: pdfId,
            mode: 'endless',
            pool: [1, 2, 3, 4],
            count: 0,
          ),
        );
        await pumpExam(tester, env, session: s);
        expect(find.text('Question 1'), findsOneWidget);
        expect(find.text(AppStrings.examNext), findsOneWidget);
        expect(
          ((await env.db.snapshotDao.loadState()) as Map)['remaining'],
          isNotNull,
        );
        await tapExam(tester, find.byKey(const ValueKey('exam-option-1')));
        expect(find.text('1 answered'), findsOneWidget);
        final progress = tester.widget<LinearProgressIndicator>(
          find.byKey(const ValueKey('exam-progress')),
        );
        expect(progress.value, closeTo(0.25, 0.001));
      },
    );

    testWidgets('sequential order and standard feedback rules match', (
      tester,
    ) async {
      // Standard mode: answers are not checked until finish (only selection state).
      final std = makeSession(
        bank,
        clock: clock,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'standard',
          pool: [1, 2, 3],
          count: 3,
        ),
      );
      await pumpExam(tester, env, session: std);
      expect(find.text('Standard'), findsOneWidget);
      await tapExam(tester, find.byKey(const ValueKey('exam-option-0')));
      expect(
        tester
            .widget<OptionRow>(find.byKey(const ValueKey('exam-option-0')))
            .state,
        OptionState.selected,
      );
      expect(find.byIcon(Icons.cancel), findsNothing);
      expect(find.byIcon(Icons.check_circle), findsNothing);
      await disposeExam(tester);

      // Sequential: the question stems follow the original order.
      final seq = makeSession(
        bank,
        clock: clock,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'sequential',
          pool: [2, 4, 6],
          count: 3,
        ),
      );
      expect(seq.ids, [2, 4, 6]);
      await pumpExam(tester, env, session: seq);
      expect(find.text('Question 1 / 3'), findsOneWidget);
      expect(find.text('Question 2 stem text'), findsOneWidget);
      await tapExam(tester, find.byKey(const ValueKey('exam-next')));
      expect(find.text('Question 4 stem text'), findsOneWidget);
      await tapExam(tester, find.byKey(const ValueKey('exam-next')));
      expect(find.text('Question 6 stem text'), findsOneWidget);
    });

    testWidgets('shuffle options reorder the shown variants', (tester) async {
      final s = makeSession(
        bank,
        clock: clock,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'sequential',
          pool: [1, 2],
          count: 2,
          shuffleOptions: true,
        ),
        rng: Random(7),
      );
      expect(s.order[0], isNot([0, 1, 2, 3]));
      await pumpExam(tester, env, session: s);
      final order = s.order[0];
      for (var k = 0; k < 4; k++) {
        expect(find.text('Q1 option ${order[k]}'), findsOneWidget);
      }
      final shownCorrect = order.indexOf(1);
      await tapExam(tester, find.byKey(ValueKey('exam-option-$shownCorrect')));
      expect(s.ans[0], 1);
      expect(s.isCorrect(0), isTrue);
    });
  });

  group('Leave, pause, discard and lifecycle', () {
    late M5Env env;
    late FakeClock clock;
    late int pdfId;
    late QuestionBank bank;

    setUp(() async {
      env = await M5Env.create(prefix: 'm6_leave_');
      pdfId = await seedDummyPdf(env);
      clock = FakeClock(0);
      bank = syntheticBank(pdfId: pdfId, count: 6);
    });

    tearDown(() async {
      await env.dispose();
    });

    Session sequential({int count = 4}) => makeSession(
      bank,
      clock: clock,
      config: ExamConfig(
        pdfId: pdfId,
        mode: 'sequential',
        pool: [1, 2, 3, 4, 5, 6],
        count: count,
      ),
    );

    testWidgets('Exit offers Stay/Pause/Discard; Stay keeps the exam', (
      tester,
    ) async {
      final s = sequential();
      await pumpExam(tester, env, session: s);
      await tapExam(tester, find.byKey(const ValueKey('exam-option-1')));
      await tapExam(tester, find.byKey(const ValueKey('exam-exit')));
      expect(find.text(AppStrings.leaveExamTitle), findsOneWidget);
      expect(find.text(AppStrings.leaveExamMessage), findsOneWidget);
      expect(find.text(AppStrings.pauseExam), findsOneWidget);
      expect(find.text(AppStrings.discardExam), findsOneWidget);
      expect(find.text(AppStrings.stay), findsOneWidget);
      await tapExam(tester, find.text(AppStrings.stay));
      expect(find.text(AppStrings.leaveExamTitle), findsNothing);
      expect(find.text('Question 1 / 4'), findsOneWidget);
      expect(s.ans[0], 1);
      expect(s.finalized, isFalse);

      // Escape closes the dialog as Stay.
      await tapExam(tester, find.byKey(const ValueKey('exam-exit')));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();
      expect(find.text(AppStrings.leaveExamTitle), findsNothing);
      expect(find.text('Question 1 / 4'), findsOneWidget);
      expect(await env.db.examsDao.listExams(), isEmpty);
    });

    testWidgets('Pause saves the snapshot, Home Resume restores the exam', (
      tester,
    ) async {
      // Resume goes through ExamFlowController, which re-opens the PDF from
      // the library, so this test uses a real fixture PDF end to end.
      final pdf = await env.seedPdf(name: 'Algebra');
      final opened = await env.state.examFlow!.openBank(pdf.id);
      final s = makeSession(
        opened.bank,
        clock: clock,
        config: ExamConfig(
          pdfId: pdf.id,
          mode: 'sequential',
          pool: [1, 2, 3, 4],
          count: 4,
        ),
      );
      await pumpExam(tester, env, session: s);
      await tapExam(tester, find.byKey(const ValueKey('exam-option-1')));
      clock.now = 20;
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      await tapExam(tester, find.byKey(const ValueKey('exam-exit')));
      await tapExam(tester, find.text(AppStrings.pauseExam));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(AppStrings.unfinishedBannerTitle), findsOneWidget);
      final saved = (await env.db.snapshotDao.loadState()) as Map;
      expect(saved['ans'], [1, null, null, null]);
      expect(saved['ids'], [1, 2, 3, 4]);
      final elapsed = (saved['elapsed'] as num).toDouble();
      expect(elapsed, closeTo(20, 0.001));
      expect(s.finalized, isFalse);
      expect(s.elapsed(), closeTo(20, 0.001)); // paused clock

      // Resume from Home opens the Exam screen with the saved answer.
      final resume = find.byKey(const ValueKey('home-resume'));
      await tester.ensureVisible(resume);
      await tester.pump();
      await tester.tap(resume);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Question 1 / 4'), findsOneWidget);
      expect(
        tester
            .widget<OptionRow>(find.byKey(const ValueKey('exam-option-1')))
            .state,
        OptionState.selected,
      );
      expect(textOfKey(tester, 'exam-timer'), startsWith('00:2'));
      expect(env.state.currentSession, isNotNull);
      expect(env.state.currentSession!.ans[0], 1);
      expect(env.state.currentSession!.elapsed(), greaterThanOrEqualTo(20));
      // The resumed session continues saving as the user works.
      final id2 = env.state.currentSession!.ids;
      expect(id2, [1, 2, 3, 4]);
    });

    testWidgets(
      'Discard clears the snapshot and session; Home shows no banner',
      (tester) async {
        final s = sequential();
        await pumpExam(tester, env, session: s);
        await tapExam(tester, find.byKey(const ValueKey('exam-option-1')));
        await tapExam(tester, find.byKey(const ValueKey('exam-exit')));
        await tapExam(tester, find.text(AppStrings.discardExam));
        await tester.pump(const Duration(milliseconds: 250));
        expect(await env.db.snapshotDao.loadState(), isNull);
        expect(env.state.currentSession, isNull);
        expect(find.text(AppStrings.unfinishedBannerTitle), findsNothing);
        expect(find.text(AppStrings.welcomeFirstTime), findsOneWidget);
        expect(await env.db.examsDao.listExams(), isEmpty);
      },
    );

    testWidgets('Pause always saves even with autosave off', (tester) async {
      await env.settings.set('autosave_sessions', false);
      final s = sequential();
      await pumpExam(tester, env, session: s);
      await tapExam(tester, find.byKey(const ValueKey('exam-option-1')));
      expect(await env.db.snapshotDao.loadState(), isNull);
      await tapExam(tester, find.byKey(const ValueKey('exam-exit')));
      await tapExam(tester, find.text(AppStrings.pauseExam));
      await tester.pump(const Duration(milliseconds: 250));
      final saved = (await env.db.snapshotDao.loadState()) as Map;
      expect(saved['ans'], [1, null, null, null]);
    });

    testWidgets('system Back opens the leave dialog instead of exiting', (
      tester,
    ) async {
      final s = sequential();
      await pumpExam(tester, env, session: s);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text(AppStrings.leaveExamTitle), findsOneWidget);
      expect(find.text('Question 1 / 4'), findsOneWidget);
      await tapExam(tester, find.text(AppStrings.stay));
      expect(find.text(AppStrings.leaveExamTitle), findsNothing);
      expect(find.text('Question 1 / 4'), findsOneWidget);
    });

    testWidgets('finishing leaves automatically entered fullscreen', (
      tester,
    ) async {
      await env.settings.set('fullscreen_exams', true);
      final s = sequential(count: 2);
      await pumpExam(tester, env, session: s);
      // Simulate the automatic fullscreen entered when the exam started.
      await env.state.toggleFullscreen(auto: true);
      expect(env.state.fullscreen, isTrue);
      expect(env.state.autoFullscreen, isTrue);
      await sendExamKey(tester, LogicalKeyboardKey.enter, control: true);
      await tapExam(
        tester,
        find.widgetWithText(FilledButton, AppStrings.finishExam),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(env.state.fullscreen, isFalse);
    });

    testWidgets(
      'manual fullscreen is not left automatically when the exam ends',
      (tester) async {
        final s = sequential(count: 2);
        await pumpExam(tester, env, session: s);
        await env.state.toggleFullscreen();
        expect(env.state.autoFullscreen, isFalse);
        await sendExamKey(tester, LogicalKeyboardKey.enter, control: true);
        await tapExam(
          tester,
          find.widgetWithText(FilledButton, AppStrings.finishExam),
        );
        await tester.pump(const Duration(milliseconds: 200));
        expect(env.state.fullscreen, isTrue);
      },
    );

    testWidgets('lifecycle pause saves the snapshot immediately', (
      tester,
    ) async {
      clock.now = 0;
      final s = sequential();
      await pumpExam(tester, env, session: s);
      await tapExam(tester, find.byKey(const ValueKey('exam-option-1')));
      // Clear any existing snapshot to prove lifecycle triggers a new save.
      await env.db.snapshotDao.clearState();
      clock.now = 4;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      final saved = (await env.db.snapshotDao.loadState()) as Map;
      expect(saved['ans'], [1, null, null, null]);
      expect((saved['elapsed'] as num).toDouble(), closeTo(4, 0.001));

      // Returning to the foreground catches up the timer and time-up.
      clock.now = 6;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      expect(textOfKey(tester, 'exam-timer'), '00:06');
    });

    testWidgets('lifecycle time-up in the background finishes on resume', (
      tester,
    ) async {
      clock.now = 100;
      final s = makeSession(
        bank,
        clock: clock,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'timed',
          pool: [1, 2],
          count: 2,
          timeLimitMin: 1,
        ),
      );
      await pumpExam(tester, env, session: s, monotonic: clock.call);
      expect(textOfKey(tester, 'exam-timer'), '01:00');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      clock.now = 165; // time limit passed while in the background
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text(AppStrings.timeUpTitle), findsOneWidget);
      await tapExam(tester, find.text(AppStrings.ok));
      await tester.pump(const Duration(milliseconds: 250));
      final row = (await env.db.examsDao.listExams()).single;
      expect(row.mode, 'timed');
      expect(row.unanswered, 2);
      expect(await env.db.snapshotDao.loadState(), isNull);
    });

    testWidgets('autosave off skips lifecycle writes (Python behavior)', (
      tester,
    ) async {
      await env.settings.set('autosave_sessions', false);
      final s = sequential();
      await pumpExam(tester, env, session: s);
      await tapExam(tester, find.byKey(const ValueKey('exam-option-1')));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(await env.db.snapshotDao.loadState(), isNull);
    });

    testWidgets(
      'a long saved note is shown on the note line without overflow',
      (tester) async {
        // Sanity check on the default desktop layout with a long note.
        final s = sequential();
        await env.seedQstate(
          pdfId,
          bank.fp(1),
          1,
          note: 'A long personal note ' * 20,
        );
        await pumpExam(tester, env, session: s);
        expect(find.byKey(const ValueKey('exam-note-line')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Unavailable exam route', () {
    testWidgets('shows a clear message and returns Home without a session', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm6_noexam_');
      addTearDown(env.dispose);
      setTestWindow(tester, size: const Size(390, 844));
      await tester.pumpWidget(ExamTrainerApp(state: env.state));
      await tester.pump();
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .pushReplacementNamed(AppRoutes.exam);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(AppStrings.noRunningExam), findsOneWidget);
      await tester.tap(find.text(AppStrings.backToHome));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(AppStrings.welcomeFirstTime), findsOneWidget);
    });
  });
}
