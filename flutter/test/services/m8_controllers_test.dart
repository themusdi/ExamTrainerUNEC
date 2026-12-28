import 'dart:io';

import 'package:exam_trainer/controllers/exam_flow_controller.dart';
import 'package:exam_trainer/controllers/history_controller.dart';
import 'package:exam_trainer/controllers/library_controller.dart';
import 'package:exam_trainer/controllers/question_list_controller.dart';
import 'package:exam_trainer/core/result.dart';
import 'package:exam_trainer/data/database.dart';
import 'package:exam_trainer/pdf/question_bank.dart';
import 'package:exam_trainer/services/library_service.dart';
import 'package:exam_trainer/services/session_service.dart';
import 'package:exam_trainer/services/settings_service.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../m5_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LibraryController', () {
    late M5Env env;
    setUp(() async => env = await M5Env.create(prefix: 'm8_lib_ctrl_'));
    tearDown(() async => env.dispose());

    LibraryController controller() => LibraryController(
      db: env.db,
      library: env.library,
      imports: env.state.importService!,
      filePicker: env.picker,
    );

    test('empty library reports no rows and no stored PDFs', () async {
      final c = controller();
      addTearDown(c.dispose);
      await c.load();
      expect(c.loading, isFalse);
      expect(c.rows, isEmpty);
      expect(c.hasAny, isFalse);
      expect(c.categories, isEmpty);
      expect(c.showsRecent, isFalse);
    });

    test(
      'category filter, uncategorised filter and search behave like Python',
      () async {
        final maths = await env.seedPdf(categoryName: 'Maths');
        final uncat = await env.seedPdfCopy(
          fixture: 'azerbaijani.pdf',
          fileName: 'second.pdf',
          name: 'Algebra',
        );
        final c = controller();
        addTearDown(c.dispose);
        await c.load();
        expect(c.rows.map((r) => r.name), ['Algebra', 'sample_40']);
        expect(c.hasAny, isTrue);

        await c.setCategoryFilter(maths.categoryId!);
        expect(c.rows.map((r) => r.id), [maths.id]);
        expect(c.showsRecent, isFalse);

        await c.setCategoryFilter(0);
        expect(c.rows.map((r) => r.id), [uncat.id]);

        await c.setCategoryFilter(null);
        // Search is case-insensitive LIKE; setSearchNow runs the settled query.
        await c.setSearchNow('samp');
        expect(c.rows.map((r) => r.name), ['sample_40']);
        await c.setSearchNow('ALGE');
        expect(c.rows.map((r) => r.name), ['Algebra']);
        await c.setSearchNow('zzz-no-match');
        expect(c.rows, isEmpty);
        expect(c.hasAny, isTrue);
      },
    );

    test('search debounce waits 250 ms before re-querying', () async {
      await env.seedPdf();
      final c = controller();
      addTearDown(c.dispose);
      await c.load();
      expect(c.rows.length, 1);
      c.setSearch('zzz');
      // Immediately after typing, rows stay until the timer fires.
      expect(c.rows.length, 1);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(c.rows, isEmpty);
    });

    test(
      'rename trims, clips at 120 chars and invalidates the bank cache',
      () async {
        final pdf = await env.seedPdf();
        final opened = await env.state.examFlow!.openBank(pdf.id);
        expect(env.library.openBankCount, 1);
        final c = controller();
        addTearDown(c.dispose);
        await c.load();
        await c.rename(pdf, '  New Name  ');
        expect((await env.db.pdfDao.getPdf(pdf.id))!.name, 'New Name');
        expect(env.library.openBankCount, 0);
        final long = 'x' * 140;
        await c.rename(pdf, long);
        expect((await env.db.pdfDao.getPdf(pdf.id))!.name, 'x' * 120);
        // Blank name does nothing.
        await c.rename(pdf, '   ');
        expect((await env.db.pdfDao.getPdf(pdf.id))!.name, 'x' * 120);
        expect(opened.bank.name, 'sample_40');
      },
    );

    test(
      'categories create, assign and invalid category errors propagate',
      () async {
        final pdf = await env.seedPdf();
        final c = controller();
        addTearDown(c.dispose);
        await c.load();
        await c.newCategoryFor(pdf, 'Maths');
        var row = await env.db.pdfDao.getPdf(pdf.id);
        expect(row!.category, 'Maths');
        expect(c.categories.single.name, 'Maths');
        await c.setCategory(pdf, null);
        row = await env.db.pdfDao.getPdf(pdf.id);
        expect(row!.category, isNull);
        await expectLater(
          () => c.newCategoryFor(pdf, '   '),
          throwsA(
            isA<ValueError>().having(
              (e) => e.message,
              'message',
              'The category name cannot be empty.',
            ),
          ),
        );
        await c.refresh();
        expect(c.rows.length, 1);
      },
    );

    test(
      'remove is soft delete; re-import restores data and history state',
      () async {
        final pdf = await env.seedPdf();
        final bank = (await env.state.examFlow!.openBank(pdf.id)).bank;
        await env.seedQstate(pdf.id, bank.fp(3), 3, note: 'keep me');
        final c = controller();
        addTearDown(c.dispose);
        await c.load();
        await c.remove(pdf);
        expect(c.rows, isEmpty);
        expect(c.hasAny, isFalse);
        expect(await env.db.pdfDao.listPdfs(), isEmpty);
        expect(await env.db.pdfDao.getPdf(pdf.id), isNotNull);
        expect(File(pdf.path).existsSync(), isTrue);
        expect(env.library.openBankCount, 0);
        // Re-import the same file restores the same record and note.
        final outcome = await c.importPaths([pdf.path]);
        expect(outcome.lines.single, contains('was restored to the library'));
        expect(outcome.newPdfId, pdf.id);
        await c.refresh();
        expect(c.rows.single.id, pdf.id);
        final q = await env.db.qStateDao.getQ(pdf.id, bank.fp(3));
        expect(q!.note, 'keep me');
      },
    );

    test('duplicate import adds no second record', () async {
      await env.seedPdf();
      final c = controller();
      addTearDown(c.dispose);
      await c.load();
      final outcome = await c.importPaths([M5Env.fixturePath('sample_40.pdf')]);
      expect(outcome.lines.single, contains('is already in the library'));
      expect((await env.db.pdfDao.listPdfs()).length, 1);
    });

    test(
      'import assigns the active category filter, except uncategorised',
      () async {
        final maths = await env.seedPdf(categoryName: 'Maths');
        final c = controller();
        addTearDown(c.dispose);
        await c.load();
        await c.setCategoryFilter(maths.categoryId);
        final p2 = p.join(env.dir.path, 'copy.pdf');
        File(p2).writeAsBytesSync(
          File(M5Env.fixturePath('sample_40.pdf')).readAsBytesSync(),
        );
        // Identical content to existing Maths PDF is a duplicate.
        final dup = await c.importPaths([p2]);
        expect(dup.lines.single, contains('same content'));
        // Uncategorised filter imports with category_id None.
        await c.setCategoryFilter(0);
        final p3 = p.join(env.dir.path, 'copy2.pdf');
        File(p3).writeAsBytesSync(
          File(M5Env.fixturePath('azerbaijani.pdf')).readAsBytesSync(),
        );
        final outcome = await c.importPaths([p3]);
        expect(outcome.lines.single, contains('added'));
        final imported = await env.db.pdfDao.getPdf(outcome.newPdfId!);
        expect(imported!.categoryId, isNull);
      },
    );
  });

  group('QuestionListController Revision and Bookmarks', () {
    late M5Env env;
    setUp(() async => env = await M5Env.create(prefix: 'm8_rev_ctrl_'));
    tearDown(() async => env.dispose());

    Future<(int, QuestionBank)> seedFlags() async {
      final pdf = await env.seedPdf();
      final QuestionBank bank = (await env.state.examFlow!.openBank(pdf.id))
          .bank;
      await env.seedQstate(
        pdf.id,
        bank.fp(1),
        1,
        mistakes: true,
        favorite: true,
        note: 'one',
      );
      await env.seedQstate(pdf.id, bank.fp(2), 2, skipped: true, marked: true);
      await env.seedQstate(
        pdf.id,
        bank.fp(3),
        3,
        mistakes: true,
        difficult: true,
        note: 'line1\nline2',
      );
      await env.db.execute(
        'UPDATE qstate SET times_wrong=4, times_correct=1 WHERE pdf_id=? AND qnum=3',
        [pdf.id],
      );
      await env.db.execute(
        'UPDATE qstate SET times_wrong=1, times_correct=2 WHERE pdf_id=? AND qnum=1',
        [pdf.id],
      );
      await env.db.execute(
        'UPDATE qstate SET times_wrong=1, times_correct=0 WHERE pdf_id=? AND qnum=2',
        [pdf.id],
      );
      return (pdf.id, bank);
    }

    test('init selects first PDF even without a last_pdf_id', () async {
      final (pid, _) = await seedFlags();
      final c = QuestionListController(
        db: env.db,
        flow: env.state.examFlow!,
        mode: QuestionListMode.revision,
        settings: env.settings,
      );
      addTearDown(c.dispose);
      await c.init();
      expect(c.selectedPdf!.id, pid);
      expect(c.sources, ['mistakes', 'skipped']);
      expect(c.mostMissed, isTrue);
    });

    test('revision defaults and most-missed ordering match Python', () async {
      final (pid, bank) = await seedFlags();
      final c = QuestionListController(
        db: env.db,
        flow: env.state.examFlow!,
        mode: QuestionListMode.revision,
        settings: env.settings,
      );
      addTearDown(c.dispose);
      await c.init();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(c.rows.map((r) => r.qnum), [3, 1, 2]);
      expect(QuestionListController.flags(c.rows[0]), '🔥✘');
      expect(c.preview(c.rows[0]), isNot(AppStrings.selectPdfToSeeText));
      await c.setMostMissed(false);
      expect(c.rows.map((r) => r.qnum), [1, 2, 3]);
      await c.toggleSource('marked');
      expect(c.rows.map((r) => r.qnum), [1, 2, 3]);
      await c.toggleSource('mistakes');
      await c.toggleSource('skipped');
      expect(c.rows.map((r) => r.qnum), [2]);
      await c.toggleSource('marked');
      expect(c.rows, isEmpty);
      expect(c.sources, isEmpty);
      expect(c.preset().pool, isEmpty);
      expect(bank.pdfId, pid);
    });

    test(
      'all PDFs mode has no preview, rows across PDFs sorted by name',
      () async {
        await seedFlags();
        final second = await env.seedPdfCopy(
          fixture: 'azerbaijani.pdf',
          fileName: 'second.pdf',
          name: 'Beta',
        );
        // Add a mistake row to Beta too.
        await env.db.execute(
          'INSERT INTO qstate(pdf_id,fp,qnum,in_mistakes,updated_at) VALUES(?,?,?,?,?)',
          [second.id, 'betafp', 5, 1, env.db.now()],
        );
        final c = QuestionListController(
          db: env.db,
          flow: env.state.examFlow!,
          mode: QuestionListMode.revision,
          settings: env.settings,
        );
        addTearDown(c.dispose);
        await c.init();
        await c.selectPdfIndex(0);
        expect(c.selectedPdf, isNull);
        expect(c.rows.map((r) => r.pdfName), [
          'sample_40',
          'sample_40',
          'sample_40',
          'Beta',
        ]);
        expect(c.rows.map((r) => r.qnum), [3, 1, 2, 5]);
        expect(c.preview(c.rows.first), AppStrings.selectPdfToSeeText);
        // Preset without a PDF is refused by the screen; preset() still lists rows.
        expect(c.preset().pool, [3, 1, 2, 5]);
        expect(c.preset().revision, isTrue);
      },
    );

    test('preset uses selected rows, source label and revision flag', () async {
      final (pid, _) = await seedFlags();
      final c = QuestionListController(
        db: env.db,
        flow: env.state.examFlow!,
        mode: QuestionListMode.revision,
        settings: env.settings,
      );
      addTearDown(c.dispose);
      await c.init();
      var preset = c.preset();
      expect(preset.pool, [3, 1, 2]);
      expect(preset.source, 'revision');
      expect(preset.sourceLabel, 'Active mistakes, Unanswered');
      expect(preset.revision, isTrue);
      // Select only question 1 and 3; label gains the selected rows suffix.
      c.toggleRow(c.rows[1]); // q1
      c.toggleRow(c.rows[0]); // q3
      preset = c.preset();
      expect(preset.pool, [3, 1]);
      expect(preset.sourceLabel, 'Active mistakes, Unanswered (selected rows)');
      // Single source uses its source key.
      await c.toggleSource('skipped');
      preset = c.preset();
      expect(preset.source, 'mistakes');
      expect(preset.pool, [3, 1]);
      expect(pid, isNotNull);
    });

    test(
      'clear mistakes keeps statistics and removes both active flags',
      () async {
        final (pid, bank) = await seedFlags();
        final c = QuestionListController(
          db: env.db,
          flow: env.state.examFlow!,
          mode: QuestionListMode.revision,
          settings: env.settings,
        );
        addTearDown(c.dispose);
        await c.init();
        c.toggleRow(c.rows.first); // q3
        await c.clearMistakes(c.selectedRows);
        expect(c.rows.map((r) => r.qnum), [1, 2]);
        final q3 = await env.db.qStateDao.getQ(pid, bank.fp(3));
        expect(q3!.inMistakes, 0);
        expect(q3.timesWrong, 4);
        expect(q3.difficult, 1);
      },
    );

    test('bookmarks defaults include favourites, difficult and notes; unbookmark keeps notes', () async {
      final (pid, bank) = await seedFlags();
      final c = QuestionListController(
        db: env.db,
        flow: env.state.examFlow!,
        mode: QuestionListMode.bookmarks,
        settings: env.settings,
      );
      addTearDown(c.dispose);
      await c.init();
      expect(c.sources, ['favorite', 'difficult', 'notes']);
      expect(c.rows.map((r) => r.qnum), [1, 3]);
      expect(c.preset().revision, isFalse);
      expect(c.preset().sourceLabel, 'Favourites, Difficult, With notes');
      await c.unbookmark(c.rows);
      // q1 still has a note, q3 still has difficult=false + note remains.
      expect(c.rows.map((r) => r.qnum), [1, 3]);
      final q1 = await env.db.qStateDao.getQ(pid, bank.fp(1));
      expect(q1!.favorite, 0);
      expect(q1.note, 'one');
      final q3 = await env.db.qStateDao.getQ(pid, bank.fp(3));
      expect(q3!.difficult, 0);
      expect(q3.note, 'line1\nline2');
      // Untick notes -> empty list.
      await c.toggleSource('notes');
      expect(c.rows, isEmpty);
    });

    test('empty library yields no PDFs; pdf_id argument and last_pdf_id select PDF', () async {
      final empty = QuestionListController(
        db: env.db,
        flow: env.state.examFlow!,
        mode: QuestionListMode.revision,
      );
      addTearDown(empty.dispose);
      await empty.init();
      expect(empty.hasPdfs, isFalse);
      final (pid, _) = await seedFlags();
      final second = await env.seedPdfCopy(
        fixture: 'azerbaijani.pdf',
        fileName: 'second.pdf',
        name: 'Beta',
      );
      await env.settings.set('last_pdf_id', second.id);
      final bySetting = QuestionListController(
        db: env.db,
        flow: env.state.examFlow!,
        mode: QuestionListMode.revision,
        settings: env.settings,
      );
      addTearDown(bySetting.dispose);
      await bySetting.init();
      expect(bySetting.selectedPdf!.id, second.id);
      final byArg = QuestionListController(
        db: env.db,
        flow: env.state.examFlow!,
        mode: QuestionListMode.revision,
        settings: env.settings,
        pdfId: pid,
      );
      addTearDown(byArg.dispose);
      await byArg.init();
      expect(byArg.selectedPdf!.id, pid);
    });

    test('flags and note preview match Python cut at 60 code points', () async {
      final r = await env.seedPdf();
      final bank = (await env.state.examFlow!.openBank(r.id)).bank;
      final longNote = '${'a' * 59}\n${'b' * 20}';
      await env.seedQstate(
        r.id,
        bank.fp(1),
        1,
        favorite: true,
        difficult: true,
        marked: true,
        mistakes: true,
        skipped: true,
        note: longNote,
      );
      final c = QuestionListController(
        db: env.db,
        flow: env.state.examFlow!,
        mode: QuestionListMode.bookmarks,
      );
      addTearDown(c.dispose);
      await c.init();
      final row = c.rows.single;
      expect(QuestionListController.flags(row), '★🔥⚑✘?');
      expect(QuestionListController.notePreview(row).length, 60);
      expect(QuestionListController.notePreview(row).contains('\n'), isFalse);
    });
  });

  group('HistoryController', () {
    late M5Env env;
    setUp(() async => env = await M5Env.create(prefix: 'm8_hist_ctrl_'));
    tearDown(() async => env.dispose());

    test('empty history has no exams', () async {
      final c = HistoryController(db: env.db);
      addTearDown(c.dispose);
      await c.init();
      expect(c.hasAnyExams, isFalse);
      expect(c.exams, isEmpty);
      expect(c.pdfs, isEmpty);
    });

    test('lists newest first, filters by PDF, includes removed PDFs in filter, deletes', () async {
      final a = await env.seedPdf();
      final b = await env.seedPdfCopy(
        fixture: 'azerbaijani.pdf',
        fileName: 'b.pdf',
        name: 'Beta',
      );
      final e1 = await env.seedExam(
        pdfId: a.id,
        pdfName: 'sample_40',
        finishedAt: '2026-12-24T10:30:00',
        score: 80,
      );
      final e2 = await env.seedExam(
        pdfId: b.id,
        pdfName: 'Beta',
        finishedAt: '2026-12-25T09:00:00',
        score: 66,
        mode: 'survival',
      );
      await env.db.execute("UPDATE exams SET kind='revision' WHERE id=?", [e2]);
      await env.db.pdfDao.removePdf(b.id);
      final c = HistoryController(db: env.db);
      addTearDown(c.dispose);
      await c.init();
      expect(c.hasAnyExams, isTrue);
      expect(c.exams.map((e) => e.id), [e2, e1]);
      // Filter list includes the removed PDF record, like list_pdfs(include_removed=True).
      expect(c.pdfs.map((p) => p.name).toSet(), {'sample_40', 'Beta'});
      final betaIndex = c.pdfs.indexWhere((p) => p.id == b.id) + 1;
      await c.setPdfFilter(betaIndex);
      expect(c.exams.map((e) => e.id), [e2]);
      c.selectExam(e2);
      expect(c.selectedExam!.id, e2);
      await c.deleteSelected();
      expect((await env.db.examsDao.listExams()).map((e) => e.id), [e1]);
      expect(c.exams, isEmpty);
      expect(c.selectedExam, isNull);
      await c.setPdfFilter(0);
      expect(c.exams.map((e) => e.id), [e1]);
      await c.setPdfFilter(betaIndex);
      c.selectExam(
        e1,
      ); // not in filtered list -> selection stays id but selectedExam null
      expect(c.selectedExam, isNull);
    });
  });

  group('Restart persistence', () {
    test('bookmarks, notes, flags and history survive closing and reopening the database', () async {
      final dir = Directory.systemTemp.createTempSync('m8_restart_');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final dbPath = p.join(dir.path, 't.db');
      final backups = Directory(p.join(dir.path, 'backups'));
      final cache = p.join(dir.path, 'cache');
      Directory(cache).createSync(recursive: true);
      final pdfPath = M5Env.fixturePath('sample_40.pdf');

      var db = await AppDatabase.open(
        File(dbPath),
        backups,
        cutoverBackup: false,
      );
      var library = LibraryService(db, cache);
      var settings = await SettingsService.open(db);
      final pid = await db.pdfDao.addPdf(
        path: pdfPath,
        name: 'Sample',
        sha256: 'sha',
        size: File(pdfPath).lengthSync(),
        mtime: File(pdfPath).statSync().modified.millisecondsSinceEpoch / 1000,
        qCount: 40,
      );
      final data = library.prepare(pdfPath);
      final bank = (await library.completeOpen(pid, data)).bank;
      final fp1 = bank.fp(1);
      final fp2 = bank.fp(2);
      await db.qStateDao.setQField(pid, fp1, 1, 'favorite', true);
      await db.qStateDao.setQField(pid, fp1, 1, 'difficult', true);
      await db.qStateDao.setQField(pid, fp1, 1, 'note', 'remember');
      await db.qStateDao.setQField(pid, fp2, 2, 'in_mistakes', true);
      await db.examsDao.saveExam({
        'pdf_id': pid,
        'pdf_name': 'Sample',
        'mode': 'standard',
        'kind': 'exam',
        'source': 'pool',
        'started_at': '2026-12-24T10:00:00',
        'finished_at': '2026-12-24T10:02:00',
        'n_questions': 2,
        'correct': 1,
        'wrong': 1,
        'unanswered': 0,
        'score': 50.0,
        'duration': 60.0,
        'config': '{}',
      }, const []);
      await db.close();
      library.closeAll();

      db = await AppDatabase.open(File(dbPath), backups, cutoverBackup: false);
      library = LibraryService(db, cache);
      settings = await SettingsService.open(db);
      addTearDown(() async {
        library.closeAll();
        await db.close();
      });
      // Reopen the saved question state and history from the new database handle.
      final q = await db.qStateDao.getQ(pid, fp1);
      expect(q!.favorite, 1);
      expect(q.difficult, 1);
      expect(q.note, 'remember');
      final exams = await db.examsDao.listExams();
      expect(exams.length, 1);
      final flow = ExamFlowController(
        db: db,
        library: library,
        sessions: SessionService(db),
        settings: settings,
      );
      final ctrl = QuestionListController(
        db: db,
        flow: flow,
        mode: QuestionListMode.bookmarks,
        settings: settings,
      );
      addTearDown(ctrl.dispose);
      await ctrl.init();
      expect(ctrl.rows.map((r) => r.qnum), [1]);
      expect(library.openBankCount, greaterThanOrEqualTo(0));
    });
  });
}
