import 'dart:convert';
import 'dart:io';

import 'package:exam_trainer/data/models/exam_models.dart';
import 'package:exam_trainer/pdf/question_bank.dart';
import 'package:exam_trainer/services/export/csv_exporter.dart';
import 'package:exam_trainer/services/revision_service.dart';
import 'package:exam_trainer/services/session_service.dart';
import 'package:exam_trainer/services/stats_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../m3_test_utils.dart';

void main() {
  late M3Env env;
  late QuestionBank bank;
  setUpAll(() {
    env = M3Env.create('m3_srs_');
    bank = QuestionBank(
      path: p.normalize(p.absolute('test/fixtures/pdf/sample_40.pdf')),
      questions: sampleQuestions(env),
      pdfId: 1,
      name: 'Algebra',
    );
  });
  tearDownAll(() {
    bank.close();
    env.dispose();
  });

  group('statistics and CSV exports against Python references', () {
    test('overview/recent/daily/per_pdf match stats_expected.json', () async {
      final expected = readJson('test/fixtures/export/stats_expected.json');
      final db = await env.openFixture('legacy_v1.db', clock: fixedClock);
      addTearDown(db.close);
      final stats = StatsService(db, today: () => DateTime(2026, 12, 24));

      expect(
        deepJsonEquals(await stats.overview(), expected['overview']),
        isTrue,
        reason:
            'overview: ${await stats.overview()} vs ${expected['overview']}',
      );
      expect(
        deepJsonEquals(await stats.overview(days: 7), expected['last7']),
        isTrue,
      );
      expect(
        deepJsonEquals(await stats.overview(days: 30), expected['last30']),
        isTrue,
      );
      expect(
        deepJsonEquals(await stats.perPdf(), expected['per_pdf']),
        isTrue,
        reason: '${await stats.perPdf()} vs ${expected['per_pdf']}',
      );
      expect(
        deepJsonEquals(await stats.daily(days: 30), expected['daily']),
        isTrue,
      );
      expect(
        deepJsonEquals(await stats.recentExams(limit: 20), expected['recent']),
        isTrue,
      );
      final history = [
        for (final e in await db.examsDao.listExams()) e.toMap(),
      ];
      expect(deepJsonEquals(history, expected['history']), isTrue);
    });

    test(
      'info: per-PDF statistics include renamed/removed names and filters',
      () async {
        final db = await env.openFixture('legacy_v1.db');
        addTearDown(db.close);
        final stats = StatsService(db, today: () => DateTime(2026, 12, 24));
        final perPdf = await stats.perPdf();
        expect(perPdf.map((e) => e['name']).toList(), [
          'Algebra',
          'Geometry notes',
          'Old Physics (removed)',
        ]);
        // Filter by PDF and by window.
        final algebra = await stats.overview(pdfId: 1);
        expect(algebra['exams'], 2);
        expect(algebra['questions'], 16);
        expect(algebra['correct'], 12);
        expect(algebra['wrong'], 3);
        expect(algebra['unanswered'], 1);
        expect(algebra['answered'], 15);
        expect(algebra['accuracy'], closeTo(80.0, 1e-9));
        expect(algebra['avg_score'], closeTo(76.665, 1e-9));
        expect(algebra['best'], 83.33);
        expect(algebra['time'], closeTo(877.8000000000001, 1e-9));
        expect((await stats.overview(pdfId: 2))['exams'], 1);
        expect((await stats.recentExams(limit: 2)).map((e) => e['id']), [2, 4]);
        final recentPdf = await stats.recentExams(limit: 9, pdfId: 1);
        expect(recentPdf.map((e) => e['id']), [1, 2]);
        final daily = await stats.daily(days: 5);
        expect(daily.length, 5);
        expect(daily.last['date'], '2026-12-24');
        expect(daily.last['exams'], 1);
        expect(daily.first['date'], '2026-12-20');
        expect(daily.first['exams'], 1);
        expect(daily[1]['exams'], 0);
        expect(daily[1]['avg_score'], isNull);
      },
    );

    test('empty database statistics have zero/null values', () async {
      final db = await env.openFresh();
      addTearDown(db.close);
      final stats = StatsService(db, today: () => DateTime(2026, 12, 24));
      final o = await stats.overview();
      expect(o, {
        'exams': 0,
        'questions': 0,
        'answered': 0,
        'correct': 0,
        'wrong': 0,
        'unanswered': 0,
        'accuracy': null,
        'avg_score': null,
        'best': null,
        'time': 0.0,
      });
      expect(await stats.perPdf(), isEmpty);
      expect(await stats.recentExams(), isEmpty);
      final daily = await stats.daily(days: 3);
      expect(daily.map((e) => e['date']), [
        '2026-12-22',
        '2026-12-23',
        '2026-12-24',
      ]);
      expect(
        daily.every((e) => e['exams'] == 0 && e['avg_score'] == null),
        isTrue,
      );
    });

    test('history.csv bytes match the Python reference exactly', () async {
      final out = p.join(env.tempDir.path, 'history.csv');
      final db = await env.openFixture('legacy_v1.db');
      addTearDown(db.close);
      final exams = await db.examsDao.listExams();
      final count = await CsvExporter.exportHistoryCsv(out, exams);
      expect(count, 4);
      final expected = File('test/fixtures/export/history.csv')
          .readAsBytesSync();
      final actual = File(out).readAsBytesSync();
      expect(actual, expected);
      expect(actual.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
      expect(utf8.decode(actual.sublist(3)), contains('\r\n'));
    });

    test('stats.csv bytes match the Python reference exactly', () async {
      final out = p.join(env.tempDir.path, 'stats.csv');
      final db = await env.openFixture('legacy_v1.db');
      addTearDown(db.close);
      final stats = StatsService(db, today: () => DateTime(2026, 12, 24));
      await CsvExporter.exportStatsCsv(
        out,
        overall: await stats.overview(),
        last7: await stats.overview(days: 7),
        last30: await stats.overview(days: 30),
        perPdf: await stats.perPdf(),
        daily: await stats.daily(days: 30),
        now: DateTime(2026, 12, 24, 12, 0),
      );
      final expected = File('test/fixtures/export/stats.csv').readAsBytesSync();
      final actual = File(out).readAsBytesSync();
      expect(actual, expected);
    });

    test('CSV quoting follows Python csv.writer for commas and quotes', () {
      expect(CsvExporter.field('plain'), 'plain');
      expect(CsvExporter.field('a,b'), '"a,b"');
      expect(CsvExporter.field('a"b'), '"a""b"');
      expect(CsvExporter.field('a\nb'), '"a\nb"');
      expect(CsvExporter.field(null), '');
      final bytes = CsvExporter.csvBytes([
        ['x', 'y'],
        ['a,b', 'q"z'],
      ]);
      expect(utf8.decode(bytes.sublist(3)), 'x,y\r\n"a,b","q""z"\r\n');
    });

    test('CSV neutralizes spreadsheet formula cells', () {
      for (final raw in [
        '=1+1',
        '+SUM(A1)',
        '-2+3',
        '@SUM(A1)',
        '\t=1+1',
        ' =1+1',
      ]) {
        expect(CsvExporter.field(raw), startsWith("'"));
      }
      expect(CsvExporter.field('plain'), 'plain');
      expect(CsvExporter.field(-5), '-5');
      final bytes = CsvExporter.csvBytes([
        ['x'],
        ['=1+1'],
        [' =2+2'],
      ]);
      expect(utf8.decode(bytes.sublist(3)), "x\r\n'=1+1\r\n' =2+2\r\n");
    });
  });

  group('session persistence', () {
    test('snapshot JSON saved from a Python state is byte-identical', () async {
      final expected = readJson('test/fixtures/db/legacy_v1_expected.json');
      final row =
          ((expected['tables']! as Map)['session_state']! as List).single
              as Map;
      final db = await env.openFixture('legacy_v1.db', clock: fixedClock);
      addTearDown(db.close);
      final service = SessionService(db);
      final restored = await service.restoreState(bank);
      expect(restored, isNotNull);
      expect(restored!.ids, [1, 2, 3]);
      expect(restored.ans, [1, null, 0]);
      expect(restored.flags, {0});
      final state2 = restored.toState();
      expect(state2['elapsed'], closeTo(42.5, 0.5));
      state2['elapsed'] = 42.5; // restored.resume() adds a few microseconds
      await db.snapshotDao.saveState(state2);
      final raw = await db.queryOne(
        'SELECT data, updated_at FROM session_state',
      );
      expect(raw!['data'], row['data']);
      expect(raw['updated_at'], '2026-12-24T12:00:00');
    });

    test(
      'no snapshot returns null; snapshots with vanished questions throw',
      () async {
        final db = await env.openFresh();
        addTearDown(db.close);
        final service = SessionService(db);
        expect(await service.restoreState(bank), isNull);
        final s = Session.create(
          bank,
          ExamConfig(pdfId: 1, mode: 'sequential', pool: [39, 40], count: 2),
        );
        final state = s.toState();
        state['ids'] = [999, 1000];
        state['order'] = [
          [0],
          [0],
        ];
        state['ans'] = [null, null];
        state['flags'] = [];
        await db.snapshotDao.saveState(state);
        await expectLater(service.restoreState(bank), throwsA(isA<Object>()));
        await service.clearState();
        expect(await service.restoreState(bank), isNull);
      },
    );

    test(
      'saveFinished saves exam, answers, question state and clears snapshot',
      () async {
        final db = await env.openFixture('legacy_v1.db', clock: fixedClock);
        addTearDown(db.close);
        final service = SessionService(db);
        final cfg = ExamConfig(
          pdfId: 1,
          mode: 'sequential',
          pool: [1, 2, 3],
          count: 3,
          revision: true,
          source: 'mistakes',
          sourceLabel: 'Active mistakes',
        );
        final s = Session.create(
          bank,
          cfg,
          monotonic: () => 0.0,
          clock: fixedClock,
        );
        s.answer(0, 1); // correct (revision clears mistake/skipped)
        s.answer(1, 0); // wrong
        s.flags.add(2);
        // question 3 stays unanswered
        s.finalize();
        await service.saveState(s);
        expect(await db.snapshotDao.loadState(), isNotNull);
        final eid = await service.saveFinished(s, 'Algebra');
        expect(eid, 5);
        expect(await db.snapshotDao.loadState(), isNull);
        final row = (await db.examsDao.getExam(eid))!;
        expect(row.pdfId, 1);
        expect(row.pdfName, 'Algebra');
        expect(row.mode, 'sequential');
        expect(row.kind, 'revision');
        expect(row.source, 'mistakes');
        expect(row.nQuestions, 3);
        expect(row.correct, 1);
        expect(row.wrong, 1);
        expect(row.unanswered, 1);
        expect(row.score, 33.33);
        expect(row.finishedAt, '2026-12-24T12:00:00');
        expect(
          row.config,
          '{"pdf_id": 1, "mode": "sequential", "count": 3, '
          '"shuffle_options": false, "time_limit_min": null, "lives": 1, '
          '"revision": true, "source": "mistakes", '
          '"source_label": "Active mistakes"}',
        );
        final answers = await db.examsDao.examAnswers(eid);
        expect(answers.map((a) => a.qnum), [1, 2, 3]);
        expect(answers.map((a) => a.chosen), [1, 0, null]);
        expect(answers[2].flagged, 1);

        // Revision correct clears mistake/skipped, wrong adds mistake,
        // skipped marks in_skipped.
        final q1 = await db.qStateDao.getQ(1, bank.fp(1));
        expect(q1!.inMistakes, 0);
        expect(q1.inSkipped, 0);
        expect(q1.marked, 0);
        final q2 = await db.qStateDao.getQ(1, bank.fp(2));
        expect(q2!.inMistakes, 1);
        final q3 = await db.qStateDao.getQ(1, bank.fp(3));
        expect(q3!.inSkipped, 1);
        expect(q3.marked, 1);

        // Reload for review from history.
        final review = await service.loadHistorySession(bank, eid);
        expect(review.ids, [1, 2, 3]);
        expect(review.ans, [1, 0, null]);
        expect(review.flags, {2});
        expect(review.finalized, isTrue);
        expect(review.summary().correct, 1);
        expect(review.mode, 'sequential');
        expect(review.missing, 0);
      },
    );

    test(
      'saveFinished handles a retry session without a PDF id gracefully',
      () async {
        final db = await env.openFresh(clock: fixedClock);
        addTearDown(db.close);
        final service = SessionService(db);
        final s = Session.create(
          bank,
          ExamConfig(mode: 'standard', pool: [1, 2], count: 2),
        );
        s.answer(0, 1);
        s.finalize();
        final eid = await service.saveFinished(s, 'No id');
        expect(await db.examsDao.getExam(eid), isNotNull);
        expect(await db.qStateDao.listQ(), isEmpty); // pdf_id null -> no qstate
        expect(
          await service
              .loadHistorySession(bank, eid)
              .then((v) => v.ids.toSet()),
          {1, 2},
        );
        await expectLater(
          service.loadHistorySession(bank, 999),
          throwsA(isA<ArgumentError>()),
        );
      },
    );
  });

  group('revision pools', () {
    test(
      'counts, countsByPdf, questions, pool and config from the fixture',
      () async {
        final db = await env.openFixture('legacy_v1.db');
        addTearDown(db.close);
        final rev = RevisionService(db);
        expect(await rev.counts(pdfId: 1), {
          'mistakes': 2,
          'skipped': 1,
          'marked': 3,
          'difficult': 1,
          'favorite': 1,
          'notes': 2,
        });
        expect(await rev.counts(), {
          'mistakes': 2,
          'skipped': 1,
          'marked': 3,
          'difficult': 1,
          'favorite': 1,
          'notes': 2,
        });
        final byPdf = await rev.countsByPdf();
        expect(byPdf.keys.toList(), [1]);
        expect(byPdf[1], {
          'mistakes': 2,
          'skipped': 1,
          'marked': 3,
          'difficult': 1,
          'favorite': 1,
          'notes': 2,
        });
        final mistakes = await rev.questions(1, ['mistakes']);
        expect(mistakes.map((r) => r.qnum), [2, 5]); // times_wrong DESC, qnum
        expect(
          (await rev.questions(1, [
            'mistakes',
          ], mostMissedFirst: false)).map((r) => r.qnum),
          [2, 5],
        );
        final union = await rev.questions(1, [
          'mistakes',
          'marked',
          'favorite',
        ]);
        expect(union.map((r) => r.qnum).toList(), [2, 5, 1, 3, 4]);
        expect(await rev.questions(1, ['unknown']), isEmpty);
        expect(await rev.pool(1, ['marked']), [1, 3, 4]);
        expect(await rev.pool(1, ['marked'], bank: bank), [1, 3, 4]);
        final cfg = await rev.makeConfig(1, [
          'mistakes',
          'skipped',
        ], mode: 'timed');
        expect(cfg.pdfId, 1);
        expect(cfg.mode, 'timed');
        expect(cfg.pool, [2, 5, 3]);
        expect(cfg.count, 3);
        expect(cfg.revision, isTrue);
        expect(cfg.source, 'revision');
        expect(cfg.sourceLabel, 'Active mistakes, Unanswered');
        final single = await rev.makeConfig(
          1,
          ['favorite'],
          label: 'Custom',
          revision: false,
        );
        expect(single.source, 'favorite');
        expect(single.sourceLabel, 'Custom');
        expect(single.revision, isFalse);
        expect(single.pool, [1]);
      },
    );

    test(
      'clearMistake removes only mistake and skipped flags, keeps history',
      () async {
        final db = await env.openFixture('legacy_v1.db');
        addTearDown(db.close);
        final rev = RevisionService(db);
        final fp3 = bank.fp(3);
        expect((await db.qStateDao.getQ(1, fp3))!.inSkipped, 1);
        await rev.clearMistake(1, fp3, 3);
        final q3 = await db.qStateDao.getQ(1, fp3);
        expect(q3!.inSkipped, 0);
        expect(q3.inMistakes, 0);
        expect(q3.marked, 1);
        expect(q3.timesSkipped, 1);
        final fp2 = bank.fp(2);
        await rev.clearMistake(1, fp2, 2);
        expect((await db.qStateDao.getQ(1, fp2))!.inMistakes, 0);
        expect(await rev.counts(pdfId: 1).then((m) => m['mistakes']), 1);
        expect(revisionSources.keys.toList(), [
          'mistakes',
          'skipped',
          'marked',
          'difficult',
          'favorite',
          'notes',
        ]);
      },
    );

    test('makeConfig rejects unknown sources like Python key lookup', () async {
      final db = await env.openFresh();
      addTearDown(db.close);
      final rev = RevisionService(db);
      await expectLater(
        rev.makeConfig(1, ['bogus']),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}
