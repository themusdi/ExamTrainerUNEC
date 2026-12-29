import 'dart:convert';
import 'dart:math';

import 'package:exam_trainer/core/result.dart';
import 'package:exam_trainer/data/models/exam_models.dart';
import 'package:exam_trainer/pdf/question_bank.dart';
import 'package:flutter_test/flutter_test.dart';

import '../m3_test_utils.dart';

void main() {
  late M3Env env;
  late QuestionBank bank;
  setUpAll(() {
    env = M3Env.create('m3_session_');
    bank = QuestionBank(
      path: 'test/fixtures/pdf/sample_40.pdf',
      questions: sampleQuestions(env),
      pdfId: 1,
      name: 'Algebra',
    );
  });
  tearDownAll(() {
    bank.close();
    env.dispose();
  });

  test('sequential session matches the Python reference outputs', () async {
    final ref = readJson('test/fixtures/export/session_results.json');
    final cfg = ExamConfig.fromDict(ref['config']);
    final s = Session.create(
      bank,
      cfg,
      monotonic: () => 0.0,
      clock: () => DateTime(2026, 12, 24, 12, 0, 0),
    );
    for (var i = 0; i < (ref['ans']! as List).length; i++) {
      expect(s.answer(i, i % 3), isTrue);
    }
    s.flags.add(3);
    s.finalize();
    expect(s.ids, ref['ids']);
    expect(s.order, ref['order']);
    expect(s.ans, ref['ans']);
    expect(s.flags.toList()..sort(), ref['flags']);
    final summary = s.summary().toMap();
    final refSummary = ref['summary']! as Map;
    for (final key in ['n', 'correct', 'wrong', 'unanswered', 'percent']) {
      expect(summary[key], refSummary[key], reason: key);
    }
    expect(summary['duration'], 0.0);
    expect(s.results(), ref['results']);
    expect(s.answerRecords(), ref['answer_records']);
    expect(s.wrongIds(), ref['wrong_ids']);
    expect(
      '${s.score()} / ${s.ids.length} (${s.percent().toStringAsFixed(1)}%)',
      '5 / 14 (35.7%)',
    );
    final record = s.examRecord('Algebra');
    final refRecord = ref['exam_record']! as Map;
    for (final key in refRecord.keys) {
      if (key == 'started_at') continue;
      expect(record[key], refRecord[key], reason: 'exam_record.$key');
    }
    expect(record['started_at'], '2026-12-24T12:00:00');
    expect(record['finished_at'], '2026-12-24T12:00:00');
    expect(
      jsonEncode(s.toState()['ids']),
      jsonEncode([for (var i = 1; i <= 14; i++) i]),
    );
  });

  test('Python snapshot state restores into a Session', () async {
    final expected = readJson('test/fixtures/db/legacy_v1_expected.json');
    final raw =
        ((expected['tables']! as Map)['session_state']! as List).single as Map;
    final state = (jsonDecode(raw['data'] as String) as Map)
        .cast<String, Object?>();
    final s = Session.fromState(bank, state);
    expect(s.ids, [1, 2, 3]);
    expect(s.ans, [1, null, 0]);
    expect(s.flags, {0});
    expect(s.config.mode, 'standard');
    expect(s.config.pool, [1, 2, 3]);
    expect(s.startedAt, '2026-12-23T21:58:00');
    expect(s.visitedMax, 2);
    expect(s.finalized, isFalse);
    expect(s.elapsed(), greaterThanOrEqualTo(42.5));
    // resume() started the clock; elapsed grows past the stored base.
    final s2 = Session.fromState(bank, state);
    expect(s2.summary().n, 3);
  });

  test(
    'state roundtrip keeps answers, flags, remaining and visited position',
    () {
      final cfg = ExamConfig(
        pdfId: 1,
        mode: 'endless',
        pool: [1, 2, 3, 4, 5],
        count: 5,
        shuffleOptions: true,
        source: 'mistakes',
        sourceLabel: 'Active mistakes',
        revision: true,
      );
      var mono = 0.0;
      final s = Session.create(
        bank,
        cfg,
        rng: Random(7),
        monotonic: () => mono,
        clock: () => DateTime(2026, 1, 2, 3, 4, 5),
      );
      mono += 10.0;
      s.answer(0, 0);
      s.visit(0);
      expect(s.extend(), isTrue);
      s.visit(1);
      final state = jsonDecode(jsonEncode(s.toState())) as Map<String, Object?>;
      expect(state['pdf_id'], 1);
      expect(state['flags'], isEmpty);
      expect(state['cur'], 1);
      final restored = Session.fromState(bank, state);
      expect(restored.ids, s.ids);
      expect(restored.order, s.order);
      expect(restored.ans, s.ans);
      expect(restored.remaining, s.remaining);
      expect(restored.visitedMax, 1);
      expect(restored.config.toDict(), s.config.toDict());
      expect(restored.startedAt, '2026-01-02T03:04:05');
      expect(restored.elapsed(), greaterThanOrEqualTo(10.0));
      expect(restored.elapsed(), lessThan(11.0));
    },
  );

  test('fromState drops vanished questions and invalid option orders', () {
    final cfg = ExamConfig(
      pdfId: 1,
      mode: 'sequential',
      pool: [1, 2, 3],
      count: 3,
    );
    final s = Session.create(bank, cfg);
    final state = s.toState();
    (state['ids']! as List).add(999);
    final order = state['order']! as List;
    order.add([0, 1, 2, 3]);
    (state['ans']! as List).add(1);
    state['order'] = [
      order[0],
      [0, 1],
      ...order.skip(2),
    ];
    // ids: [1,2,3,999]; order for id 2 is invalid (length 2).
    final restored = Session.fromState(bank, state);
    expect(restored.ids, [1, 3]);
    expect(restored.order.length, 2);
    final state2 = s.toState();
    state2['ids'] = [999, 1000];
    state2['order'] = [
      [0],
      [0],
    ];
    state2['ans'] = [null, null];
    state2['flags'] = [];
    expect(() => Session.fromState(bank, state2), throwsA(isA<ValueError>()));
  });

  test('fromRecord rebuilds a finished exam from history rows', () async {
    final db = await env.openFixture('legacy_v1.db');
    addTearDown(db.close);
    final exam = (await db.examsDao.getExam(1))!.toMap();
    final answers = [
      for (final a in await db.examsDao.examAnswers(1)) a.toMap(),
    ];
    final s = Session.fromRecord(bank, exam, answers);
    expect(s.ids, [for (var i = 1; i <= 10; i++) i]);
    expect(s.order.length, 10);
    expect(s.ans, [0, 1, 2, 3, 0, 1, 2, 3, 0, 1]);
    expect(s.flags, {1});
    expect(s.missing, 0);
    expect(s.finalized, isTrue);
    expect(s.mode, 'timed');
    expect(s.config.timeLimitMin, 20);
    expect(s.startedAt, '2026-12-20T18:00:00');
    expect(s.elapsed(), 754.4);
    expect(s.ids.length, 10);

    // Removed PDF with unknown fingerprints: all rows count as missing.
    final exam4 = (await db.examsDao.getExam(4))!.toMap();
    final answers4 = [
      for (final a in await db.examsDao.examAnswers(4)) a.toMap(),
    ];
    final s4 = Session.fromRecord(bank, exam4, answers4);
    expect(s4.ids, isEmpty);
    expect(s4.missing, 4);
    expect(s4.score(), 0);
    expect(s4.percent(), 0.0);
  });

  test(
    'fromRecord falls back to qnum and repairs invalid option order/chosen',
    () {
      final row = <String, Object?>{
        'pdf_id': 1,
        'pdf_name': 'Algebra',
        'mode': 'standard',
        'kind': 'exam',
        'source': 'pool',
        'started_at': '2026-01-01T10:00:00',
        'finished_at': '2026-01-01T10:05:00',
        'n_questions': 3,
        'correct': 0,
        'wrong': 0,
        'unanswered': 3,
        'score': 0.0,
        'duration': 300.0,
        'config': '{bad json',
      };
      expect(
        () => Session.fromRecord(bank, row, const []),
        throwsA(isA<ValueError>()),
      );
      row['config'] = jsonEncode({'pdf_id': 1, 'mode': 'standard', 'count': 3});
      final s = Session.fromRecord(bank, row, [
        {'qnum': 2, 'fp': null, 'chosen': 99, 'flagged': 1, 'opt_order': 'bad'},
        {
          'qnum': 3,
          'fp': 'no-such-fp',
          'chosen': 0,
          'flagged': 0,
          'opt_order': '[]',
        },
        {
          'qnum': 1,
          'fp': bank.fp(1),
          'chosen': 1,
          'flagged': 0,
          'opt_order': '[9, 8]',
        },
      ]);
      // qnum 2 used (fp null); qnum 3 has a non-empty unknown fp -> missing;
      // qnum 1 found by fingerprint.
      expect(s.ids, [2, 1]);
      expect(s.missing, 1);
      expect(s.order[0], [0, 1, 2, 3]);
      expect(s.order[1], [0, 1, 2, 3]);
      expect(s.ans, [null, 1]);
      expect(s.flags, {0});
      expect(s.finalized, isTrue);
      expect(s.mode, 'standard');
    },
  );

  test('mode labels, defaults and buildPool', () {
    expect(modeLabel('standard'), 'Standard');
    expect(modeLabel('timed'), 'Timed');
    expect(modeLabel('practice'), 'Practice');
    expect(modeLabel('sequential'), 'Sequential');
    expect(modeLabel('endless'), 'Endless');
    expect(modeLabel('survival'), 'Survival');
    expect(modeLabel('custom_mode'), 'Custom_Mode');
    expect(modeOrder, [
      'standard',
      'timed',
      'practice',
      'sequential',
      'endless',
      'survival',
    ]);
    final cfg = ExamConfig.fromDict(null);
    expect(cfg.toDict(), {
      'pdf_id': null,
      'mode': 'standard',
      'pool': <int>[],
      'count': 30,
      'shuffle_options': false,
      'time_limit_min': null,
      'lives': 1,
      'revision': false,
      'source': 'pool',
      'source_label': '',
    });
    final parsed = ExamConfig.fromDict({
      'mode': 'timed',
      'count': '12',
      'pool': [1, 'x', 3],
      'time_limit_min': 15,
      'lives': 2,
      'unknown_field': 'ignored like Python from_dict',
    });
    expect(parsed.count, 12);
    expect(parsed.pool, [1, 3]);
    expect(parsed.timeLimitMin, 15.0);
    expect(parsed.lives, 2);
    expect(parsed.toDict().containsKey('unknown_field'), isFalse);
    expect(buildPool(bank, '').ids, [for (var i = 1; i <= 40; i++) i]);
    expect(buildPool(bank, null).ids.length, 40);
    expect(buildPool(bank, '1,3-5,99').ids, [1, 3, 4, 5]);
    expect(buildPool(bank, '1,3-5,99').bad, ['99']);
    final reported = buildPool(bank, '5-3, 2');
    expect(reported.ids, [2, 3, 4, 5]);
  });

  test(
    'creation rules: empty pool, count cap, random sample, marked flags',
    () {
      expect(
        () => Session.create(bank, ExamConfig(pool: [999], count: 5)),
        throwsA(isA<ValueError>()),
      );
      final s = Session.create(
        bank,
        ExamConfig(pool: [1, 2, 2, 3, 4], count: 3),
        markedNumbers: [2, 4],
        rng: Random(1),
      );
      expect(s.ids.length, 3);
      expect(s.ids.toSet().length, 3);
      expect(s.ids.every((n) => [1, 2, 3, 4].contains(n)), isTrue);
      for (var i = 0; i < s.ids.length; i++) {
        expect(s.flags.contains(i), [2, 4].contains(s.ids[i]));
      }
      final all = Session.create(bank, ExamConfig(pool: [1, 2, 3], count: 0));
      expect(all.ids.toSet(), {1, 2, 3});
      final capped = Session.create(bank, ExamConfig(pool: [1, 2], count: 50));
      expect(capped.ids.length, 2);
      final seq = Session.create(
        bank,
        ExamConfig(mode: 'sequential', pool: [5, 1, 3, 2], count: 2),
      );
      expect(seq.ids, [1, 2]);
      final shuffled = Session.create(
        bank,
        ExamConfig(pool: [1, 2, 3, 4, 5], count: 5, shuffleOptions: true),
        rng: Random(42),
      );
      for (final order in shuffled.order) {
        expect(order.toSet(), {0, 1, 2, 3});
        expect(order.length, 4);
      }
    },
  );

  test(
    'answering: standard toggles, feedback modes lock, odd modes count dynamic',
    () {
      final standard = Session.create(bank, ExamConfig(pool: [1, 2], count: 2));
      expect(standard.locked(0), isFalse);
      expect(standard.answer(0, 1), isTrue);
      expect(standard.ans[0], 1);
      expect(
        standard.status(0),
        'correct',
      ); // sample q1 option index 1 is correct
      expect(standard.answer(0, 1), isTrue);
      expect(standard.ans[0], isNull);
      expect(standard.status(0), 'skipped');
      standard.answer(0, 0);
      expect(standard.status(0), 'wrong');
      expect(standard.score(), 0);
      expect(standard.answered(), 1);
      expect(standard.unanswered(), 1);
      expect(standard.wrong(), 1);
      expect(standard.wrongIds(), standard.ids);
      standard.finalize();
      expect(standard.answer(0, 1), isFalse);

      for (final mode in ['practice', 'survival']) {
        final s = Session.create(
          bank,
          ExamConfig(mode: mode, pool: [1, 2, 3], count: 3, lives: 1),
        );
        expect(s.feedback, isTrue);
        expect(s.answer(0, 0), isTrue);
        expect(s.locked(0), isTrue);
        expect(s.answer(0, 1), isFalse); // locked, cannot change or clear
        expect(s.ans[0], 0);
      }
      final survival = Session.create(
        bank,
        ExamConfig(mode: 'survival', pool: [1, 2, 3, 4], count: 4, lives: 1),
      );
      survival.answer(0, 0); // wrong (q1 correct is option 1)
      expect(survival.gameOver, isTrue);
      final withLives = Session.create(
        bank,
        ExamConfig(mode: 'survival', pool: [1, 2], count: 2, lives: 2),
      );
      withLives.answer(0, 0);
      expect(withLives.gameOver, isFalse);
      expect(withLives.lives, 2);
      expect(survival.poolExhausted, isFalse);

      // Endless: extend until exhausted; finalize keeps only reached questions.
      final endless = Session.create(
        bank,
        ExamConfig(mode: 'endless', pool: [1, 2, 3], count: 3),
        rng: Random(3),
      );
      expect(endless.ids.length, 1);
      expect(endless.remaining.length, 2);
      expect(endless.extend(), isTrue);
      expect(endless.extend(), isTrue);
      expect(endless.extend(), isFalse);
      expect(endless.poolExhausted, isTrue);
      endless.answer(0, 1);
      endless.visit(0);
      endless.answer(1, 1);
      endless.visit(1);
      // third question neither visited nor answered -> dropped.
      endless.flags.add(2);
      endless.finalize();
      expect(endless.ids.length, 2);
      expect(endless.flags.contains(2), isFalse);
      // An answered later question keeps the range up to it.
      final e2 = Session.create(
        bank,
        ExamConfig(mode: 'endless', pool: [1, 2, 3, 4], count: 4),
      );
      e2.extend();
      e2.extend();
      e2.answer(2, 1);
      e2.flags.add(2);
      e2.finalize();
      expect(e2.ids.length, 3);
      expect(e2.flags, {2});
    },
  );

  test('timing: pause/resume, time limit, time up', () {
    var mono = 100.0;
    final s = Session(
      bank: bank,
      config: ExamConfig(
        mode: 'timed',
        pool: [1, 2],
        count: 2,
        timeLimitMin: 1,
      ),
      ids: [1, 2],
      monotonic: () => mono,
      clock: () => DateTime(2026, 1, 1, 12, 0, 0),
    );
    s.resume();
    expect(s.elapsed(), 0.0);
    expect(s.timeLimit(), 60.0);
    mono += 12.5;
    expect(s.timeLeft(), 47.5);
    expect(s.timeUp(), isFalse);
    s.pause();
    final paused = s.elapsed();
    expect(paused, 12.5);
    mono += 100;
    expect(s.elapsed(), 12.5); // paused does not grow
    s.resume();
    mono += 10;
    expect(s.elapsed(), 22.5);
    mono += 50;
    expect(s.timeLeft(), 0.0);
    expect(s.timeUp(), isTrue);
    expect(s.timeLimit(), 60.0);
    expect(s.startedAt, '2026-01-01T12:00:00');
    final unlimited = Session(
      bank: bank,
      config: ExamConfig(mode: 'timed', timeLimitMin: null),
      ids: [1],
      monotonic: () => 0,
    );
    expect(unlimited.timeLimit(), isNull);
    expect(unlimited.timeLeft(), isNull);
    expect(unlimited.timeUp(), isFalse);
    final notTimed = Session(
      bank: bank,
      config: ExamConfig(mode: 'standard', timeLimitMin: 5),
      ids: [1],
      monotonic: () => 0,
    );
    expect(notTimed.timeLimit(), isNull);
  });

  test('retryConfig copies the mode and marks a revision retry', () {
    for (final mode in ['standard', 'timed', 'practice', 'sequential']) {
      final s = Session.create(
        bank,
        ExamConfig(
          pdfId: 1,
          mode: mode,
          pool: [1, 2, 3],
          count: 3,
          shuffleOptions: true,
          timeLimitMin: 10,
          source: 'mistakes',
          sourceLabel: 'Active mistakes',
        ),
      );
      s.answer(0, 1); // correct
      s.answer(1, 0); // wrong
      final cfg = retryConfig(s);
      expect(cfg.pdfId, 1);
      expect(cfg.mode, mode);
      expect(cfg.pool, s.wrongIds());
      expect(cfg.count, 2);
      expect(cfg.shuffleOptions, isTrue);
      expect(cfg.timeLimitMin, mode == 'timed' ? 10 : isNull);
      expect(cfg.revision, isTrue);
      expect(cfg.source, 'retry');
      expect(cfg.sourceLabel, 'Wrong / unanswered questions');
      expect(retryConfig(s, shuffle: false).shuffleOptions, isFalse);
    }
    final endless = Session.create(
      bank,
      ExamConfig(mode: 'endless', pool: [1, 2], count: 2),
    );
    endless.answer(0, 0);
    final cfg = retryConfig(endless);
    expect(cfg.mode, 'standard');
    expect(cfg.timeLimitMin, isNull);
    expect(cfg.revision, isTrue);
  });

  test('examRecord config JSON and revision kind use Python JSON formatting', () {
    final s = Session.create(
      bank,
      ExamConfig(
        pdfId: 1,
        mode: 'practice',
        pool: [1, 2],
        count: 2,
        shuffleOptions: true,
        revision: true,
        source: 'marked',
        sourceLabel: 'Marked for review',
      ),
      monotonic: () => 0.0,
      clock: () => DateTime(2026, 2, 3, 4, 5, 6),
    );
    s.answer(0, 1);
    final rec = s.examRecord('Algebra');
    expect(rec['kind'], 'revision');
    expect(rec['mode'], 'practice');
    expect(rec['score'], 50.0);
    expect(rec['duration'], 0.0);
    expect(rec['started_at'], '2026-02-03T04:05:06');
    expect(rec['finished_at'], '2026-02-03T04:05:06');
    expect(
      rec['config'],
      '{"pdf_id": 1, "mode": "practice", "count": 2, "shuffle_options": true, '
      '"time_limit_min": null, "lives": 1, "revision": true, '
      '"source": "marked", "source_label": "Marked for review"}',
    );
  });
}
