import 'dart:convert';
import 'dart:io';

import 'package:exam_trainer/app/routes.dart';
import 'package:exam_trainer/controllers/question_list_controller.dart';
import 'package:exam_trainer/services/export/csv_exporter.dart';
import 'package:exam_trainer/services/revision_service.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:flutter_test/flutter_test.dart';

import '../m5_test_utils.dart';
import '../m8_test_utils.dart';

/// Compares the Flutter M8 strings, queries, ordering, flags, export text and
/// history CSV with the fixture generated from the unmodified Python app
/// (`tool/m8/make_m8_reference.py`).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Map<String, dynamic> ref;

  setUpAll(() {
    ref = jsonDecode(
      File('test/fixtures/m8/m8_reference.json').readAsStringSync(),
    ) as Map<String, dynamic>;
  });

  test('revision and bookmarks constants match Python', () {
    final rev = ref['revision'] as Map<String, dynamic>;
    expect(AppStrings.revision, rev['title']);
    expect(AppStrings.revisionSubtitle, rev['sub']);
    expect(QuestionListMode.revision.sources, rev['sources']);
    expect(QuestionListMode.revision.defaults, rev['defaults']);
    expect(rev['revision'], true);
    expect(
      AppStrings.revisionEmptyMessage,
      '${rev['empty'][1]}. ${rev['empty'][2]}',
    );
    for (final entry in (rev['labels'] as Map<String, dynamic>).entries) {
      expect(revisionSources[entry.key]!.label, entry.value);
    }
    expect(AppStrings.clearMistakesButton, rev['clear_button']);
    expect(AppStrings.clearMistakesConfirm(2), rev['clear_confirm']);
    expect(AppStrings.selectFirstMessage, rev['select_first']);
    expect(AppStrings.chooseOnePdfMessage, rev['choose_pdf']);

    final bk = ref['bookmarks'] as Map<String, dynamic>;
    expect(AppStrings.bookmarksTitle, bk['title']);
    expect(AppStrings.bookmarksSubtitle, bk['sub']);
    expect(QuestionListMode.bookmarks.sources, bk['sources']);
    expect(QuestionListMode.bookmarks.defaults, bk['defaults']);
    expect(bk['revision'], false);
    expect(
      AppStrings.bookmarksEmptyMessage,
      '${bk['empty'][1]}. ${bk['empty'][2]}',
    );
    for (final entry in (bk['labels'] as Map<String, dynamic>).entries) {
      expect(revisionSources[entry.key]!.label, entry.value);
    }
    expect(AppStrings.unbookmarkButton, bk['unbookmark_button']);
    expect(AppStrings.unbookmarkConfirm(2), bk['unbookmark_confirm']);
    for (final entry in (ref['pdf_texts'] as Map<String, dynamic>).entries) {
      expect(entry.value, isA<String>());
    }
    expect(AppStrings.pdfFlagged('Alpha', 0), 'Alpha');
    expect(AppStrings.pdfFlagged('Alpha', 8), ref['pdf_texts']['Alpha']);
  });

  test('library constants and size formatting match Python', () {
    final lib = ref['library'] as Map<String, dynamic>;
    expect(AppStrings.pdfLibraryTitle, lib['title']);
    expect(AppStrings.librarySubtitle, lib['subtitle']);
    expect(AppStrings.allCategories, lib['all_categories']);
    expect(AppStrings.uncategorised, lib['uncategorised']);
    expect(AppStrings.emptyLibraryTitle, lib['empty_title']);
    expect(AppStrings.libraryEmptyMessage, lib['empty_message']);
    expect(AppStrings.addPdfs, lib['empty_add']);
    expect(AppStrings.nothingMatchesTitle, lib['nothing_title']);
    expect(AppStrings.nothingMatchesMessage, lib['nothing_message']);
    expect(AppStrings.recentlyOpened, lib['recent_title']);
    final status = lib['status'] as Map<String, dynamic>;
    expect(AppStrings.statusOk, status['ok']);
    expect(AppStrings.statusMissing, status['missing']);
    expect(AppStrings.statusModified, status['modified']);
    for (final entry in (lib['size_cases'] as Map<String, dynamic>).entries) {
      expect(
        AppStrings.fileSize(int.parse(entry.key)),
        entry.value,
        reason: 'size ${entry.key}',
      );
    }
    expect(AppStrings.removeFromLibraryTitle, lib['remove_title']);
    expect(AppStrings.removeFromLibraryMessage('Alpha'), lib['remove_message']);
    expect(AppStrings.rereadDone(40), lib['reread_done']);
    expect(AppStrings.locateFoundAgain, lib['locate_found']);
    expect(AppStrings.exportWriteError('boom'), '${lib['export_write']}boom');
    expect(
      AppStrings.exportedQuestions(40, 'bank.json'),
      lib['exported_questions'],
    );
    expect(
      AppStrings.libraryMeta(40, '1.5 MB', 'never'),
      '40 questions   ·   1.5 MB   ·   last opened: never',
    );
    final rows = lib['list_rows'] as List<dynamic>;
    expect(rows.map((r) => r['name']), ['Alpha', 'Beta']);
    expect(rows.map((r) => r['category']), [null, 'Maths']);
    expect(rows.map((r) => r['q_count']), [40, 12]);
    expect(rows.map((r) => r['size_text']), ['1.5 MB', '2 KB']);
  });

  test('history strings, headers and export strings match Python', () {
    final hist = ref['history'] as Map<String, dynamic>;
    expect(AppStrings.historyTitle, hist['title']);
    expect(AppStrings.historySubtitle, hist['sub']);
    expect(AppStrings.noExamsTitle, hist['empty_title']);
    expect(AppStrings.noExamsMessage, hist['empty_message']);
    expect(AppStrings.startAnExam, hist['empty_action']);
    expect(AppStrings.historyPdfGoneMessage, hist['pdf_gone']);
    expect(AppStrings.historyQuestionsGoneMessage, hist['questions_gone']);
    expect(AppStrings.selectExamFirst, hist['select_first']);
    expect(AppStrings.deleteExamTitle, hist['delete_title']);
    expect(AppStrings.deleteExamMessage, hist['delete_message']);
    expect(AppStrings.exportHistoryTitle, hist['export_title']);
    expect(AppStrings.exportHistoryType, hist['export_type']);
    expect(AppStrings.exportedExams(2, 'history.csv'), hist['exported']);
    expect(AppStrings.colDate, (hist['headers'] as List)[0]);
    expect(AppStrings.colTime, (hist['headers'] as List).last);
  });

  test(
    'revision and bookmarks rows match the Python database queries',
    () async {
      final env = await M5Env.create(prefix: 'm8_parity_rows_');
      addTearDown(env.dispose);
      final alpha = await env.seedPdf(name: 'Alpha');
      final bank = (await env.state.examFlow!.openBank(alpha.id)).bank;
      await env.seedQstate(
        alpha.id,
        bank.fp(1),
        1,
        mistakes: true,
        favorite: true,
        note: 'First note\nwith two lines and a very long tail that gets cut at sixty characters',
      );
      await env.seedQstate(
        alpha.id,
        bank.fp(2),
        2,
        skipped: true,
        marked: true,
        difficult: true,
      );
      await env.seedQstate(
        alpha.id,
        bank.fp(3),
        3,
        mistakes: true,
        favorite: true,
      );
      await env.db.execute(
        'UPDATE qstate SET times_wrong=4, times_correct=1 WHERE pdf_id=? AND fp=?',
        [alpha.id, bank.fp(3)],
      );
      await env.db.execute(
        'UPDATE qstate SET times_wrong=1, times_correct=2 WHERE pdf_id=? AND fp=?',
        [alpha.id, bank.fp(1)],
      );
      await env.db.execute(
        'UPDATE qstate SET times_wrong=1, times_correct=0 WHERE pdf_id=? AND fp=?',
        [alpha.id, bank.fp(2)],
      );

      final rev = ref['revision'] as Map<String, dynamic>;
      final controller = QuestionListController(
        db: env.db,
        flow: env.state.examFlow!,
        mode: QuestionListMode.revision,
        pdfId: alpha.id,
      );
      addTearDown(controller.dispose);
      await controller.init();

      void compareRows(List<dynamic> expected) {
        expect(controller.rows.length, expected.length);
        for (var i = 0; i < expected.length; i++) {
          final e = expected[i] as Map<String, dynamic>;
          final r = controller.rows[i];
          expect(r.pdfName, e['pdf_name']);
          expect(r.qnum, e['qnum']);
          expect(QuestionListController.flags(r), e['flags']);
          expect(r.timesWrong, e['times_wrong']);
          expect(r.timesCorrect, e['times_correct']);
          expect(QuestionListController.notePreview(r), e['note_preview']);
        }
      }

      compareRows(rev['rows_most_missed'] as List<dynamic>);
      await controller.setMostMissed(false);
      compareRows(rev['rows_plain'] as List<dynamic>);

      final bk = QuestionListController(
        db: env.db,
        flow: env.state.examFlow!,
        mode: QuestionListMode.bookmarks,
        pdfId: alpha.id,
      );
      addTearDown(bk.dispose);
      await bk.init();
      final expectedBk = ref['bookmarks']['rows_alpha'] as List<dynamic>;
      expect(bk.rows.length, expectedBk.length);
      for (var i = 0; i < expectedBk.length; i++) {
        final e = expectedBk[i] as Map<String, dynamic>;
        final r = bk.rows[i];
        expect(r.qnum, e['qnum']);
        expect(QuestionListController.flags(r), e['flags']);
        expect(QuestionListController.notePreview(r), e['note_preview']);
      }
    },
  );

  testWidgets('history rows and CSV export match the Python fixture', (
    tester,
  ) async {
    final env = await M5Env.create(prefix: 'm8_parity_hist_');
    addTearDown(env.dispose);
    final alpha = await env.seedPdf(name: 'Alpha');
    final beta = await env.seedPdfCopy(
      fixture: 'azerbaijani.pdf',
      fileName: 'beta.pdf',
      name: 'Beta',
    );
    await env.db.examsDao.saveExam({
      'pdf_id': alpha.id,
      'pdf_name': 'Alpha',
      'mode': 'standard',
      'kind': 'exam',
      'source': 'pool',
      'started_at': '2026-12-24T10:00:00',
      'finished_at': '2026-12-24T10:02:05',
      'n_questions': 10,
      'correct': 8,
      'wrong': 1,
      'unanswered': 1,
      'score': 80.0,
      'duration': 125.0,
      'config': '{}',
    }, const []);
    await env.db.examsDao.saveExam({
      'pdf_id': beta.id,
      'pdf_name': 'Beta',
      'mode': 'survival',
      'kind': 'revision',
      'source': 'mistakes',
      'started_at': '2026-12-23T09:00:00',
      'finished_at': '2026-12-23T09:04:30',
      'n_questions': 4,
      'correct': 3,
      'wrong': 1,
      'unanswered': 0,
      'score': 75.4,
      'duration': 270.0,
      'config': '{}',
    }, const []);
    final exams = await env.db.examsDao.listExams();
    final out = '${env.dir.path}/history.csv';
    await tester.runAsync(() async {
      await CsvExporter.exportHistoryCsv(out, exams);
      final actual = utf8.decode(File(out).readAsBytesSync().skip(3).toList());
      expect(actual, ref['history']['csv']);
    });

    // Date, PDF, mode, counts, score and time displayed in the UI match Python rows.
    await pumpM8(tester, env, route: AppRoutes.history, settle: false);
    final hist = ref['history'] as Map<String, dynamic>;
    await waitForM8(
      tester,
      () => find
          .text((hist['rows'] as List)[0][0] as String)
          .evaluate()
          .isNotEmpty,
      reason: 'history rows',
    );
    for (final row in hist['rows'] as List<dynamic>) {
      final r = row as List<dynamic>;
      expect(find.text(r[0] as String), findsOneWidget);
      expect(find.text(r[1] as String), findsWidgets);
      expect(find.text(r[2] as String), findsOneWidget);
      expect(find.text(r[7] as String), findsOneWidget);
      expect(find.text(r[8] as String), findsOneWidget);
      for (var i = 3; i <= 6; i++) {
        expect(find.text('${r[i]}'), findsWidgets);
      }
    }
  });
}
