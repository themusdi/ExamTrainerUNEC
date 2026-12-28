import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:exam_trainer/controllers/exam_controller.dart';
import 'package:exam_trainer/controllers/exam_flow_controller.dart';
import 'package:exam_trainer/data/models/exam_models.dart';
import 'package:exam_trainer/pdf/question_bank.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../m5_test_utils.dart';
import '../m6_test_utils.dart';

Map<String, Object?> _reference() => jsonDecode(
  File(
    p.normalize(p.join('test', 'fixtures', 'exam', 'm6_engine_reference.json')),
  ).readAsStringSync(),
) as Map<String, Object?>;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Python reference parity (exam_engine.py fixture)', () {
    late Map<String, Object?> ref;
    late QuestionBank bank;
    late FakeClock clock;

    setUp(() {
      ref = _reference();
      bank = syntheticBank(count: 6, optionCount: 4, correctIndex: 1);
      clock = FakeClock(0);
    });

    test(
      'modes metadata and sequential scoring/record match the reference',
      () {
        final refModes = ref['modes']! as Map;
        for (final entry in refModes.entries) {
          final mode = entry.key as String;
          final expected = entry.value as Map;
          expect(modes[mode]!['label'], expected['label'], reason: mode);
          expect(modes[mode]!['desc'], expected['desc'], reason: mode);
          expect(modes[mode]!['icon'], expected['icon'], reason: mode);
        }
        expect(modeOrder, ref['mode_order']);
        expect(feedbackModes, ref['feedback_modes']);
        expect(dynamicModes, ref['dynamic_modes']);

        final sequential = ref['sequential']! as Map;
        final s = Session.create(
          bank,
          ExamConfig(
            pdfId: 1,
            mode: 'sequential',
            pool: [1, 2, 3, 4, 5, 6],
            count: 4,
          ),
          monotonic: clock.call,
          clock: () => DateTime(2026, 12, 24, 12, 0, 0),
        );
        s.answer(0, 1);
        s.answer(1, 0);
        s.flags.add(2);
        s.answer(3, 1);
        s.answer(3, 1); // toggles back to unanswered in standard mode
        s.finalize();

        expect(s.ids, sequential['ids']);
        expect(s.order, sequential['order']);
        expect(s.ans, sequential['ans']);
        expect(s.flags.toList()..sort(), sequential['flags']);
        expect(s.score(), sequential['score']);
        expect(s.answered(), sequential['answered']);
        expect(s.unanswered(), sequential['unanswered']);
        expect(s.wrong(), sequential['wrong']);
        expect(s.percent(), sequential['percent']);
        expect(s.wrongIds(), sequential['wrong_ids']);
        final summary = s.summary().toMap();
        final refSummary = sequential['summary']! as Map;
        for (final key in refSummary.keys) {
          expect(summary[key], refSummary[key], reason: 'summary.$key');
        }

        final state = s.toState();
        final refState = sequential['state']! as Map;
        for (final key in refState.keys) {
          expect(state[key], refState[key], reason: 'state.$key');
        }

        final results = s.results();
        final refResults = sequential['results']! as List;
        for (var i = 0; i < refResults.length; i++) {
          final expected = refResults[i] as Map;
          expect(results[i]['num'], expected['num']);
          expect(results[i]['fp'], bank.fp(expected['num']! as int));
          expect(results[i]['status'], expected['status']);
          expect(results[i]['flagged'], expected['flagged']);
        }

        final records = s.answerRecords();
        final refRecords = sequential['answer_records']! as List;
        for (var i = 0; i < refRecords.length; i++) {
          final expected = refRecords[i] as Map;
          expect(records[i]['pos'], expected['pos']);
          expect(records[i]['qnum'], expected['qnum']);
          expect(records[i]['fp'], bank.fp(expected['qnum']! as int));
          expect(records[i]['chosen'], expected['chosen']);
          expect(records[i]['correct'], expected['correct']);
          expect(records[i]['flagged'], expected['flagged']);
          expect(records[i]['opt_order'], expected['opt_order']);
        }

        final record = s.examRecord('Sample');
        final refRecord = sequential['record']! as Map;
        for (final key in refRecord.keys) {
          expect(record[key], refRecord[key], reason: 'record.$key');
        }
      },
    );

    test('practice mode locks after the first answer', () {
      final practice = ref['practice']! as Map;
      final p = Session.create(
        bank,
        ExamConfig(pdfId: 1, mode: 'practice', pool: [1, 2, 3], count: 3),
        monotonic: clock.call,
      );
      final changes = [p.answer(0, 1), p.answer(0, 0), p.answer(1, 0)];
      expect(changes, practice['changes']);
      expect(p.locked(0), practice['locked0']);
      expect(p.ans, practice['ans']);
      p.finalize();
      final summary = p.summary().toMap();
      final refSummary = practice['summary']! as Map;
      for (final key in refSummary.keys) {
        expect(summary[key], refSummary[key], reason: '$key');
      }
    });

    test('survival game over and truncation match the reference', () {
      final survival = ref['survival']! as Map;
      final v = Session.create(
        bank,
        ExamConfig(
          pdfId: 1,
          mode: 'survival',
          pool: [1, 2, 3, 4, 5],
          count: 5,
          lives: 1,
        ),
        monotonic: clock.call,
      );
      final changes = [v.answer(0, 1)];
      v.visit(0);
      changes.add(v.answer(1, 0));
      v.visit(1);
      expect(changes, survival['changes']);
      expect(v.gameOver, survival['game_over']);
      v.finalize();
      expect(v.ids.length, 2);
      final summary = v.summary().toMap();
      final refSummary = survival['summary']! as Map;
      for (final key in refSummary.keys) {
        expect(summary[key], refSummary[key], reason: '$key');
      }
      expect((v.toState())['ids'], v.ids);

      final two = ref['survival_two_lives']! as Map;
      final v2 = Session.create(
        bank,
        ExamConfig(
          pdfId: 1,
          mode: 'survival',
          pool: [1, 2, 3, 4],
          count: 4,
          lives: 2,
        ),
        monotonic: clock.call,
      );
      v2.answer(0, 0);
      v2.visit(0);
      v2.answer(1, 1);
      v2.visit(1);
      expect(v2.gameOver, two['game_over_after_one_wrong']);
      v2.answer(2, 0);
      v2.visit(2);
      expect(v2.gameOver, two['game_over']);
      v2.finalize();
      expect(v2.ids.length, 3);
      final summary2 = v2.summary().toMap();
      final refSummary2 = two['summary']! as Map;
      for (final key in refSummary2.keys) {
        expect(summary2[key], refSummary2[key], reason: '$key');
      }
    });

    test('endless extension and finalization match the reference', () {
      final endless = ref['endless']! as Map;
      final e = Session.create(
        bank,
        ExamConfig(pdfId: 1, mode: 'endless', pool: [1, 2, 3, 4], count: 0),
        monotonic: clock.call,
      );
      expect(e.ids.length, endless['start_ids_len']);
      final lengths = <int>[];
      while (e.extend()) {
        lengths.add(e.ids.length);
      }
      expect(lengths, endless['extended_lengths']);
      expect(e.poolExhausted, endless['exhausted_before_finalize']);
      expect(e.ids.toSet(), {1, 2, 3, 4});
      e.visit(2);
      e.finalize();
      expect(e.ids.length, (endless['ids_after_finalize']! as List).length);
      final summary = e.summary().toMap();
      final refSummary = endless['summary']! as Map;
      for (final key in refSummary.keys) {
        expect(summary[key], refSummary[key], reason: '$key');
      }
    });

    test('timed countdown and time-up match the reference', () {
      final timed = ref['timed']! as Map;
      clock.now = 100;
      final t = Session.create(
        bank,
        ExamConfig(
          pdfId: 1,
          mode: 'timed',
          pool: [1, 2, 3],
          count: 3,
          timeLimitMin: 1,
        ),
        monotonic: clock.call,
      );
      expect(t.timeLimit(), timed['time_limit']);
      expect(t.timeLeft(), timed['left0']);
      clock.now = 130;
      expect(t.timeLeft(), timed['left30']);
      clock.now = 160;
      expect(t.timeLeft(), timed['left60']);
      expect(t.timeUp(), timed['time_up']);
      t.finalize();
      final summary = t.summary().toMap();
      final refSummary = timed['summary']! as Map;
      for (final key in refSummary.keys) {
        expect(summary[key], refSummary[key], reason: '$key');
      }
    });
  });

  group('ExamController', () {
    late M5Env env;
    late FakeClock clock;
    late int pdfId;
    late QuestionBank bank;
    late ExamController controller;

    setUp(() async {
      env = await M5Env.create(prefix: 'm6_ctrl_');
      pdfId = await seedDummyPdf(env);
      clock = FakeClock(0);
      bank = syntheticBank(pdfId: pdfId, count: 6);
    });

    tearDown(() async {
      controller.dispose();
      await env.dispose();
    });

    ExamController open(Session session, {double Function()? monotonic}) {
      controller = ExamController(
        session: session,
        db: env.db,
        sessions: env.state.sessions!,
        settings: env.settings,
        monotonic: monotonic ?? clock.call,
      );
      return controller;
    }

    test('initial state uses the saved position and exposes mode facts', () {
      final s = makeSession(
        bank,
        clock: clock,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'standard',
          pool: [1, 2, 3, 4],
          count: 4,
        ),
      );
      s.visit(2);
      final c = open(s);
      expect(c.cur, 2);
      expect(c.currentNum, s.ids[2]);
      expect(c.questionCount, 4);
      expect(c.total, 4);
      expect(c.modeLabelIs('Standard'), isTrue);
      expect(c.isEndless, isFalse);
      expect(c.isSurvival, isFalse);
      expect(c.isTimed, isFalse);
      expect(c.isFeedback, isFalse);
      expect(c.finishing, isFalse);
      expect(c.needsFinishConfirm, isTrue);
      expect(c.unanswered, 4);
      expect(c.livesLeft, 1);
      final view = c.currentQuestionView;
      expect(view.num, s.ids[2]);
      expect(
        (view.stem.single as ExamTextBlock).text,
        'Question ${s.ids[2]} stem text',
      );
      expect(view.options.length, 4);
      expect(view.options[1].correct, isTrue);
      for (var i = 0; i < 4; i++) {
        expect(c.optionStateFor(i), ExamOptionState.normal);
      }
    });

    test(
      'standard pick selects, changes and deselects; snapshot saves each time',
      () async {
        final s = makeSession(
          bank,
          clock: clock,
          config: ExamConfig(
            pdfId: pdfId,
            mode: 'standard',
            pool: [1, 2, 3, 4],
            count: 4,
          ),
        );
        final c = open(s);
        expect(await c.pick(1), isTrue);
        expect(s.ans[0], 1);
        expect(c.optionStateFor(1), ExamOptionState.selected);
        expect(c.optionStateFor(0), ExamOptionState.normal);
        expect(c.answered, 1);
        var snap = (await env.db.snapshotDao.loadState()) as Map;
        expect(snap['ans'], [1, null, null, null]);

        expect(await c.pick(2), isTrue);
        expect(s.ans[0], 2);
        expect(c.optionStateFor(1), ExamOptionState.normal);
        expect(c.optionStateFor(2), ExamOptionState.selected);

        expect(await c.pick(2), isTrue); // deselect
        expect(s.ans[0], isNull);
        expect(c.answered, 0);
        snap = (await env.db.snapshotDao.loadState()) as Map;
        expect(snap['ans'], [null, null, null, null]);
      },
    );

    test('navigation, jump and flag toggle persist the snapshot with visited position', () async {
      final s = makeSession(bank, clock: clock);
      final c = open(s);
      expect(await c.go(-1), isTrue);
      expect(c.cur, 0);
      expect(await c.go(1), isTrue);
      expect(c.cur, 1);
      expect(await c.go(1), isTrue);
      expect(c.cur, 2);
      expect(c.finishing, isFalse);
      final snap1 = (await env.db.snapshotDao.loadState()) as Map;
      expect(snap1['cur'], 2);

      await c.toggleFlag();
      expect(s.flags, {2});
      final snap2 = (await env.db.snapshotDao.loadState()) as Map;
      expect(snap2['flags'], [2]);
      await c.toggleFlag();
      expect(s.flags, isEmpty);

      await c.jump(3);
      expect(c.cur, 3);
      expect(c.finishing, isTrue);
      expect(await c.go(1), isFalse); // caller must run the finish flow
      expect(c.cur, 3);
      await c.jump(99);
      expect(c.cur, 3);
      await c.jump(-5);
      expect(c.cur, 0);
    });

    test('autosave off writes nothing until an explicit pause save', () async {
      await env.settings.set('autosave_sessions', false);
      final s = makeSession(bank, clock: clock);
      final c = open(s);
      await c.pick(1);
      await c.go(1);
      await c.toggleFlag();
      await c.save(force: true);
      expect(await env.db.snapshotDao.loadState(), isNull);

      clock.now = 100;
      c.session.visit(1);
      await c.pauseAndSave();
      final snap = (await env.db.snapshotDao.loadState()) as Map;
      expect(snap['ans'], [1, null, null, null]);
      expect(snap['flags'], [1]);
      expect(snap['cur'], 1);
      final elapsed = (snap['elapsed'] as num).toDouble();
      expect(elapsed, closeTo(100, 0.001));
      clock.now = 500;
      expect(s.elapsed(), closeTo(100, 0.001));
    });

    test('tick autosaves every >15 s and reports time-up only once', () async {
      clock.now = 0;
      final s = makeSession(
        bank,
        clock: clock,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'timed',
          pool: [1, 2, 3, 4],
          count: 4,
          timeLimitMin: 1,
        ),
      );
      final c = open(s);
      for (var t = 1; t <= 15; t++) {
        clock.now = t.toDouble();
        expect(await c.tick(), ExamTickResult.none);
      }
      expect(await env.db.snapshotDao.loadState(), isNull);
      clock.now = 16;
      expect(await c.tick(), ExamTickResult.none);
      var snap = (await env.db.snapshotDao.loadState()) as Map;
      expect((snap['elapsed'] as num).toDouble(), closeTo(16, 0.001));

      clock.now = 31;
      await c.tick();
      snap = (await env.db.snapshotDao.loadState()) as Map;
      expect((snap['elapsed'] as num).toDouble(), closeTo(16, 0.001));

      clock.now = 32;
      await c.tick();
      snap = (await env.db.snapshotDao.loadState()) as Map;
      expect((snap['elapsed'] as num).toDouble(), closeTo(32, 0.001));

      clock.now = 60;
      expect(await c.tick(), ExamTickResult.timeUp);
      expect(c.timeOver, isTrue);
      expect(await c.tick(), ExamTickResult.none);
    });

    test('favourite, difficult and note persist in qstate; null note keeps old text', () async {
      final s = makeSession(bank, clock: clock);
      final c = open(s);
      await c.refreshQState();
      expect(c.favorite, isFalse);
      expect(c.difficult, isFalse);
      expect(c.note, '');
      expect(c.optionStateFor(1), ExamOptionState.normal);

      await c.toggleField('favorite');
      expect(c.favorite, isTrue);
      await c.toggleField('difficult');
      expect(c.difficult, isTrue);
      await c.toggleField('favorite');
      expect(c.favorite, isFalse);
      var row = await env.db.qStateDao.getQ(pdfId, bank.fp(1));
      expect(row!.favorite, 0);
      expect(row.difficult, 1);

      await c.setNote('  remember this  ');
      expect(c.note, 'remember this');
      row = await env.db.qStateDao.getQ(pdfId, bank.fp(1));
      expect(row!.note, 'remember this');

      await c.setNote(null);
      expect(c.note, 'remember this');
      await c.setNote('');
      expect(c.note, '');
      row = await env.db.qStateDao.getQ(pdfId, bank.fp(1));
      expect(row!.note, '');

      // Moving to another question loads its own qstate flags.
      await c.setNote('q1 note');
      await c.jump(1);
      expect(c.favorite, isFalse);
      expect(c.difficult, isFalse);
      expect(c.note, '');
      await c.toggleField('favorite');
      expect(c.favorite, isTrue);
      await c.jump(0);
      expect(c.favorite, isFalse);
      expect(c.note, 'q1 note');
    });

    test(
      'finish saves exam, answers, question state and clears the snapshot',
      () async {
        final s = makeSession(
          bank,
          clock: clock,
          config: ExamConfig(
            pdfId: pdfId,
            mode: 'sequential',
            pool: [1, 2, 3, 4],
            count: 4,
          ),
          markedNumbers: [2],
        );
        final c = open(s);
        await c.pick(1); // q1 correct
        await c.go(1); // q2
        expect(s.flags, {1}); // pre-marked q2
        await c.pick(0); // q2 wrong
        clock.now = 12.5;
        await c.pauseAndSave(); // snapshot present before finishing
        expect(await env.db.snapshotDao.loadState(), isNotNull);
        final examId = await c.finish();
        expect(await env.db.snapshotDao.loadState(), isNull);
        final row = (await env.db.examsDao.getExam(examId))!;
        expect(row.pdfId, pdfId);
        expect(row.pdfName, 'Sample');
        expect(row.mode, 'sequential');
        expect(row.kind, 'exam');
        expect(row.source, 'pool');
        expect(row.nQuestions, 4);
        expect(row.correct, 1);
        expect(row.wrong, 1);
        expect(row.unanswered, 2);
        expect(row.score, 25.0);
        expect(row.duration, closeTo(12.5, 0.05));
        final answers = await env.db.examsDao.examAnswers(examId);
        expect(answers.map((a) => a.qnum), [1, 2, 3, 4]);
        expect(answers.map((a) => a.chosen), [1, 0, null, null]);
        expect(answers.map((a) => a.correct), [1, 0, 0, 0]);
        expect(answers.map((a) => a.flagged), [0, 1, 0, 0]);
        final q1 = await env.db.qStateDao.getQ(pdfId, bank.fp(1));
        expect(q1!.timesCorrect, 1);
        expect(q1.inMistakes, 0);
        final q2 = await env.db.qStateDao.getQ(pdfId, bank.fp(2));
        expect(q2!.timesWrong, 1);
        expect(q2.inMistakes, 1);
        expect(q2.marked, 1);
        final q3 = await env.db.qStateDao.getQ(pdfId, bank.fp(3));
        expect(q3!.timesSkipped, 1);
        expect(q3.inSkipped, 1);

        // Further forced saves are blocked after finishing.
        await c.save(force: true);
        expect(await env.db.snapshotDao.loadState(), isNull);
      },
    );

    test('finish confirm rules cover settings, answered, time-up and dynamic modes', () async {
      final standard = makeSession(
        bank,
        clock: clock,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'standard',
          pool: [1, 2],
          count: 2,
        ),
      );
      var c = open(standard);
      expect(c.needsFinishConfirm, isTrue);
      await c.pick(1);
      await c.pick(0); // deselect -> still unanswered
      await c.pick(1);
      await c.go(1);
      expect(c.needsFinishConfirm, isTrue);
      await c.pick(1);
      expect(c.needsFinishConfirm, isFalse); // all answered

      final practice = makeSession(
        bank,
        clock: clock,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'practice',
          pool: [1, 2],
          count: 2,
        ),
      );
      controller.dispose();
      c = open(practice);
      expect(c.needsFinishConfirm, isTrue);

      final endless = makeSession(
        bank,
        clock: clock,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'endless',
          pool: [1, 2, 3],
          count: 0,
        ),
      );
      controller.dispose();
      c = open(endless);
      expect(c.needsFinishConfirm, isFalse);

      final survival = makeSession(
        bank,
        clock: clock,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'survival',
          pool: [1, 2],
          count: 2,
        ),
      );
      controller.dispose();
      c = open(survival);
      expect(c.needsFinishConfirm, isFalse);

      final timed = makeSession(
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
      controller.dispose();
      c = open(timed);
      clock.now = 61;
      expect(timed.timeUp(), isTrue);
      expect(c.needsFinishConfirm, isFalse); // no confirm after time-up

      await env.settings.set('confirm_finish', false);
      final off = makeSession(
        bank,
        clock: clock,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'standard',
          pool: [1, 2],
          count: 2,
        ),
      );
      controller.dispose();
      c = open(off);
      expect(c.needsFinishConfirm, isFalse);
    });

    test(
      'finish without a PDF id uses the bank name and records no qstate',
      () async {
        final s = makeSession(
          bank,
          clock: clock,
          config: ExamConfig(mode: 'standard', pool: [1, 2], count: 2),
        );
        final c = open(s);
        await c.pick(1);
        final examId = await c.finish();
        final row = (await env.db.examsDao.getExam(examId))!;
        expect(row.pdfId, isNull);
        expect(row.pdfName, 'Sample');
        expect(await env.db.qStateDao.listQ(), isEmpty);
      },
    );

    test(
      'practice mode locks answers and exposes correct/wrong states',
      () async {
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
        final c = open(s);
        expect(await c.pick(0), isTrue); // wrong
        expect(s.ans[0], 0);
        expect(s.locked(0), isTrue);
        expect(c.optionStateFor(0), ExamOptionState.wrong);
        expect(c.optionStateFor(1), ExamOptionState.correct);
        expect(c.optionStateFor(2), ExamOptionState.normal);
        expect(await c.pick(1), isFalse);
        expect(await c.pick(0), isFalse);
        expect(s.ans[0], 0);
        final snap = (await env.db.snapshotDao.loadState()) as Map;
        expect(snap['ans'], [0, null, null]);

        await c.go(1);
        expect(await c.pick(1), isTrue); // correct
        expect(c.optionStateFor(1), ExamOptionState.correct);
        expect(c.optionStateFor(0), ExamOptionState.normal);
        expect(c.answered, 2);
        expect(s.score(), 1);
      },
    );

    test(
      'survival mode counts lives, ends at game over and truncates',
      () async {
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
        final c = open(s);
        expect(c.isSurvival, isTrue);
        expect(c.livesLeft, 2);
        expect(c.finishing, isFalse);
        await c.pick(0); // wrong 1
        expect(s.locked(0), isTrue);
        expect(c.optionStateFor(0), ExamOptionState.wrong);
        expect(c.livesLeft, 1);
        expect(c.gameOver, isFalse);
        expect(c.finishing, isFalse);
        await c.go(1);
        await c.pick(1); // correct
        expect(c.livesLeft, 1);
        expect(c.finishing, isFalse);
        await c.go(1);
        await c.pick(0); // wrong 2 -> game over
        expect(c.gameOver, isTrue);
        expect(c.livesLeft, 0);
        expect(c.finishing, isTrue);
        expect(await c.go(1), isFalse);
        expect(c.cur, 2);

        // Jumping back is still allowed; finalize keeps reached/answered questions.
        await c.jump(0);
        expect(c.cur, 0);
        await c.jump(2);
        final examId = await c.finish();
        expect(s.ids.length, 3);
        final row = (await env.db.examsDao.getExam(examId))!;
        expect(row.nQuestions, 3);
        expect(row.correct, 1);
        expect(row.wrong, 2);
        expect(row.unanswered, 0);
      },
    );

    test('endless mode extends on Next, tracks total and finishes only when exhausted', () async {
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
      final c = open(s);
      expect(c.isEndless, isTrue);
      expect(c.questionCount, 1);
      expect(s.remaining.length, 2);
      expect(c.total, 3);
      expect(c.finishing, isFalse);
      expect(c.needsFinishConfirm, isFalse);

      expect(await c.go(1), isTrue);
      expect(c.questionCount, 2);
      expect(c.total, 3);
      expect(c.finishing, isFalse);
      expect(await c.go(1), isTrue);
      expect(c.questionCount, 3);
      expect(c.total, 3);
      expect(c.finishing, isTrue);
      expect(await c.go(1), isFalse); // pool exhausted -> finish flow
      expect(c.questionCount, 3);
      expect(s.remaining, isEmpty);
      expect(s.poolExhausted, isTrue);

      // Answer the current last question, then go back to question 1 and finish:
      // finalize keeps through the furthest visited/answered position.
      await c.pick(1);
      await c.jump(0);
      final examId = await c.finish();
      expect(s.ids.length, 3);
      final row = (await env.db.examsDao.getExam(examId))!;
      expect(row.nQuestions, 3);
      expect(row.correct, 1);
      expect(row.unanswered, 2);
    });

    test('shuffle maps displayed letters to original option indices', () async {
      final bank4 = syntheticBank(pdfId: pdfId, count: 3, optionCount: 4);
      final cfg = ExamConfig(
        pdfId: pdfId,
        mode: 'sequential',
        pool: [1, 2, 3],
        count: 3,
        shuffleOptions: true,
      );
      final s = makeSession(bank4, clock: clock, config: cfg, rng: Random(7));
      final s2 = makeSession(bank4, clock: clock, config: cfg, rng: Random(7));
      expect(s.order.first, s2.order.first);
      expect(s.order.first, isNot([0, 1, 2, 3]));
      expect(s.order.first.toSet(), {0, 1, 2, 3});
      final c = open(s);
      final shownCorrect = s.order.first.indexOf(1);
      expect(shownCorrect, isNot(1)); // order is shuffled
      await c.pick(s.order.first[shownCorrect]);
      expect(s.ans[0], 1);
      expect(s.isCorrect(0), isTrue);
      expect(
        c.optionStateFor(s.order.first[shownCorrect]),
        ExamOptionState.selected,
      );
      expect(c.finishing, isFalse);
      await c.go(1);
      // extend() uses the injected rng in endless mode as well.
      final endless = makeSession(
        bank4,
        clock: clock,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'endless',
          pool: [1, 2, 3],
          count: 0,
          shuffleOptions: true,
        ),
        rng: Random(7),
      );
      await c.go(1); // q3 last
      expect(await c.go(1), isFalse);
      expect(endless.order.length, 1);
      endless.extend();
      expect(endless.order[1].toSet(), {0, 1, 2, 3});
      expect(endless.order[1], isNot([0, 1, 2, 3]));
    });

    test(
      'timed controller reports time-up once and time-left shrinks',
      () async {
        clock.now = 100;
        final s = makeSession(
          bank,
          clock: clock,
          config: ExamConfig(
            pdfId: pdfId,
            mode: 'timed',
            pool: [1, 2, 3],
            count: 3,
            timeLimitMin: 1,
          ),
        );
        final c = open(s);
        expect(c.isTimed, isTrue);
        expect(s.timeLeft(), 60);
        clock.now = 101;
        await c.tick();
        expect(s.timeLeft(), 59);
        clock.now = 160;
        expect(await c.tick(), ExamTickResult.timeUp);
        expect(c.timeOver, isTrue);
        expect(s.timeUp(), isTrue);
        expect(await c.tick(), ExamTickResult.none);
        final examId = await c.finish();
        final row = (await env.db.examsDao.getExam(examId))!;
        expect(row.unanswered, 3);
        expect(row.duration, closeTo(60, 0.05));
      },
    );

    test(
      'discard waits for pending saves, clears the snapshot and blocks writes',
      () async {
        final s = makeSession(bank, clock: clock);
        final c = open(s);
        await c.pick(1);
        expect(await env.db.snapshotDao.loadState(), isNotNull);
        await c.discardExam();
        expect(await env.db.snapshotDao.loadState(), isNull);
        await c.save(force: true);
        await c.pick(2);
        expect(await env.db.snapshotDao.loadState(), isNull);
      },
    );

    test('missing PDF id guards qstate operations without throwing', () async {
      final s = makeSession(
        syntheticBank(pdfId: null, count: 2),
        clock: clock,
        config: ExamConfig(mode: 'sequential', pool: [1, 2], count: 2),
      );
      final c = open(s);
      await c.refreshQState();
      await c.toggleField('favorite');
      await c.setNote('text');
      expect(c.favorite, isFalse);
      expect(c.note, '');
    });
  });

  group('Interrupted exam recovery and resume', () {
    test('saved snapshot restores answers/flags/position and finish persists everything', () async {
      final env = await M5Env.create(prefix: 'm6_resume_');
      addTearDown(env.dispose);
      final pdf = await env.seedPdf(name: 'Algebra');
      final bank = (await env.state.examFlow!.openBank(pdf.id)).bank;
      final clock = FakeClock(10);
      final cfg = ExamConfig(
        pdfId: pdf.id,
        mode: 'sequential',
        pool: [1, 2, 3, 4],
        count: 4,
      );
      final original = makeSession(
        bank,
        clock: clock,
        config: cfg,
        markedNumbers: [2],
      );
      final first = ExamController(
        session: original,
        db: env.db,
        sessions: env.state.sessions!,
        settings: env.settings,
        monotonic: clock.call,
      );
      addTearDown(first.dispose);
      await first.refreshQState();
      await first.pick(1);
      await first.go(1);
      await first.pick(0);
      clock.advance(25);
      await first.pauseAndSave();
      final saved = (await env.db.snapshotDao.loadState()) as Map;
      expect(saved['ids'], [1, 2, 3, 4]);
      expect(saved['ans'], [1, 0, null, null]);
      expect(saved['flags'], [1]);
      expect(saved['cur'], 1);
      expect((saved['elapsed'] as num).toDouble(), closeTo(25, 0.001));

      final resumed = await env.state.examFlow!.resumeInterrupted();
      expect(resumed.action, ExamFlowAction.resumed);
      final restored = resumed.session!;
      expect(restored.ids, original.ids);
      expect(restored.ans, original.ans);
      expect(restored.flags, original.flags);
      expect(restored.visitedMax, 1);
      expect(restored.elapsed(), greaterThanOrEqualTo(25));
      expect(restored.locked(1), isFalse);

      final second = ExamController(
        session: restored,
        db: env.db,
        sessions: env.state.sessions!,
        settings: env.settings,
      );
      addTearDown(second.dispose);
      await second.refreshQState();
      await second.pick(1);
      await second.jump(3);
      await second.pick(0);
      final examId = await second.finish();
      expect(await env.db.snapshotDao.loadState(), isNull);
      final row = (await env.db.examsDao.getExam(examId))!;
      expect(row.pdfName, 'Algebra');
      expect(row.mode, 'sequential');
      expect(row.nQuestions, 4);
      expect(row.correct, 2);
      expect(row.wrong, 1);
      expect(row.unanswered, 1);
      final answers = await env.db.examsDao.examAnswers(examId);
      expect(answers.map((a) => a.chosen), [1, 1, null, 0]);
      expect(answers.map((a) => a.flagged), [0, 1, 0, 0]);
    });

    test(
      'lifecycle-style forced save captures the exact current snapshot state',
      () async {
        final env = await M5Env.create(prefix: 'm6_lifecycle_');
        addTearDown(env.dispose);
        final pdfId = await seedDummyPdf(env);
        final clock = FakeClock(1000);
        final bank = syntheticBank(pdfId: pdfId, count: 5);
        final s = makeSession(bank, clock: clock);
        final c = ExamController(
          session: s,
          db: env.db,
          sessions: env.state.sessions!,
          settings: env.settings,
          monotonic: clock.call,
        );
        addTearDown(c.dispose);
        await c.refreshQState();
        await c.pick(1);
        clock.advance(7.5);
        await c.save(force: true); // what the lifecycle observer does
        final saved = (await env.db.snapshotDao.loadState()) as Map;
        expect(saved['ids'], s.ids);
        expect(saved['ans'], [1, null, null, null]);
        expect(saved['cur'], 0);
        expect((saved['elapsed'] as num).toDouble(), closeTo(7.5, 0.001));
      },
    );

    test(
      'explicit discard clears the snapshot and keeps the PDF usable',
      () async {
        final env = await M5Env.create(prefix: 'm6_discard_');
        addTearDown(env.dispose);
        final pdf = await env.seedPdf(name: 'Algebra');
        final bank = (await env.state.examFlow!.openBank(pdf.id)).bank;
        final clock = FakeClock(0);
        final s = makeSession(
          bank,
          clock: clock,
          config: ExamConfig(
            pdfId: pdf.id,
            mode: 'sequential',
            pool: [1, 2],
            count: 2,
          ),
        );
        final c = ExamController(
          session: s,
          db: env.db,
          sessions: env.state.sessions!,
          settings: env.settings,
          monotonic: clock.call,
        );
        addTearDown(c.dispose);
        await c.pick(0);
        expect(await env.db.snapshotDao.loadState(), isNotNull);
        await c.discardExam();
        expect(await env.db.snapshotDao.loadState(), isNull);
        final resumed = await env.state.examFlow!.resumeInterrupted();
        expect(resumed.action, ExamFlowAction.none);
      },
    );
  });
}

extension on ExamController {
  bool modeLabelIs(String label) => modeLabel(session.mode) == label;
}
