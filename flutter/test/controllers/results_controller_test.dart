import 'dart:convert';
import 'dart:io';

import 'package:exam_trainer/controllers/exam_flow_controller.dart';
import 'package:exam_trainer/controllers/results_controller.dart';
import 'package:exam_trainer/core/formatters.dart';
import 'package:exam_trainer/data/models/exam_models.dart';
import 'package:exam_trainer/pdf/pdfium_engine.dart';
import 'package:exam_trainer/pdf/question_bank.dart';
import 'package:exam_trainer/services/file_save_service.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../m5_test_utils.dart';
import '../m6_test_utils.dart';
import '../m7_test_utils.dart';

String _pdfText(String path) {
  final extraction = PdfiumEngine.extractFile(path);
  return [
    for (final page in extraction.pages)
      for (final line in page.lines) line.text,
  ].join('\n');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ResultsController Python reference parity', () {
    late M5Env env;
    late int pdfId;
    late Map<String, Object?> ref;

    setUp(() async {
      env = await M5Env.create(prefix: 'm7_ref_');
      pdfId = await seedDummyPdf(env);
      ref = readM7Json('test/fixtures/results/m7_results_reference.json');
    });

    tearDown(() async {
      await env.dispose();
    });

    test(
      'summary, counts, filters, headers and clipboard match Python',
      () async {
        final bank = syntheticBank(pdfId: pdfId, count: 6, correctIndex: 1);
        final s = referenceResultsSession(bank);
        final c = ResultsController(
          session: s,
          db: env.db,
          flow: env.state.examFlow!,
        );
        await c.load();
        final summary = (ref['summary']! as Map).cast<String, Object?>();
        expect(c.n, summary['n']);
        expect(c.correct, summary['correct']);
        expect(c.wrong, summary['wrong']);
        expect(c.unanswered, summary['unanswered']);
        expect(c.percent, summary['percent']);
        expect(c.duration, summary['duration']);
        expect(c.duration, 12.0);
        expect(c.ringText, '50%');
        expect(c.pdfName, 'Sample');
        expect(c.missing, 0);

        final counts = (ref['counts']! as Map).cast<String, Object?>();
        expect(c.countFor(ResultsFilter.all), counts['all']);
        expect(c.countFor(ResultsFilter.wrong), counts['wrong']);
        expect(c.countFor(ResultsFilter.skipped), counts['skipped']);
        expect(c.countFor(ResultsFilter.marked), counts['marked']);

        final selected = (ref['selected']! as Map).cast<String, Object?>();
        for (final f in ResultsFilter.values) {
          c.setFilter(f);
          expect(c.visibleIndices, selected[f.value], reason: f.value);
        }

        final headers = (ref['headers']! as List).cast<String>();
        for (var i = 0; i < s.ids.length; i++) {
          expect(
            AppStrings.resultsHeader(
              index: i,
              num: s.ids[i],
              status: s.status(i),
              marked: s.flags.contains(i),
            ),
            headers[i],
            reason: 'header $i',
          );
        }
        final verdicts = (ref['verdicts']! as List).cast<String>();
        for (var i = 0; i < s.ids.length; i++) {
          expect(AppStrings.resultsVerdict(s.status(i)), verdicts[i]);
        }

        expect(c.canRetry, isTrue);
        expect(c.wrongNumbersText, ref['numbers_text']);
        expect(c.summaryText, ref['results_text']);
        expect(c.summaryText, contains('Score: 3 / 6 (50.0%)'));
        expect(
          AppStrings.resultsSubtitle(
            c.pdfName,
            modeLabel(s.mode),
            review: false,
          ),
          ref['subtitle'],
        );
        expect(
          AppStrings.resultsSubtitle(
            c.pdfName,
            modeLabel(s.mode),
            review: true,
          ),
          ref['review_subtitle'],
        );
        expect(AppStrings.resultsCorrectTitle(c.correct, c.n), ref['title']);

        // Filter -> PDF report selection mapping.
        expect(ResultsFilter.all.exportWhich, 'all');
        expect(ResultsFilter.wrong.exportWhich, 'wrong');
        expect(ResultsFilter.skipped.exportWhich, 'wrong');
        expect(ResultsFilter.marked.exportWhich, 'marked');
      },
    );

    test('ring rounding and colour thresholds match Python zero-decimal format', () {
      final cases = (ref['ring_cases']! as Map).cast<String, Object?>();
      expect(cases, isNotEmpty);
      for (final entry in cases.entries) {
        final pct = double.parse(entry.key);
        final expected = (entry.value! as Map).cast<String, Object?>();
        expect(
          pyFixed(pct, 0),
          expected['text'].toString().replaceAll('%', ''),
        );
        final colorKey = pct >= 70 ? 'okb' : (pct >= 50 ? 'warn' : 'badb');
        expect(colorKey, expected['color'], reason: '$pct');
      }
      // Dart's default rounds ties away from zero; Python rounds half to even.
      expect(pyFixed(12.5, 0), '12');
      expect(pyFixed(2.5, 0), '2');
      expect(pyFixed(67.5, 0), '68');
      expect(pyFixed(50.0, 0), '50');
      expect(pyFixed(0.5, 0), '0');
      expect(pyFixed(12.25, 1), '12.2');
      expect(pyFixed(12.75, 1), '12.8');
      expect(pyFixed(35.714285714285715, 1), '35.7');
    });

    test('stored summary is used for display in review mode', () async {
      final bank = syntheticBank(pdfId: pdfId, count: 6, correctIndex: 1);
      final s = referenceResultsSession(bank);
      final summary = <String, Object?>{
        'n': 10,
        'correct': 8,
        'wrong': 1,
        'unanswered': 1,
        'percent': 80.0,
        'duration': 125.0,
      };
      final c = ResultsController(
        session: s,
        db: env.db,
        flow: env.state.examFlow!,
        examId: 42,
        summary: summary,
        review: true,
      );
      await c.load();
      expect(c.review, isTrue);
      expect(c.examId, 42);
      expect(c.n, 10);
      expect(c.correct, 8);
      expect(c.wrong, 1);
      expect(c.unanswered, 1);
      expect(c.percent, 80.0);
      expect(c.duration, 125.0);
      expect(c.ringText, '80%');
      // The question list still comes from the session (6 questions).
      expect(c.totalCount, 6);
      expect(c.countFor(ResultsFilter.all), 6);
      expect(c.countFor(ResultsFilter.wrong), 2);
      expect(c.filter, ResultsFilter.all);
    });

    test(
      'pdf name falls back to the bank name when the PDF row is missing',
      () async {
        final bank = syntheticBank(pdfId: 9999, count: 3, name: 'Bank Name');
        final s = referenceResultsSession(bank, pdfId: 9999);
        final c = ResultsController(
          session: s,
          db: env.db,
          flow: env.state.examFlow!,
        );
        await c.load();
        expect(c.pdfName, 'Bank Name');
      },
    );

    test('tools are safe when the session has no PDF id', () async {
      final bank = syntheticBank(pdfId: null, count: 3, name: 'No Pdf');
      final s = referenceResultsSession(bank, pdfId: null);
      final c = ResultsController(
        session: s,
        db: env.db,
        flow: env.state.examFlow!,
      );
      await c.load();
      expect(c.pdfName, 'No Pdf');
      expect(c.qstateFor(0), isNull);
      expect(c.isFavorite(0), isFalse);
      expect(c.isDifficult(0), isFalse);
      expect(c.noteFor(0), '');
      expect(await c.toggleField(0, 'favorite'), isFalse);
      expect(await c.toggleField(0, 'difficult'), isFalse);
      expect(await c.setNote(0, 'x'), isFalse);
      expect(await c.loadNotesForExport(), isEmpty);
    });
  });

  group('Question state tools', () {
    late M5Env env;
    late int pdfId;
    late QuestionBank bank;

    setUp(() async {
      env = await M5Env.create(prefix: 'm7_tools_');
      pdfId = await seedDummyPdf(env);
      bank = syntheticBank(pdfId: pdfId, count: 6, correctIndex: 1);
    });

    tearDown(() async {
      await env.dispose();
    });

    test('favourite and difficult toggle and persist in qstate', () async {
      final s = referenceResultsSession(bank);
      final c = ResultsController(
        session: s,
        db: env.db,
        flow: env.state.examFlow!,
      );
      await c.load();
      expect(c.isFavorite(1), isFalse);
      expect(c.isDifficult(4), isFalse);

      expect(await c.toggleField(1, 'favorite'), isTrue);
      expect(c.isFavorite(1), isTrue);
      expect(c.isFavorite(4), isFalse);
      var row = await env.db.qStateDao.getQ(pdfId, bank.fp(2));
      expect(row!.favorite, 1);
      expect(row.qnum, 2);

      expect(await c.toggleField(1, 'favorite'), isTrue);
      expect(c.isFavorite(1), isFalse);
      row = await env.db.qStateDao.getQ(pdfId, bank.fp(2));
      expect(row!.favorite, 0);

      expect(await c.toggleField(4, 'difficult'), isTrue);
      expect(c.isDifficult(4), isTrue);
      expect(c.isDifficult(1), isFalse);
      row = await env.db.qStateDao.getQ(pdfId, bank.fp(5));
      expect(row!.difficult, 1);
      expect(row.qnum, 5);
      expect(await c.toggleField(4, 'bogus'), isFalse);
    });

    test(
      'note save trims, delete clears, cancel is ignored and reload persists',
      () async {
        await env.seedQstate(
          pdfId,
          bank.fp(2),
          2,
          favorite: true,
          note: 'first',
        );
        final s = referenceResultsSession(bank);
        final c = ResultsController(
          session: s,
          db: env.db,
          flow: env.state.examFlow!,
        );
        await c.load();
        expect(c.isFavorite(1), isTrue);
        expect(c.noteFor(1), 'first');

        expect(await c.setNote(1, null), isFalse);
        expect(c.noteFor(1), 'first');
        expect(await c.setNote(1, '  spaced note  '), isTrue);
        expect(c.noteFor(1), 'spaced note');
        expect(
          (await env.db.qStateDao.getQ(pdfId, bank.fp(2)))!.note,
          'spaced note',
        );
        // The favourite flag is untouched by the note update.
        expect(c.isFavorite(1), isTrue);
        expect((await env.db.qStateDao.getQ(pdfId, bank.fp(2)))!.favorite, 1);

        expect(await c.setNote(1, ''), isTrue);
        expect(c.noteFor(1), '');
        expect((await env.db.qStateDao.getQ(pdfId, bank.fp(2)))!.note, '');
        expect(await c.setNote(99, 'x'), isFalse);

        // A fresh controller reads the persisted row back.
        await c.setNote(4, 'q5 note');
        final c2 = ResultsController(
          session: referenceResultsSession(bank),
          db: env.db,
          flow: env.state.examFlow!,
        );
        await c2.load();
        expect(c2.noteFor(4), 'q5 note');
        expect(c2.qstateFor(4)!.qnum, 5);
      },
    );
  });

  group('History review and missing questions', () {
    late M5Env env;
    late int pdfId;
    late QuestionBank bank;

    setUp(() async {
      env = await M5Env.create(prefix: 'm7_history_');
      pdfId = await seedDummyPdf(env);
      bank = syntheticBank(pdfId: pdfId, count: 6, correctIndex: 1);
    });

    tearDown(() async {
      await env.dispose();
    });

    test('fromRecord drops missing questions and reports the count', () async {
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
      final examId = await env.db.examsDao.saveExam(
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
          // Correct by fingerprint, with shuffled option order.
          {
            'pos': 0,
            'qnum': 2,
            'fp': bank.fp(2),
            'chosen': 1,
            'correct': 1,
            'flagged': 1,
            'opt_order': [3, 1, 0, 2],
          },
          // Wrong chosen option.
          {
            'pos': 1,
            'qnum': 3,
            'fp': bank.fp(3),
            'chosen': 0,
            'correct': 0,
            'flagged': 0,
            'opt_order': [0, 1, 2, 3],
          },
          // Question that vanished from the PDF (unknown fingerprint).
          {
            'pos': 2,
            'qnum': 99,
            'fp': 'gone-fingerprint',
            'chosen': 1,
            'correct': 1,
            'flagged': 0,
            'opt_order': [0, 1, 2, 3],
          },
          // Unanswered question located by qnum because the fingerprint is empty.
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
      final exam = (await env.db.examsDao.getExam(examId))!;
      final session = await env.state.sessions!.loadHistorySession(
        bank,
        examId,
      );
      expect(session.missing, 1);
      expect(session.ids, [2, 3, 5]);
      expect(session.order[0], [3, 1, 0, 2]);
      expect(session.flags, {0});
      expect(session.status(0), 'correct');
      expect(session.status(1), 'wrong');
      expect(session.status(2), 'skipped');
      final summary = {
        'n': exam.nQuestions,
        'correct': exam.correct,
        'wrong': exam.wrong,
        'unanswered': exam.unanswered,
        'percent': exam.score,
        'duration': exam.duration,
      };
      final c = ResultsController(
        session: session,
        db: env.db,
        flow: env.state.examFlow!,
        examId: examId,
        summary: summary,
        review: true,
      );
      await c.load();
      expect(c.review, isTrue);
      expect(c.missing, 1);
      expect(c.n, 4);
      expect(c.correct, 1);
      expect(c.percent, 25.0);
      expect(c.duration, 300.0);
      expect(c.totalCount, 3);
      expect(c.countFor(ResultsFilter.all), 3);
      expect(c.countFor(ResultsFilter.wrong), 1);
      expect(c.countFor(ResultsFilter.skipped), 1);
      expect(c.countFor(ResultsFilter.marked), 1);
      expect(c.questionView(0).num, 2);
      expect(c.questionView(0).options.length, 4);
      expect(c.questionView(1).options[0].correct, isFalse);
      expect(c.questionView(1).options[1].correct, isTrue);
    });

    test('empty record produces zero counts, no retry and no crash', () async {
      final config = {'pdf_id': pdfId, 'mode': 'sequential'};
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
        'config': jsonEncode(config),
      }, const []);
      final session = await env.state.sessions!.loadHistorySession(
        bank,
        examId,
      );
      expect(session.ids, isEmpty);
      final c = ResultsController(
        session: session,
        db: env.db,
        flow: env.state.examFlow!,
        examId: examId,
      );
      await c.load();
      expect(c.n, 0);
      expect(c.correct, 0);
      expect(c.percent, 0);
      expect(c.ringText, '0%');
      expect(c.canRetry, isFalse);
      expect(c.wrongNumbersText, '');
      for (final f in ResultsFilter.values) {
        c.setFilter(f);
        expect(c.visibleIndices, isEmpty);
      }
      expect(c.pdfName, 'Sample');
    });
  });

  group('Retry and snapshot guard', () {
    late M5Env env;
    late int pdfId;
    late QuestionBank bank;

    setUp(() async {
      env = await M5Env.create(prefix: 'm7_retry_');
      pdfId = await seedDummyPdf(env);
      bank = syntheticBank(pdfId: pdfId, count: 6, correctIndex: 1);
    });

    tearDown(() async {
      await env.dispose();
    });

    test(
      'retry builds a revision exam from wrong and unanswered questions',
      () async {
        final s = referenceResultsSession(bank);
        final c = ResultsController(
          session: s,
          db: env.db,
          flow: env.state.examFlow!,
        );
        await c.load();
        var guardAsked = 0;
        final result = await c.retry(
          askGuard: () async {
            guardAsked++;
            return UnfinishedExamChoice.cancel;
          },
        );
        expect(guardAsked, 0); // no snapshot -> no guard
        expect(result.action, ExamFlowAction.started);
        final retry = result.session!;
        expect(retry.config.revision, isTrue);
        expect(retry.config.source, 'retry');
        expect(retry.config.sourceLabel, 'Wrong / unanswered questions');
        expect(retry.config.pool, [2, 3, 5]);
        expect(retry.config.count, 3);
        expect(retry.config.mode, 'sequential');
        expect(retry.config.timeLimitMin, isNull);
        expect(retry.config.shuffleOptions, isFalse);
        expect(retry.config.pdfId, pdfId);
        expect(retry.ids, [2, 3, 5]);
        expect(env.state.examFlow!.currentSession, same(retry));
        // The snapshot is written because autosave is on.
        expect(await env.db.snapshotDao.loadState(), isNotNull);
      },
    );

    test(
      'retry respects the unfinished-exam guard (cancel / discard)',
      () async {
        final s = referenceResultsSession(bank);
        final c = ResultsController(
          session: s,
          db: env.db,
          flow: env.state.examFlow!,
        );
        await c.load();
        await env.db.snapshotDao.saveState({'existing': true});
        var asked = 0;
        final cancelled = await c.retry(
          askGuard: () async {
            asked++;
            return UnfinishedExamChoice.cancel;
          },
        );
        expect(asked, 1);
        expect(cancelled.action, ExamFlowAction.cancelled);
        expect(await env.db.snapshotDao.loadState(), {'existing': true});

        final started = await c.retry(
          askGuard: () async {
            asked++;
            return UnfinishedExamChoice.discard;
          },
        );
        expect(asked, 2);
        expect(started.action, ExamFlowAction.started);
        expect(started.session!.config.pool, [2, 3, 5]);
        final snap = (await env.db.snapshotDao.loadState()) as Map;
        expect((snap['ids'] as List), [2, 3, 5]);
      },
    );

    test('retryConfig mode rules match Python for dynamic modes', () {
      final s = referenceResultsSession(bank);
      s.config.mode = 'survival';
      final cfg = retryConfig(s);
      expect(cfg.mode, 'standard');
      expect(cfg.timeLimitMin, isNull);
      final timed = referenceResultsSession(bank);
      timed.config
        ..mode = 'timed'
        ..timeLimitMin = 15;
      final timedCfg = retryConfig(timed);
      expect(timedCfg.mode, 'timed');
      expect(timedCfg.timeLimitMin, 15);
      expect(timedCfg.revision, isTrue);
    });
  });

  group('PDF export from ResultsController', () {
    late M5Env env;
    late int pdfId;
    late QuestionBank bank;

    setUp(() async {
      env = await M5Env.create(prefix: 'm7_export_');
      pdfId = await seedDummyPdf(env);
      bank = syntheticBank(pdfId: pdfId, count: 6, correctIndex: 1);
    });

    tearDown(() async {
      await env.dispose();
    });

    test('exportReport maps filters, loads notes and uses the stored meta', () async {
      final s = referenceResultsSession(bank);
      final c = ResultsController(
        session: s,
        db: env.db,
        flow: env.state.examFlow!,
      );
      await c.load();
      // Notes: q2 active, q3 active with empty note, q5 active, q1 stale (ignored).
      await env.db.qStateDao.setQField(
        pdfId,
        bank.fp(2),
        2,
        'note',
        'note two',
      );
      await env.db.qStateDao.setQField(
        pdfId,
        bank.fp(1),
        1,
        'note',
        'stale note',
      );
      await env.db.execute(
        'UPDATE qstate SET stale=1 WHERE pdf_id=? AND fp=?',
        [pdfId, bank.fp(1)],
      );
      final notes = await c.loadNotesForExport();
      expect(notes, {2: 'note two'});

      final out = p.join(env.dir.path, 'results_all.pdf');
      final progress = <(double, String)>[];
      final pages = await c.exportReport(
        out,
        ResultsFilter.all,
        progress: (f, t) => progress.add((f, t)),
      );
      expect(pages, greaterThanOrEqualTo(1));
      expect(progress.first, (0.0, 'Question 1 / 6'));
      expect(progress.last, (1.0, 'Done'));
      expect(File(out).readAsBytesSync().sublist(0, 4), ascii.encode('%PDF'));
      final flat = _pdfText(out).replaceAll(RegExp(r'\s+'), '');
      expect(flat, contains('Examresults'));
      expect(flat, contains('Sample'));
      expect(flat, contains('Sequentialmode'));
      // ResultsScreen passes session.started_at as meta["finished"].
      expect(flat, contains('2026-12-2412:00'));
      expect(flat, contains('time00:12'));
      expect(flat, contains('3/6correct'));
      expect(flat, contains('(50.0%)'));
      expect(flat, contains('Correct3'));
      expect(flat, contains('Wrong2'));
      expect(flat, contains('Unanswered1'));
      expect(flat, contains('Note:notetwo'));
      expect(flat, isNot(contains('stalenote')));

      // The "Unanswered" filter is exported as the report's "wrong" selection.
      final skippedOut = p.join(env.dir.path, 'results_skipped.pdf');
      await c.exportReport(skippedOut, ResultsFilter.skipped);
      final skippedText = _pdfText(skippedOut).replaceAll(RegExp(r'\s+'), '');
      expect(skippedText, contains('Showingonlywrongandunansweredquestions.'));
      expect(skippedText, contains('Question#2'));
      expect(skippedText, contains('Question#3'));
      expect(skippedText, contains('Question#5'));
      expect(
        'Question#'.allMatches(skippedText).length,
        greaterThanOrEqualTo(3),
      );
      expect(skippedText, isNot(contains('Question#1')));

      final markedOut = p.join(env.dir.path, 'results_marked.pdf');
      await c.exportReport(markedOut, ResultsFilter.marked);
      final markedText = _pdfText(markedOut).replaceAll(RegExp(r'\s+'), '');
      expect(markedText, contains('Showingonlyquestionsmarkedforreview.'));
      expect(markedText, contains('Question#3'));
      expect(markedText, contains('Question#5'));
    });

    test(
      'export with stored summary uses the record counts in the report',
      () async {
        final s = referenceResultsSession(bank);
        final c = ResultsController(
          session: s,
          db: env.db,
          flow: env.state.examFlow!,
          summary: {
            'n': 6,
            'correct': 4,
            'wrong': 1,
            'unanswered': 1,
            'percent': 66.67,
            'duration': 65.0,
          },
        );
        await c.load();
        final out = p.join(env.dir.path, 'stored.pdf');
        await c.exportReport(out, ResultsFilter.all);
        final flat = _pdfText(out).replaceAll(RegExp(r'\s+'), '');
        expect(flat, contains('4/6correct'));
        expect(flat, contains('(66.7%)'));
        expect(flat, contains('time01:05'));
      },
    );
  });

  group('FileSaveService fallback', () {
    test('saves under the documents folder when the platform dialog is unavailable', () async {
      final env = await M5Env.create(prefix: 'm7_save_');
      addTearDown(env.dispose);
      final docs = Directory(p.join(env.dir.path, 'docs'))..createSync();
      final service = FileSaveService(documentsDirectory: () async => docs);
      final path = await service.pickSavePath(
        title: 'Export results as PDF',
        suggestedName: 'exam-results-20261224-1200.pdf',
        typeLabel: 'PDF',
        extensions: const ['pdf'],
        defaultExtension: 'pdf',
      );
      expect(path, p.join(docs.path, 'exam-results-20261224-1200.pdf'));
    });

    test('sanitizes suggested names before building fallback paths', () async {
      final env = await M5Env.create(prefix: 'm7_save_safe_');
      addTearDown(env.dispose);
      final docs = Directory(p.join(env.dir.path, 'docs'))..createSync();
      final service = FileSaveService(documentsDirectory: () async => docs);
      final path = await service.pickSavePath(
        title: 'Export results as PDF',
        suggestedName: '../../evil.pdf',
        typeLabel: 'PDF',
        extensions: const ['pdf'],
        defaultExtension: 'pdf',
      );
      expect(path, p.join(docs.path, 'evil.pdf'));
      expect(
        FileSaveService.sanitizeSuggestedName(r'..\..\evil.pdf'),
        'evil.pdf',
      );
      expect(FileSaveService.sanitizeSuggestedName('a/b:c?.pdf'), 'b_c_.pdf');
      expect(FileSaveService.sanitizeSuggestedName('   '), 'export');
      expect(FileSaveService.sanitizeSuggestedName('CON.pdf'), '_CON.pdf');
    });
  });

  test('defaultFilename matches Python export.default_filename', () {
    expect(
      defaultFilename(
        'exam-results',
        'pdf',
        now: DateTime(2026, 12, 24, 12, 0),
      ),
      'exam-results-20261224-1200.pdf',
    );
  });
}
