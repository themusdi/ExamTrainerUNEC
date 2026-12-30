import 'dart:io';

import 'package:exam_trainer/core/result.dart';
import 'package:exam_trainer/pdf/pdf_loader.dart';
import 'package:exam_trainer/pdf/pdf_parser.dart' show fingerprint;
import 'package:exam_trainer/pdf/question_bank.dart';
import 'package:exam_trainer/services/library_service.dart';
import 'package:exam_trainer/services/task_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../m3_test_utils.dart';

void main() {
  late M3Env env;
  setUp(() => env = M3Env.create('m3_lib_'));
  tearDown(() => env.dispose());

  String samplePdf() =>
      p.normalize(p.absolute('test/fixtures/pdf/sample_40.pdf'));

  String azeriPdf() =>
      p.normalize(p.absolute('test/fixtures/pdf/azerbaijani.pdf'));

  group('prepare', () {
    test('hashes, parses and reports progress like Python', () async {
      final db = await env.openFresh();
      addTearDown(db.close);
      final library = LibraryService(db, env.cacheDir);
      final events = <(double, String)>[];
      final data = library.prepare(
        samplePdf(),
        progress: (f, t) => events.add((f, t)),
      );
      expect(data.path, samplePdf());
      expect(data.sha, sampleSha());
      expect(data.size, File(samplePdf()).lengthSync());
      expect(
        data.mtime,
        closeTo(
          File(samplePdf()).statSync().modified.millisecondsSinceEpoch / 1000.0,
          0.001,
        ),
      );
      expect(data.questions.length, 40);
      expect(events.first, (0.0, 'Checking the file…'));
      expect(
        events.any((e) => e.$2 == 'Checking the file…' && e.$1 > 0),
        isTrue,
      );
      expect(events.last.$1, 1.0);
      expect(events.last.$2, startsWith('Reading the PDF…  page '));
      expect(events.every((e) => e.$1 >= 0 && e.$1 <= 1), isTrue);
    });

    test(
      'matching known row skips hashing; cache hit reports one page',
      () async {
        final db = await env.openFresh();
        addTearDown(db.close);
        final library = LibraryService(db, env.cacheDir);
        final data = library.prepare(samplePdf());
        final id = await db.pdfDao.addPdf(
          path: samplePdf(),
          name: 'S',
          sha256: data.sha,
          size: data.size,
          mtime: data.mtime,
          qCount: 40,
        );
        final knownRow = (await db.pdfDao.getPdf(id))!;
        final events = <(double, String)>[];
        final data2 = library.prepare(
          samplePdf(),
          known: knownRow,
          useCache: false,
          progress: (f, t) => events.add((f, t)),
        );
        expect(data2.sha, data.sha);
        expect(events.any((e) => e.$2 == 'Checking the file…'), isFalse);
        expect(events.last, (1.0, 'Reading the PDF…  page 6 / 6'));
        // A mismatching known record hashes again.
        final events3 = <(double, String)>[];
        library.prepare(
          samplePdf(),
          known: knownRow,
          useCache: false,
          progress: (f, t) => events3.add((f, t)),
        );
        expect(events3.any((e) => e.$2 == 'Checking the file…'), isFalse);
      },
    );

    test('invalid known SHA-256 is ignored and the file is rehashed', () {
      final data = prepareOpenData(
        path: samplePdf(),
        knownSha: '../evil',
        knownSize: File(samplePdf()).lengthSync(),
        knownMtime:
            File(samplePdf()).statSync().modified.millisecondsSinceEpoch /
            1000.0,
        cacheDir: env.cacheDir,
      );
      expect(data.sha, sampleSha());
      expect(data.questions, hasLength(40));
    });

    test('missing, non-PDF and no-question files raise friendly errors', () async {
      final db = await env.openFresh();
      addTearDown(db.close);
      final library = LibraryService(db, env.cacheDir);
      final missing = p.join(env.tempDir.path, 'nope.pdf');
      await expectLater(
        () => library.prepare(missing),
        throwsA(
          isA<PdfLoadError>().having(
            (e) => e.message,
            'message',
            'The file was not found. It may have been moved, renamed or '
                'deleted.\n\n$missing\n\nUse "Locate file…" in the PDF Library '
                'to point to its new place.',
          ),
        ),
      );
      final notPdf = File(p.join(env.tempDir.path, 'bad.pdf'))
        ..writeAsStringSync('hello');
      await expectLater(
        () => library.prepare(notPdf.path),
        throwsA(
          isA<PdfLoadError>().having(
            (e) => e.message,
            'message',
            'This file is not a PDF document.',
          ),
        ),
      );
      final noQ = p.normalize(p.absolute('test/fixtures/pdf/no_questions.pdf'));
      await expectLater(
        () => library.prepare(noQ),
        throwsA(
          isA<PdfLoadError>().having(
            (e) => e.message,
            'message',
            noQuestionsMessage,
          ),
        ),
      );
    });
  });

  group('register', () {
    test('register new, existing, duplicate and category assignment', () async {
      final db = await env.openFresh(clock: fixedClock);
      addTearDown(db.close);
      final library = LibraryService(db, env.cacheDir);
      final cat = await db.categoriesDao.addCategory('Math');
      final data = library.prepare(samplePdf());
      final res = await library.register(
        data,
        name: '  Algebra  ',
        categoryId: cat,
      );
      expect(res.status, 'new');
      expect(res.message, '"Algebra" added - 40 questions found.');
      final row = await db.pdfDao.getPdf(res.pdfId);
      expect(row!.name, 'Algebra');
      expect(row.path, samplePdf());
      expect(row.sha256, data.sha);
      expect(row.size, data.size);
      expect(row.mtime, data.mtime);
      expect(row.qCount, 40);
      expect(row.categoryId, cat);
      expect(row.addedAt, '2026-12-24T12:00:00');

      final again = await library.register(data);
      expect(again.pdfId, res.pdfId);
      expect(again.status, 'existing');
      expect(again.message, '"Algebra" is already in the library.');

      final copyPath = p.join(env.tempDir.path, 'sample copy.pdf');
      File(samplePdf()).copySync(copyPath);
      final copyData = library.prepare(copyPath);
      final dup = await library.register(copyData);
      expect(dup.pdfId, res.pdfId);
      expect(dup.status, 'duplicate');
      expect(
        dup.message,
        'This file has exactly the same content as "Algebra" which is already '
        'in the library, so it was not added again.',
      );
      expect((await db.pdfDao.listPdfs()).length, 1);

      final otherPath = p.join(env.tempDir.path, 'other file.pdf');
      File(azeriPdf()).copySync(otherPath);
      final other = await library.register(library.prepare(otherPath));
      expect(other.status, 'new');
      expect((await db.pdfDao.getPdf(other.pdfId))!.name, 'other file');
      // An explicit blank name becomes 'PDF' like Python `... .strip() or 'PDF'`.
      final blankPath = p.join(env.tempDir.path, 'blank.pdf');
      File(p.normalize(p.absolute('test/fixtures/pdf/images_formulas.pdf')))
          .copySync(blankPath);
      final blank = await library.register(
        library.prepare(blankPath),
        name: '   ',
      );
      expect((await db.pdfDao.getPdf(blank.pdfId))!.name, 'PDF');
    });

    test('removed file restored with history; changed file re-read', () async {
      final db = await env.openFresh(clock: fixedClock);
      addTearDown(db.close);
      final library = LibraryService(db, env.cacheDir);
      final work = Directory(p.join(env.tempDir.path, 'work'))..createSync();
      final path = p.join(work.path, 'algebra.pdf');
      File(samplePdf()).copySync(path);
      final data = library.prepare(path);
      final res = await library.register(data, name: 'Algebra');
      final fp = fingerprint(data.questions.first);
      await db.qStateDao.setQField(res.pdfId, fp, 1, 'favorite', 1);
      await db.pdfDao.removePdf(res.pdfId);
      final restored = await library.register(data);
      expect(restored.pdfId, res.pdfId);
      expect(restored.status, 'existing');
      expect(
        restored.message,
        '"Algebra" was restored to the library with its history.',
      );
      expect((await db.pdfDao.getPdf(res.pdfId))!.removed, 0);
      expect((await db.qStateDao.getQ(res.pdfId, fp))!.favorite, 1);

      // Replace the file with different content at the same path.
      File(azeriPdf()).copySync(path);
      final changedData = library.prepare(path);
      expect(changedData.sha, isNot(data.sha));
      final changed = await library.register(changedData);
      expect(changed.pdfId, res.pdfId);
      expect(changed.status, 'updated');
      expect(changed.message, '"Algebra" had changed and was re-read.');
      final row = await db.pdfDao.getPdf(res.pdfId);
      expect(row!.sha256, changedData.sha);
      expect(row.qCount, changedData.questions.length);
    });

    test('moved file reuses the old record and keeps question state', () async {
      final db = await env.openFresh(clock: fixedClock);
      addTearDown(db.close);
      final library = LibraryService(db, env.cacheDir);
      final workDir = Directory(p.join(env.tempDir.path, 'work'))..createSync();
      final oldPath = p.join(workDir.path, 'exam.pdf');
      final newPath = p.join(workDir.path, 'renamed.pdf');
      File(samplePdf()).copySync(oldPath);
      final data = library.prepare(oldPath);
      final res = await library.register(data, name: 'Exam', categoryId: null);
      final fp = fingerprint(data.questions[1]);
      await db.qStateDao.setQField(res.pdfId, fp, 2, 'note', 'keep me');
      File(oldPath).renameSync(newPath);
      final movedData = library.prepare(newPath);
      final moved = await library.register(movedData);
      expect(moved.pdfId, res.pdfId);
      expect(moved.status, 'relinked');
      expect(moved.message, '"Exam" was found at its new location.');
      final row = await db.pdfDao.getPdf(res.pdfId);
      expect(row!.path, p.normalize(p.absolute(newPath)));
      expect(row.size, movedData.size);
      expect((await db.qStateDao.getQ(res.pdfId, fp))!.note, 'keep me');
      expect((await db.pdfDao.listPdfs()).length, 1);
    });
  });

  group('completeOpen, relink and bank cache', () {
    test('completeOpen updates metadata, builds and caches the bank', () async {
      final db = await env.openFresh(clock: fixedClock);
      addTearDown(db.close);
      final library = LibraryService(db, env.cacheDir);
      final data = library.prepare(samplePdf());
      final res = await library.register(data, name: 'Algebra');
      final opened = await library.completeOpen(res.pdfId, data);
      expect(opened.report.toMap(), {
        'changed': false,
        'moved': 0,
        'stale': 0,
        'restored': 0,
      });
      expect(opened.bank.pdfId, res.pdfId);
      expect(opened.bank.name, 'Algebra');
      expect(opened.bank.path, samplePdf());
      expect(opened.bank.q.length, 40);
      final row = await db.pdfDao.getPdf(res.pdfId);
      expect(row!.lastOpened, '2026-12-24T12:00:00');
      expect(row.sha256, data.sha);
      expect((await library.cachedBank(res.pdfId)), same(opened.bank));
      expect(library.openBankCount, 1);
      await expectLater(
        library.completeOpen(999, data),
        throwsA(isA<DatabaseError>()),
      );
    });

    test(
      'completeOpen marks changed PDFs and keeps unchanged questions',
      () async {
        final db = await env.openFresh(clock: fixedClock);
        addTearDown(db.close);
        final library = LibraryService(db, env.cacheDir);
        final work = Directory(p.join(env.tempDir.path, 'w'))..createSync();
        final path = p.join(work.path, 'book.pdf');
        File(samplePdf()).copySync(path);
        final data = library.prepare(path);
        final res = await library.register(data, name: 'Book');
        final fp2 = fingerprint(data.questions[1]);
        await db.qStateDao.setQField(res.pdfId, fp2, 2, 'favorite', 1);
        final opened = await library.completeOpen(res.pdfId, data);
        expect(opened.report.changed, isFalse);
        expect(opened.report.moved, 0);

        File(azeriPdf()).copySync(path);
        final data2 = library.prepare(path);
        final opened2 = await library.completeOpen(res.pdfId, data2);
        expect(opened2.report.changed, isTrue);
        expect(opened2.report.stale, greaterThan(0));
        expect((await db.qStateDao.getQ(res.pdfId, fp2))!.stale, 1);
        expect((await db.pdfDao.getPdf(res.pdfId))!.sha256, data2.sha);
        final opened3 = await library.completeOpen(res.pdfId, data2);
        expect(opened3.report.changed, isFalse);
      },
    );

    test('relink moves metadata, reports moves, rejects path clash', () async {
      final db = await env.openFresh(clock: fixedClock);
      addTearDown(db.close);
      final library = LibraryService(db, env.cacheDir);
      final work = Directory(p.join(env.tempDir.path, 'w'))..createSync();
      final pathA = p.join(work.path, 'a.pdf');
      final pathB = p.join(work.path, 'b.pdf');
      File(samplePdf()).copySync(pathA);
      File(azeriPdf()).copySync(pathB);
      final dataA = library.prepare(pathA);
      final dataB = library.prepare(pathB);
      final a = await library.register(dataA, name: 'A');
      final b = await library.register(dataB, name: 'B');

      final fp = fingerprint(dataA.questions[1]);
      await db.qStateDao.setQField(a.pdfId, fp, 77, 'note', 'moved note');
      final rep = await library.relink(a.pdfId, pathA, dataA);
      expect(rep.toMap(), {
        'changed': false,
        'moved': 1,
        'stale': 0,
        'restored': 0,
      });
      expect((await db.qStateDao.getQ(a.pdfId, fp))!.qnum, 2);
      expect((await db.qStateDao.getQ(a.pdfId, fp))!.note, 'moved note');

      await expectLater(
        library.relink(a.pdfId, pathB, dataB),
        throwsA(
          isA<ValueError>().having(
            (e) => e.message,
            'message',
            'That file is already in the library as "B".',
          ),
        ),
      );
      final pathC = p.join(work.path, 'c.pdf');
      File(pathB).renameSync(pathC);
      final dataC = library.prepare(pathC);
      final repC = await library.relink(a.pdfId, pathC, dataC);
      expect(repC.changed, isTrue);
      final row = await db.pdfDao.getPdf(a.pdfId);
      expect(row!.path, p.normalize(p.absolute(pathC)));
      expect(row.sha256, dataC.sha);
      expect(b.pdfId, isNot(a.pdfId));
      await expectLater(
        library.relink(999, pathA, dataA),
        throwsA(isA<DatabaseError>()),
      );
    });

    test(
      'bank cache is LRU with maxBanks and forget/closeAll release banks',
      () async {
        final db = await env.openFresh(clock: fixedClock);
        addTearDown(db.close);
        final library = LibraryService(db, env.cacheDir, maxBanks: 2);
        final questions = sampleQuestions(env);
        QuestionBank makeBank(int id) => QuestionBank(
          path: samplePdf(),
          questions: questions,
          pdfId: id,
          name: 'B$id',
        );
        final b1 = makeBank(1);
        final b2 = makeBank(2);
        final b3 = makeBank(3);
        b1.load(1);
        b2.load(1);
        library.remember(b1);
        library.remember(b2);
        expect(library.openBankCount, 2);
        expect(b1.debugLoadedQuestionCacheSize, 1);
        expect(b2.debugLoadedQuestionCacheSize, 1);
        // Remembering b1 again moves it to the end; b2 is now oldest.
        library.remember(b1);
        b3.load(1);
        library.remember(b3);
        expect(library.openBankCount, 2);
        expect(b2.debugLoadedQuestionCacheSize, 0);
        expect(b1.debugLoadedQuestionCacheSize, 1);
        expect(b3.debugLoadedQuestionCacheSize, 1);

        // cachedBank touch moves b1 to the end, so remembering b2 evicts b3.
        final id = await db.pdfDao.addPdf(
          path: samplePdf(),
          name: 'B1',
          sha256: sampleSha(),
          size: File(samplePdf()).lengthSync(),
          mtime: fileMtimeSeconds(File(samplePdf()).statSync()),
          qCount: 40,
        );
        expect(id, 1);
        expect(await library.cachedBank(1), same(b1));
        library.remember(b2);
        expect(library.openBankCount, 2);
        expect(b3.debugLoadedQuestionCacheSize, 0);
        expect(b1.debugLoadedQuestionCacheSize, 1);

        library.forget(1);
        expect(library.openBankCount, 1);
        library.closeAll();
        expect(library.openBankCount, 0);
      },
    );

    test(
      'cachedBank rejects modified or moved records and forgets them',
      () async {
        final db = await env.openFresh(clock: fixedClock);
        addTearDown(db.close);
        final library = LibraryService(db, env.cacheDir);
        final work = Directory(p.join(env.tempDir.path, 'w'))..createSync();
        final path = p.join(work.path, 'x.pdf');
        File(samplePdf()).copySync(path);
        final data = library.prepare(path);
        final res = await library.register(data, name: 'X');
        final opened = await library.completeOpen(res.pdfId, data);
        expect(await library.cachedBank(res.pdfId), same(opened.bank));
        await db.pdfDao.updatePdf(res.pdfId, mtime: 1.0);
        expect(await library.cachedBank(res.pdfId), isNull);
        expect(library.openBankCount, 0);
        library.remember(opened.bank);
        expect(library.openBankCount, 1);
        await db.pdfDao.updatePdf(res.pdfId, path: p.join(work.path, 'y.pdf'));
        expect(await library.cachedBank(res.pdfId), isNull);
        expect(library.openBankCount, 0);
        expect(await library.cachedBank(999), isNull);
      },
    );

    test('status reports ok, missing and modified', () async {
      final db = await env.openFresh(clock: fixedClock);
      addTearDown(db.close);
      final library = LibraryService(db, env.cacheDir);
      final work = Directory(p.join(env.tempDir.path, 'w'))..createSync();
      final path = p.join(work.path, 's.pdf');
      File(samplePdf()).copySync(path);
      final data = library.prepare(path);
      final res = await library.register(data, name: 'S');
      final row = (await db.pdfDao.getPdf(res.pdfId))!;
      expect(library.status(row), 'ok');
      File(path).writeAsStringSync('x' * (data.size + 1));
      expect(library.status(row), 'modified');
      File(path).deleteSync();
      expect(library.status(row), 'missing');
      final missingPdf = p.join(work.path, 'gone.pdf');
      final unknownId = await db.pdfDao.addPdf(
        path: missingPdf,
        name: 'NoMeta',
        sha256: null,
        size: null,
        mtime: null,
        qCount: 0,
      );
      final unknown = (await db.pdfDao.getPdf(unknownId))!;
      expect(library.status(unknown), 'missing');
    });
  });

  test('describeReport uses the exact Python messages', () {
    expect(describeReport(null), '');
    expect(describeReport(ReconcileReport()), '');
    expect(
      describeReport(ReconcileReport(changed: true)),
      'This PDF has changed since you last used it, so it was read again.',
    );
    expect(
      describeReport(ReconcileReport(moved: 2)),
      '2 question(s) got a new number - their notes, bookmarks and statistics '
      'moved with them.',
    );
    expect(
      describeReport(ReconcileReport(restored: 1)),
      '1 previously hidden question(s) were found again and restored.',
    );
    expect(
      describeReport(ReconcileReport(stale: 3)),
      '3 question(s) with saved notes / statistics no longer exist in the '
      'file. Their data was kept safely (hidden) and returns if the question '
      'reappears.',
    );
    expect(
      describeReport(
        ReconcileReport(changed: true, moved: 1, stale: 2, restored: 3),
      ),
      'This PDF has changed since you last used it, so it was read again.\n\n'
      '1 question(s) got a new number - their notes, bookmarks and statistics '
      'moved with them.\n\n'
      '3 previously hidden question(s) were found again and restored.\n\n'
      '2 question(s) with saved notes / statistics no longer exist in the '
      'file. Their data was kept safely (hidden) and returns if the question '
      'reappears.',
    );
  });

  group('worker isolate', () {
    test('prepareInIsolate returns OpenData and progress', () async {
      final db = await env.openFresh();
      addTearDown(db.close);
      final library = LibraryService(db, env.cacheDir);
      final progress = <double>[];
      final data = await library
          .prepareInIsolate(samplePdf(), onProgress: (f, _) => progress.add(f))
          .future;
      expect(data.sha, sampleSha());
      expect(data.questions.length, 40);
      expect(data.path, samplePdf());
      expect(progress, isNotEmpty);
      expect(progress.last, 1.0);
    });

    test('prepareInIsolate reports PdfLoadError for a missing file', () async {
      final db = await env.openFresh();
      addTearDown(db.close);
      final library = LibraryService(db, env.cacheDir);
      Object? seen;
      final handle = library.prepareInIsolate(
        p.join(env.tempDir.path, 'missing.pdf'),
        onError: (e) => seen = e,
      );
      await expectLater(handle.future, throwsA(isA<PdfLoadError>()));
      expect(seen, isA<PdfLoadError>());
      expect(handle.task.cancelled, isFalse);
    });

    test('prepareInIsolate works with known row to skip hashing', () async {
      final db = await env.openFresh();
      addTearDown(db.close);
      final library = LibraryService(db, env.cacheDir);
      final data = library.prepare(samplePdf());
      final id = await db.pdfDao.addPdf(
        path: samplePdf(),
        name: 'S',
        sha256: data.sha,
        size: data.size,
        mtime: data.mtime,
        qCount: 40,
      );
      final row = (await db.pdfDao.getPdf(id))!;
      final out = await library
          .prepareInIsolate(
            samplePdf(),
            known: row,
            useCache: false,
            tasks: TaskService(),
          )
          .future;
      expect(out.sha, data.sha);
      expect(out.questions.length, 40);
    });
  });
}
