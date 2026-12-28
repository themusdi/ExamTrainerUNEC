import 'dart:async';
import 'dart:io';

import 'package:exam_trainer/core/result.dart';
import 'package:exam_trainer/services/import_service.dart';
import 'package:exam_trainer/services/task_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../m5_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PdfImportService', () {
    late M5Env env;
    setUp(() async => env = await M5Env.create(prefix: 'm5_imp_'));
    tearDown(() async => env.dispose());

    String sample() => M5Env.fixturePath('sample_40.pdf');
    String azeri() => M5Env.fixturePath('azerbaijani.pdf');

    test(
      'single PDF imports, selects the new id and returns the toast message',
      () async {
        final outcome = await env.state.importService!.importPaths([sample()]);
        expect(outcome.errors, isEmpty);
        expect(outcome.lines, ['"sample_40" added - 40 questions found.']);
        expect(outcome.toast, '"sample_40" added - 40 questions found.');
        expect(outcome.showsInfoDialog, isFalse);
        expect(outcome.showsErrorDialog, isFalse);
        expect(outcome.newPdfId, isNotNull);
        final pdfs = await env.db.pdfDao.listPdfs();
        expect(pdfs.length, 1);
        expect(pdfs.single.id, outcome.newPdfId);
        expect(pdfs.single.qCount, 40);
        expect(env.state.tasks.busy, isFalse);
        expect(env.state.tasks.label, '');
      },
    );

    test('empty path list does nothing', () async {
      final outcome = await env.state.importService!.importPaths(['', '']);
      expect(outcome.lines, isEmpty);
      expect(outcome.errors, isEmpty);
      expect(outcome.newPdfId, isNull);
      expect(outcome.toast, isNull);
      expect(await env.db.pdfDao.listPdfs(), isEmpty);
    });

    test('multiple PDFs return the Import finished message', () async {
      final outcome = await env.state.importService!.importPaths([
        sample(),
        azeri(),
      ]);
      expect(outcome.errors, isEmpty);
      expect(outcome.lines.length, 2);
      expect(outcome.lines[0], '"sample_40" added - 40 questions found.');
      expect(outcome.lines[1], startsWith('"azerbaijani" added - '));
      expect(outcome.showsInfoDialog, isTrue);
      expect(outcome.infoMessage, outcome.lines.join('\n'));
      expect(outcome.newPdfId, (await env.db.pdfDao.listPdfs()).first.id);
      expect((await env.db.pdfDao.listPdfs()).length, 2);
    });

    test('duplicate content is reported and reuses the existing row', () async {
      final first = await env.state.importService!.importPaths([sample()]);
      final second = await env.state.importService!.importPaths([sample()]);
      expect(second.errors, isEmpty);
      expect(second.lines, ['"sample_40" is already in the library.']);
      expect(second.toast, '"sample_40" is already in the library.');
      expect(second.newPdfId, first.newPdfId);
      expect((await env.db.pdfDao.listPdfs()).length, 1);
    });

    test(
      'non-PDF error is collected and successful files still register',
      () async {
        final bad = File(p.join(env.dir.path, 'broken.pdf'))
          ..writeAsStringSync('this is not a PDF');
        final outcome = await env.state.importService!.importPaths([
          bad.path,
          sample(),
        ]);
        expect(outcome.errors.length, 1);
        expect(outcome.errors.single, startsWith('broken.pdf:\n'));
        expect(outcome.lines, ['"sample_40" added - 40 questions found.']);
        expect(outcome.showsErrorDialog, isTrue);
        expect(outcome.showsInfoDialog, isFalse);
        expect(outcome.toast, isNull);
        expect(
          outcome.errorMessage,
          '${outcome.errors.single}\n\n${outcome.lines.single}',
        );
        expect(outcome.newPdfId, isNotNull);
        expect((await env.db.pdfDao.listPdfs()).length, 1);
      },
    );

    test(
      'all failed files produce an error dialog with no registered PDF',
      () async {
        final bad1 = File(p.join(env.dir.path, 'bad1.pdf'))
          ..writeAsStringSync('nope');
        final bad2 = File(p.join(env.dir.path, 'bad2.pdf'))
          ..writeAsStringSync('nope');
        final outcome = await env.state.importService!.importPaths([
          bad1.path,
          bad2.path,
        ]);
        expect(outcome.errors.length, 2);
        expect(outcome.errors[0], startsWith('bad1.pdf:\n'));
        expect(outcome.errors[1], startsWith('bad2.pdf:\n'));
        expect(outcome.lines, isEmpty);
        expect(outcome.newPdfId, isNull);
        expect(outcome.showsErrorDialog, isTrue);
        expect(outcome.errorMessage, outcome.errors.join('\n\n'));
        expect(await env.db.pdfDao.listPdfs(), isEmpty);
      },
    );

    test(
      'cancelling the task rejects with CancelledError and registers nothing',
      () async {
        final future = env.state.importService!.importPaths([sample()]);
        env.state.tasks.cancel();
        await expectLater(future, throwsA(isA<CancelledError>()));
        expect(await env.db.pdfDao.listPdfs(), isEmpty);
        expect(env.state.tasks.busy, isFalse);
      },
    );

    test(
      'a second import while a task is active throws TaskBusyException',
      () async {
        final gate = Completer<void>();
        final blocking = env.state.tasks.start<void>(
          label: 'Busy',
          work: (progress) async {
            await gate.future;
          },
        );
        await expectLater(
          env.state.importService!.importPaths([sample()]),
          throwsA(isA<TaskBusyException>()),
        );
        gate.complete();
        await blocking.future;
        expect(env.state.tasks.busy, isFalse);
      },
    );

    test(
      'FileImportService reports that Browse is available on all targets',
      () {
        expect(FileImportService.checkBrowseAvailable(), isTrue);
      },
    );

    test('a queued fake picker returns the path list only once', () async {
      env.picker.enqueue([sample()]);
      expect(await env.picker.pickPdfPaths(), [sample()]);
      expect(await env.picker.pickPdfPaths(), isEmpty);
      expect(env.picker.calls, 2);
    });
  });
}
