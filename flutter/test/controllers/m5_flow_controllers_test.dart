import 'dart:convert';
import 'dart:io';

import 'package:exam_trainer/controllers/exam_flow_controller.dart';
import 'package:exam_trainer/controllers/home_controller.dart';
import 'package:exam_trainer/controllers/setup_controller.dart';
import 'package:exam_trainer/data/models/exam_models.dart';
import 'package:exam_trainer/pdf/question_bank.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../m5_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HomeController', () {
    late M5Env env;
    setUp(() async => env = await M5Env.create(prefix: 'm5_homec_'));
    tearDown(() async => env.dispose());

    test('empty library is first-time with zero stats', () async {
      final controller = HomeController(
        db: env.db,
        stats: env.state.stats,
        revision: env.state.revision,
      );
      addTearDown(controller.dispose);
      await controller.load();
      final data = controller.data!;
      expect(controller.loading, isFalse);
      expect(controller.error, isNull);
      expect(data.firstTime, isTrue);
      expect(data.pdfs, isEmpty);
      expect(data.unfinished, isNull);
      expect(data.recent, isEmpty);
      expect(data.lastExam, isNull);
      expect(data.exams, 0);
      expect(data.accuracy, isNull);
      expect(data.mistakes, 0);
      expect(data.skipped, 0);
    });

    test('populated library exposes overview, revision counts, recent PDFs and last exam', () async {
      final pdf = await env.seedPdf(name: 'Algebra', categoryName: 'Math');
      await env.seedQstate(pdf.id, 'fp-1', 1, mistakes: true);
      await env.seedQstate(pdf.id, 'fp-2', 2, mistakes: true, skipped: true);
      await env.seedQstate(pdf.id, 'fp-3', 3, skipped: true);
      await env.seedExam(
        pdfId: pdf.id,
        pdfName: 'Algebra',
        finishedAt: '2026-12-24T10:30:00',
        n: 10,
        correct: 8,
        wrong: 1,
        unanswered: 1,
        score: 80,
        duration: 125,
      );
      await env.seedExam(
        pdfId: pdf.id,
        pdfName: 'Algebra',
        finishedAt: '2026-12-23T09:00:00',
        n: 10,
        correct: 5,
        wrong: 5,
        unanswered: 0,
        score: 50,
        duration: 60,
      );

      final controller = HomeController(
        db: env.db,
        stats: env.state.stats,
        revision: env.state.revision,
      );
      addTearDown(controller.dispose);
      await controller.load();
      final data = controller.data!;
      expect(data.firstTime, isFalse);
      expect(data.pdfs.map((e) => e.name), ['Algebra']);
      expect(data.pdfs.single.category, 'Math');
      expect(data.exams, 2);
      // 13 correct out of 19 answered (wrong counts, unanswered does not).
      expect(data.accuracy, closeTo(13 / 19 * 100, 0.0001));
      expect(data.time, 185);
      expect(data.mistakes, 2);
      expect(data.skipped, 2);
      // No last_opened values -> first five PDFs are used.
      expect(data.recent.map((e) => e.id), [pdf.id]);
      expect(data.lastExam, isNotNull);
      expect(data.lastExam!.finishedAt, '2026-12-24T10:30:00');
      expect(data.lastExam!.score, 80);
    });

    test('recent PDFs prefer last_opened order and cap at five', () async {
      final ids = <int>[];
      for (var i = 0; i < 7; i++) {
        final id = await env.db.pdfDao.addPdf(
          path: p.join(env.dir.path, 'fake_$i.pdf'),
          name: 'PDF ${String.fromCharCode(65 + i)}',
          sha256: 'sha-$i',
          size: 10,
          mtime: 1,
          qCount: 40,
        );
        ids.add(id);
      }
      for (var i = 0; i < ids.length; i++) {
        await env.db.pdfDao.updatePdf(
          ids[i],
          lastOpened: '2026-12-2${i}T10:00:00',
        );
      }
      final controller = HomeController(
        db: env.db,
        stats: env.state.stats,
        revision: env.state.revision,
      );
      addTearDown(controller.dispose);
      await controller.load();
      expect(controller.data!.recent.length, 5);
      expect(controller.data!.recent.first.name, 'PDF G');
    });

    test('unfinished snapshot summary counts answers and leaves snapshot untouched', () async {
      final pdf = await env.seedPdf();
      final state = {
        'pdf_id': pdf.id,
        'config': {'mode': 'practice'},
        'ids': [1, 2, 3, 4],
        'order': [
          [0, 1, 2, 3],
          [0, 1, 2, 3],
          [0, 1, 2, 3],
          [0, 1, 2, 3],
        ],
        'ans': [0, null, 2, null],
        'flags': <int>[],
        'remaining': <int>[],
        'elapsed': 12.5,
        'started_at': '2026-12-24T10:00:00',
        'cur': 2,
      };
      await env.db.snapshotDao.saveState(state);
      final before = jsonEncode(await env.db.snapshotDao.loadState());

      final controller = HomeController(
        db: env.db,
        stats: env.state.stats,
        revision: env.state.revision,
      );
      addTearDown(controller.dispose);
      await controller.load();
      final summary = controller.data!.unfinished!;
      expect(summary.mode, 'practice');
      expect(summary.answered, 2);
      expect(summary.total, 4);
      expect(controller.data!.snapshot, isNotNull);
      expect(jsonEncode(await env.db.snapshotDao.loadState()), before);
    });

    test('no database yields the first-time empty state', () async {
      final controller = HomeController();
      addTearDown(controller.dispose);
      await controller.load();
      expect(controller.error, isNull);
      expect(controller.data!.firstTime, isTrue);
      expect(controller.data!.pdfs, isEmpty);
    });
  });

  group('SetupController validation, config and settings', () {
    late M5Env env;
    setUp(() async => env = await M5Env.create(prefix: 'm5_setupc_'));
    tearDown(() async => env.dispose());

    SetupController make({int? pdfId, String? mode, SetupPreset? preset}) {
      final c = SetupController(
        db: env.db,
        flow: env.state.examFlow!,
        settings: env.settings,
        pdfId: pdfId,
        mode: mode,
        preset: preset,
      );
      addTearDown(c.dispose);
      return c;
    }

    test(
      'defaults load from settings and the bank status matches Python',
      () async {
        final pdf = await env.seedPdf(name: 'Algebra', categoryName: 'Math');
        await env.settings.set('default_mode', 'practice');
        await env.settings.set('default_count', 5);
        await env.settings.set('default_shuffle', true);
        await env.settings.set('last_range', '1-10');
        await env.settings.set('last_pdf_id', pdf.id);
        final c = make();
        await c.init();
        expect(c.pdfs.length, 1);
        expect(c.selectedPdf?.id, pdf.id);
        expect(c.mode, 'practice');
        expect(c.rangeController.text, '1-10');
        expect(c.countController.text, '5');
        expect(c.shuffle, isTrue);
        expect(c.bank, isNotNull);
        expect(c.loadingBank, isFalse);
        expect(c.loadError, isFalse);
        expect(c.loadStatus, '✔  40 questions  (#1 – #40)');
        expect(c.pool.length, 10);
        expect(c.poolFeedback, 'Pool: 10 questions');
        expect(
          SetupController.pdfLabel(c.selectedPdf!),
          'Algebra   (40 questions)   [Math]',
        );
      },
    );

    test('explicit pdfId overrides last_pdf_id', () async {
      final first = await env.seedPdf(name: 'Alpha');
      final second = await env.seedPdf(
        fixture: 'azerbaijani.pdf',
        name: 'Beta',
      );
      await env.settings.set('last_pdf_id', first.id);
      final c = make(pdfId: second.id, mode: 'timed');
      await c.init();
      expect(c.selectedPdf?.id, second.id);
      expect(c.mode, 'timed');
    });

    test('range feedback shows the pool count and unknown tokens', () async {
      await env.seedPdf();
      final c = make();
      await c.init();
      c.rangeController.text = '1, 999, 1000-1001';
      expect(c.pool, [1]);
      expect(c.badTokens, containsAll(['999', '1000-1001']));
      expect(
        c.poolFeedback,
        'Pool: 1 question      (not understood / not in file: 999, 1000-1001)',
      );
      expect(c.poolError, isTrue);
      c.rangeController.text = '  ';
      expect(c.pool.length, 40);
      expect(c.poolFeedback, 'Pool: 40 questions');
      expect(c.poolError, isFalse);
    });

    test(
      'empty pool and invalid counts give the exact Python warnings',
      () async {
        await env.seedPdf();
        final c = make();
        await c.init();
        c.rangeController.text = '999';
        expect(
          c.validateForStart().warningMessage,
          'The question pool is empty - check the question numbers.',
        );

        c.rangeController.text = '';
        for (final value in ['abc', '0', '-3', '']) {
          c.countController.text = value;
          expect(
            c.validateForStart().warningMessage,
            'Please type a whole number (1 or more) for the number of '
            'questions.',
            reason: 'count "$value"',
          );
        }
      },
    );

    test(
      'count larger than the pool is capped with the info message',
      () async {
        await env.seedPdf();
        final c = make();
        await c.init();
        c.rangeController.text = '5-6';
        c.countController.text = '30';
        final check = c.validateForStart();
        expect(check.ready, isTrue);
        expect(
          check.infoMessage,
          'Only 2 questions in the pool - using all of them.',
        );
        expect(check.plan!.config.count, 2);
        expect(check.plan!.config.pool, [5, 6]);
      },
    );

    test('useAll fills the count with the pool size', () async {
      await env.seedPdf();
      final c = make();
      await c.init();
      c.rangeController.text = '3-7';
      expect(c.pool.length, 5);
      c.useAll();
      expect(c.countController.text, '5');
    });

    test(
      'timed mode accepts decimal comma and rejects invalid minutes',
      () async {
        await env.seedPdf();
        final c = make(mode: 'timed');
        await c.init();
        c.countController.text = '2';
        for (final value in ['0', '-1', 'abc', '']) {
          c.minutesController.text = value;
          expect(
            c.validateForStart().warningMessage,
            'Please type the time limit in minutes (a number above 0).',
            reason: 'minutes "$value"',
          );
        }
        c.minutesController.text = '12,5';
        final check = c.validateForStart();
        expect(check.ready, isTrue);
        expect(check.plan!.config.timeLimitMin, 12.5);
        expect(check.plan!.config.mode, 'timed');
      },
    );

    test(
      'survival mode validates lives 1..10 and uses the maximum label',
      () async {
        await env.seedPdf();
        final c = make(mode: 'survival');
        await c.init();
        expect(c.bank, isNotNull);
        for (final value in ['0', '11', '-1', 'abc', '']) {
          c.livesController.text = value;
          expect(
            c.validateForStart().warningMessage,
            'Lives must be a whole number between 1 and 10.',
            reason: 'lives "$value"',
          );
        }
        c.livesController.text = '3';
        final check = c.validateForStart();
        expect(check.ready, isTrue);
        expect(check.plan!.config.lives, 3);
        expect(check.plan!.config.mode, 'survival');
      },
    );

    test('endless mode ignores the count field and builds count 0', () async {
      await env.seedPdf();
      final c = make(mode: 'endless');
      await c.init();
      c.countController.text = 'abc';
      final check = c.validateForStart();
      expect(check.ready, isTrue);
      expect(check.warningMessage, isNull);
      expect(check.plan!.config.mode, 'endless');
      expect(check.plan!.config.count, 0);
    });

    test(
      'normal mode builds every ExamConfig field and saves settings',
      () async {
        final pdf = await env.seedPdf();
        await env.settings.set('last_range', 'old');
        final c = make(mode: 'standard');
        await c.init();
        c.rangeController.text = ' 1, 5-8 ';
        c.countController.text = '3';
        c.setShuffle(true);
        final check = c.validateForStart();
        expect(check.ready, isTrue);
        final plan = check.plan!;
        expect(plan.config.pdfId, pdf.id);
        expect(plan.config.mode, 'standard');
        expect(plan.config.pool, [1, 5, 6, 7, 8]);
        expect(plan.config.count, 3);
        expect(plan.config.shuffleOptions, isTrue);
        expect(plan.config.timeLimitMin, isNull);
        expect(plan.config.lives, 1);
        expect(plan.config.revision, isFalse);
        expect(plan.config.source, 'pool');
        expect(plan.config.sourceLabel, '');

        await c.persistSettings(plan);
        expect(env.settings.get('last_pdf_id'), pdf.id);
        expect(env.settings.get('default_mode'), 'standard');
        expect(env.settings.get('default_shuffle'), isTrue);
        expect(env.settings.get('default_count'), 3);
        expect(env.settings.get('last_range'), '1, 5-8');
      },
    );

    test(
      'endless does not overwrite default_count; preset keeps last_range',
      () async {
        final pdf = await env.seedPdf();
        await env.settings.set('default_count', 30);
        await env.settings.set('last_range', 'keep-me');
        final c = make(
          mode: 'endless',
          preset: const SetupPreset(
            pool: [1, 999, 3],
            source: 'mistakes',
            sourceLabel: 'Active mistakes',
            revision: true,
          ),
        );
        await c.init();
        expect(c.poolFromPreset, isTrue);
        expect(c.pool, [1, 3]);
        expect(c.presetPoolLabel, 'Active mistakes  -  2 questions');
        expect(c.poolFeedback, '');
        expect(c.bank, isNotNull);
        // Range changes must not affect a preset pool.
        c.rangeController.text = '7';
        expect(c.pool, [1, 3]);

        final check = c.validateForStart();
        expect(check.ready, isTrue);
        final config = check.plan!.config;
        expect(config.pdfId, pdf.id);
        expect(config.mode, 'endless');
        expect(config.count, 0);
        expect(config.revision, isTrue);
        expect(config.source, 'mistakes');
        expect(config.sourceLabel, 'Active mistakes');
        expect(config.pool, [1, 3]);

        await c.persistSettings(check.plan!);
        expect(env.settings.get('default_mode'), 'endless');
        expect(env.settings.get('default_count'), 30);
        expect(env.settings.get('last_range'), 'keep-me');
      },
    );

    test(
      'moves pool label fallback for an empty preset source label',
      () async {
        await env.seedPdf();
        final c = make(preset: const SetupPreset(pool: [2, 4, 6]));
        await c.init();
        expect(c.presetPoolLabel, 'Selected questions  -  3 questions');
        expect(c.mode, 'standard');
      },
    );

    test('changed PDF shows the exact info title/message', () async {
      final copy = File(p.join(env.dir.path, 'algebra.pdf'))
        ..writeAsBytesSync(
          File(M5Env.fixturePath('sample_40.pdf')).readAsBytesSync(),
        );
      await env.seedPdf(sourcePath: copy.path, name: 'Algebra');
      // Replace the file contents and bump its modification time.
      copy.writeAsBytesSync(
        File(M5Env.fixturePath('azerbaijani.pdf')).readAsBytesSync(),
      );
      copy.setLastModifiedSync(DateTime.now().add(const Duration(seconds: 5)));
      final notices = <(String, String)>[];
      final c = make();
      await c.init(
        onNotice: (title, message) async => notices.add((title, message)),
      );
      expect(notices.length, 1);
      expect(notices.single.$1, '"Algebra" has changed');
      expect(
        notices.single.$2,
        contains('This PDF has changed since you last used it'),
      );
      expect(c.bank, isNotNull);
      expect(c.loadStatus, startsWith('✔  4 questions'));
    });

    test(
      'unreadable PDF reports Cannot open and exposes the error state',
      () async {
        final copy = File(p.join(env.dir.path, 'broken.pdf'))
          ..writeAsBytesSync(
            File(M5Env.fixturePath('sample_40.pdf')).readAsBytesSync(),
          );
        await env.seedPdf(sourcePath: copy.path, name: 'Algebra');
        copy.deleteSync();
        final errors = <(String, String)>[];
        final c = make();
        await c.init(onError: (title, message) => errors.add((title, message)));
        expect(errors.length, 1);
        expect(errors.single.$1, 'Cannot open "Algebra"');
        expect(errors.single.$2, isNotEmpty);
        expect(c.bank, isNull);
        expect(c.loadError, isTrue);
        expect(c.loadStatus, '');
        expect(c.lastErrorTitle, 'Cannot open "Algebra"');
      },
    );

    test(
      'selectMode ignores unknown modes and keeps controller state',
      () async {
        await env.seedPdf();
        final c = make();
        await c.init();
        c.rangeController.text = '1-5';
        c.selectMode('timed');
        expect(c.mode, 'timed');
        expect(c.rangeController.text, '1-5');
        c.selectMode('nope');
        expect(c.mode, 'timed');
      },
    );
  });

  group('ExamFlowController guard and resume', () {
    late M5Env env;
    setUp(() async => env = await M5Env.create(prefix: 'm5_flow_'));
    tearDown(() async => env.dispose());

    Future<({int pdfId, QuestionBank bank})> sampleBank() async {
      final pdf = await env.seedPdf(name: 'Algebra');
      final opened = await env.state.examFlow!.openBank(pdf.id);
      return (pdfId: pdf.id, bank: opened.bank);
    }

    test('no snapshot: starts, saves snapshot when autosave is on, marks flagged questions', () async {
      final sample = await sampleBank();
      await env.seedQstate(sample.pdfId, 'marked-fp', 2, marked: true);
      final cfg = ExamConfig(
        pdfId: sample.pdfId,
        mode: 'sequential',
        pool: [1, 2, 3, 4],
        count: 4,
      );
      var asked = 0;
      final result = await env.state.examFlow!.startFromSetup(
        sample.bank,
        cfg,
        askGuard: () async {
          asked++;
          return UnfinishedExamChoice.cancel;
        },
      );
      expect(asked, 0);
      expect(result.action, ExamFlowAction.started);
      expect(env.state.currentSession, same(result.session));
      final session = result.session!;
      expect(session.ids, [1, 2, 3, 4]);
      expect(session.flags, {1});
      final snapshot = await env.db.snapshotDao.loadState();
      expect(isSnapshotPresent(snapshot), isTrue);
      expect((snapshot as Map)['pdf_id'], sample.pdfId);
    });

    test('autosave off: a new exam leaves no snapshot behind', () async {
      await env.settings.set('autosave_sessions', false);
      final sample = await sampleBank();
      final cfg = ExamConfig(
        pdfId: sample.pdfId,
        mode: 'standard',
        pool: [1, 2, 3],
        count: 2,
      );
      final result = await env.state.examFlow!.startFromSetup(
        sample.bank,
        cfg,
        askGuard: () async => UnfinishedExamChoice.cancel,
      );
      expect(result.action, ExamFlowAction.started);
      expect(result.session!.ids.length, 2);
      expect(await env.db.snapshotDao.loadState(), isNull);
    });

    test('guard Cancel keeps the snapshot and does not start', () async {
      final sample = await sampleBank();
      final old = await env.seedSnapshot(sample.pdfId);
      final before = await env.db.snapshotDao.loadState();
      var asked = 0;
      final result = await env.state.examFlow!.startFromSetup(
        sample.bank,
        ExamConfig(
          pdfId: sample.pdfId,
          mode: 'standard',
          pool: [1, 2],
          count: 2,
        ),
        askGuard: () async {
          asked++;
          return UnfinishedExamChoice.cancel;
        },
      );
      expect(asked, 1);
      expect(result.action, ExamFlowAction.cancelled);
      expect(env.state.currentSession, isNull);
      expect(await env.db.snapshotDao.loadState(), before);
      expect(old.ids, [1, 2, 3, 4]);
    });

    test('guard Resume restores the saved exam even when autosave is off; snapshot kept', () async {
      await env.settings.set('autosave_sessions', false);
      final sample = await sampleBank();
      final old = await env.seedSnapshot(
        sample.pdfId,
        mode: 'sequential',
        count: 4,
        answerIndex: 0,
        optionIndex: 1,
      );
      final before = jsonEncode(await env.db.snapshotDao.loadState());
      var asked = 0;
      final result = await env.state.examFlow!.startFromSetup(
        sample.bank,
        ExamConfig(
          pdfId: sample.pdfId,
          mode: 'standard',
          pool: [1, 2],
          count: 2,
        ),
        askGuard: () async {
          asked++;
          return UnfinishedExamChoice.resume;
        },
      );
      expect(asked, 1);
      expect(result.action, ExamFlowAction.resumed);
      expect(result.session!.ids, old.ids);
      expect(result.session!.ans[0], 1);
      expect(env.state.currentSession, same(result.session));
      expect(jsonEncode(await env.db.snapshotDao.loadState()), before);
    });

    test(
      'guard Discard with autosave off clears the snapshot and starts new',
      () async {
        await env.settings.set('autosave_sessions', false);
        final sample = await sampleBank();
        await env.seedSnapshot(sample.pdfId);
        var asked = 0;
        final result = await env.state.examFlow!.startFromSetup(
          sample.bank,
          ExamConfig(
            pdfId: sample.pdfId,
            mode: 'standard',
            pool: [1, 2],
            count: 2,
          ),
          askGuard: () async {
            asked++;
            return UnfinishedExamChoice.discard;
          },
        );
        expect(asked, 1);
        expect(result.action, ExamFlowAction.started);
        expect(result.session!.config.mode, 'standard');
        expect(await env.db.snapshotDao.loadState(), isNull);
      },
    );

    test('guard Discard with autosave on replaces the snapshot after the explicit choice', () async {
      final sample = await sampleBank();
      final old = await env.seedSnapshot(sample.pdfId);
      final oldBefore = jsonEncode(await env.db.snapshotDao.loadState());
      final result = await env.state.examFlow!.startFromSetup(
        sample.bank,
        ExamConfig(
          pdfId: sample.pdfId,
          mode: 'standard',
          pool: [5, 6],
          count: 2,
        ),
        askGuard: () async => UnfinishedExamChoice.discard,
      );
      expect(result.action, ExamFlowAction.started);
      final restored = await env.state.examFlow!.resumeInterrupted();
      expect(restored.action, ExamFlowAction.resumed);
      expect(restored.session!.config.mode, 'standard');
      expect(restored.session!.ids.toSet(), {5, 6});
      expect(jsonEncode(old.toState()), isNot(oldBefore));
    });

    test('empty pool start returns the New exam warning', () async {
      final sample = await sampleBank();
      final result = await env.state.examFlow!.startFromSetup(
        sample.bank,
        ExamConfig(pdfId: sample.pdfId, mode: 'standard', pool: [], count: 1),
        askGuard: () async => UnfinishedExamChoice.cancel,
      );
      expect(result.action, ExamFlowAction.failed);
      expect(result.errorTitle, 'New exam');
      expect(result.errorMessage, 'The question pool is empty.');
    });

    test('fullscreen_exams toggles fullscreen when starting', () async {
      await env.settings.set('fullscreen_exams', true);
      final sample = await sampleBank();
      expect(env.state.fullscreen, isFalse);
      final result = await env.state.examFlow!.startFromSetup(
        sample.bank,
        ExamConfig(
          pdfId: sample.pdfId,
          mode: 'standard',
          pool: [1, 2],
          count: 2,
        ),
        askGuard: () async => UnfinishedExamChoice.cancel,
      );
      expect(result.action, ExamFlowAction.started);
      expect(env.state.fullscreen, isTrue);
    });

    test('resume with no snapshot is a no-op', () async {
      final result = await env.state.examFlow!.resumeInterrupted();
      expect(result.action, ExamFlowAction.none);
    });

    test(
      'resume missing PDF clears the snapshot and reports the toast',
      () async {
        await env.db.snapshotDao.saveState({
          'pdf_id': 99999,
          'config': {'mode': 'standard'},
          'ids': [1],
          'order': [
            [0, 1],
          ],
          'ans': [null],
          'flags': <int>[],
          'remaining': <int>[],
          'elapsed': 0,
        });
        final result = await env.state.examFlow!.resumeInterrupted();
        expect(result.action, ExamFlowAction.failed);
        expect(
          result.toast,
          'The interrupted exam belonged to a PDF that is no longer in the '
          'library.',
        );
        expect(result.toastIsError, isTrue);
        expect(await env.db.snapshotDao.loadState(), isNull);
      },
    );

    test(
      'resume invalid snapshot clears it and shows the Resume exam warning',
      () async {
        final sample = await sampleBank();
        await env.db.snapshotDao.saveState({
          'pdf_id': sample.pdfId,
          'config': {'mode': 'standard', 'pdf_id': sample.pdfId},
          'ids': [999999],
          'order': [
            [0, 1],
          ],
          'ans': [null],
          'flags': <int>[],
          'remaining': <int>[],
          'elapsed': 0,
        });
        final result = await env.state.examFlow!.resumeInterrupted();
        expect(result.action, ExamFlowAction.failed);
        expect(result.errorTitle, 'Resume exam');
        expect(
          result.errorMessage,
          startsWith('The interrupted exam could not be restored:\n\n'),
        );
        expect(result.errorMessage, contains('None of the questions'));
        expect(await env.db.snapshotDao.loadState(), isNull);
        expect(env.state.currentSession, isNull);
      },
    );

    test(
      'resume unreadable PDF keeps the snapshot and reports Cannot open',
      () async {
        final copy = File(p.join(env.dir.path, 'moved.pdf'))
          ..writeAsBytesSync(
            File(M5Env.fixturePath('sample_40.pdf')).readAsBytesSync(),
          );
        final pdf = await env.seedPdf(sourcePath: copy.path, name: 'Algebra');
        await env.seedSnapshot(pdf.id);
        env.library.forget(pdf.id);
        copy.deleteSync();
        final before = await env.db.snapshotDao.loadState();
        final result = await env.state.examFlow!.resumeInterrupted();
        expect(result.action, ExamFlowAction.failed);
        expect(result.errorTitle, 'Cannot open "Algebra"');
        expect(result.errorMessage, isNotEmpty);
        expect(await env.db.snapshotDao.loadState(), before);
      },
    );

    test('valid resume restores ids, answers and currentSession', () async {
      final sample = await sampleBank();
      final old = await env.seedSnapshot(
        sample.pdfId,
        mode: 'sequential',
        count: 3,
        answerIndex: 1,
        optionIndex: 2,
      );
      final result = await env.state.examFlow!.resumeInterrupted();
      expect(result.action, ExamFlowAction.resumed);
      expect(result.session!.ids, old.ids);
      expect(result.session!.ans[1], 2);
      expect(env.state.currentSession, same(result.session));
      expect(isSnapshotPresent(await env.db.snapshotDao.loadState()), isTrue);
    });

    test('SetupArgs parses route maps and presets', () {
      final args = SetupArgs.fromObject({
        'pdf_id': 7,
        'mode': 'practice',
        'preset': {
          'pool': [1, 'x', 3],
          'source': 'mistakes',
          'source_label': 'Active mistakes',
          'revision': true,
        },
      });
      expect(args.pdfId, 7);
      expect(args.mode, 'practice');
      expect(args.preset!.pool, [1, 3]);
      expect(args.preset!.source, 'mistakes');
      expect(args.preset!.sourceLabel, 'Active mistakes');
      expect(args.preset!.revision, isTrue);
      expect(SetupArgs.fromObject(null).pdfId, isNull);
    });
  });
}
