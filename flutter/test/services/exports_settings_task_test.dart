import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:exam_trainer/app/app_state.dart';
import 'package:exam_trainer/core/config.dart';
import 'package:exam_trainer/core/result.dart';
import 'package:exam_trainer/data/models/exam_models.dart';
import 'package:exam_trainer/pdf/pdf_loader.dart';
import 'package:exam_trainer/pdf/pdfium_engine.dart';
import 'package:exam_trainer/pdf/pdfium_source.dart';
import 'package:exam_trainer/pdf/question_bank.dart';
import 'package:exam_trainer/services/export/clipboard_text.dart';
import 'package:exam_trainer/services/export/json_exporter.dart';
import 'package:exam_trainer/services/export/report_pdf_exporter.dart';
import 'package:exam_trainer/services/legacy_settings_importer.dart';
import 'package:exam_trainer/services/platform_service.dart';
import 'package:exam_trainer/services/settings_service.dart';
import 'package:exam_trainer/services/task_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../m3_test_utils.dart';

String pdfText(String path) {
  final extraction = PdfiumEngine.extractFile(path);
  return [
    for (final page in extraction.pages)
      for (final line in page.lines) line.text,
  ].join('\n');
}

int countMatches(String text, String needle) => needle.allMatches(text).length;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late M3Env env;
  setUp(() => env = M3Env.create('m3_est_'));
  tearDown(() => env.dispose());

  QuestionBank sampleBank() => QuestionBank(
    path: p.normalize(p.absolute('test/fixtures/pdf/sample_40.pdf')),
    questions: sampleQuestions(env),
    pdfId: 1,
    name: 'Algebra',
  );

  Session fixtureSession(QuestionBank bank) {
    final ref = readJson('test/fixtures/export/session_results.json');
    final cfg = ExamConfig.fromDict(ref['config']);
    final s = Session.create(
      bank,
      cfg,
      monotonic: () => 0.0,
      clock: () => DateTime(2026, 12, 24, 12, 0, 0),
    );
    final ans = ref['ans']! as List;
    for (var i = 0; i < ans.length; i++) {
      s.answer(i, i % 3);
    }
    s.flags.add(3);
    s.finalize();
    return s;
  }

  group('bank JSON and clipboard exports', () {
    test('bank.json is byte-identical to the Python reference', () async {
      final db = await env.openFixture('legacy_v1.db');
      addTearDown(db.close);
      final bank = sampleBank();
      addTearDown(bank.close);
      final out = p.join(env.tempDir.path, 'bank.json');
      final count = await exportBankJson(
        out,
        bank,
        'Sample',
        qstates: await db.qStateDao.qstates(1),
        now: DateTime(2026, 12, 24, 12, 0, 0),
      );
      expect(count, 40);
      final expected = File('test/fixtures/export/bank.json')
          .readAsStringSync();
      final actual = File(out).readAsStringSync();
      expect(actual, expected);
      final decoded = jsonDecode(actual) as Map;
      final q1 = (decoded['questions'] as List).first as Map;
      expect(q1['user'], {
        'favorite': true,
        'difficult': false,
        'marked': true,
        'note': 'first note',
        'times_wrong': 0,
        'times_correct': 1,
      });
      // Atomic write leaves no temp file.
      expect(File('$out.tmp').existsSync(), isFalse);
    });

    test(
      'bank JSON without qstates omits the user object and keeps Unicode',
      () async {
        final bank = sampleBank();
        addTearDown(bank.close);
        final out = p.join(env.tempDir.path, 'plain.json');
        final data = bankJsonData(
          bank,
          'Nəticə çək',
          now: DateTime(2026, 1, 2, 3, 4, 5),
        );
        expect(data['exported'], '2026-01-02T03:04:05');
        expect(data['question_count'], 40);
        final q1 = (data['questions']! as List).first as Map;
        expect(q1.containsKey('user'), isFalse);
        await exportBankJson(
          out,
          bank,
          'Nəticə çək',
          now: DateTime(2026, 1, 2, 3, 4, 5),
        );
        final text = File(out).readAsStringSync();
        expect(text, contains('"source": "Nəticə çək"'));
        expect(text, isNot(contains('\\u0259')));
        expect(pythonJsonPretty({'a': []}), '{\n  "a": []\n}');
        expect(pythonJsonPretty({}), '{}');
        expect(pythonJsonPretty([]), '[]');
        expect(pythonJsonPretty([true, null]), '[\n  true,\n  null\n]');
      },
    );

    test('clipboard results and numbers match the Python reference', () {
      final ref = readJson('test/fixtures/export/session_results.json');
      final bank = sampleBank();
      addTearDown(bank.close);
      final s = fixtureSession(bank);
      expect(
        File('test/fixtures/export/results_text.txt').readAsStringSync(),
        ref['results_text'],
      );
      expect(resultsText(s, 'Sample'), ref['results_text']);
      expect(numbersText([5, 2, 9]), ref['numbers_text']);
      expect(numbersText([]), '');
      expect(numbersText([3, 1, 3]), '1,3,3');
      // No wrong/unanswered line when everything is correct.
      final cfg = ExamConfig(pdfId: 1, mode: 'sequential', pool: [1], count: 1);
      final one = Session.create(
        bank,
        cfg,
        monotonic: () => 0.0,
        clock: () => DateTime(2026, 1, 1, 0, 0, 0),
      );
      one.answer(0, 1);
      one.finalize();
      expect(
        resultsText(one, 'X'),
        'Exam Trainer - X\nSequential mode   00:00\n'
        'Score: 1 / 1 (100.0%)\nCorrect 1   Wrong 0   Unanswered 0',
      );
    });
  });

  group('PDF report', () {
    test('PNG encoder writes a valid RGBA image', () {
      final bitmap = PdfBitmap(
        width: 2,
        height: 1,
        rgba: Uint8List.fromList([255, 0, 0, 255, 0, 255, 0, 128]),
      );
      final png = encodePngRgba(bitmap);
      expect(png.sublist(0, 8), [
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
      ]);
      expect(png.sublist(12, 16), ascii.encode('IHDR'));
      expect(png.sublist(16, 20), [0, 0, 0, 2]);
      expect(png.sublist(20, 24), [0, 0, 0, 1]);
      expect(png.sublist(png.length - 8, png.length - 4), ascii.encode('IEND'));
    });

    test(
      'full report contains all sections, selections, notes and footer',
      () async {
        final bank = sampleBank();
        addTearDown(bank.close);
        final s = fixtureSession(bank);
        final out = p.join(env.tempDir.path, 'report.pdf');
        final progress = <(double, String)>[];
        final pages = await ReportPdfExporter.exportResultsPdf(
          out,
          s,
          {
            'pdf_name': 'Sample',
            'finished': '2026-12-24T12:00:00',
            'summary': s.summary().toMap(),
          },
          notes: {2: 'Remember formula', 4: 'Marked note'},
          progress: (f, t) => progress.add((f, t)),
        );
        expect(pages, greaterThanOrEqualTo(1));
        expect(progress.first.$1, 0.0);
        expect(progress.first.$2, 'Question 1 / 14');
        expect(progress.last, (1.0, 'Done'));
        expect(File(out).lengthSync(), greaterThan(1000));
        expect(PdfiumEngine.pageCountFile(out), pages);
        // PDFium's text stream has synthetic spaces with zero width, which the
        // M2 extractor drops to match pdfplumber; compare with spaces removed.
        final flat = pdfText(out).replaceAll(RegExp(r'\s+'), '');
        expect(flat, contains('Examresults'));
        expect(flat, contains('Sample'));
        expect(flat, contains('Sequentialmode'));
        expect(flat, contains('2026-12-2412:00'));
        expect(flat, contains('5/14correct'));
        expect(flat, contains('35.7%'));
        expect(flat, contains('Correct5'));
        expect(flat, contains('Wrong9'));
        expect(flat, contains('Unanswered0'));
        expect(countMatches(flat, 'Question#'), 14);
        expect(flat, contains('Question#1'));
        expect(flat, contains('Question#4'));
        expect(flat, contains('(marked)'));
        expect(flat, contains('correctanswer'));
        expect(flat, contains('youranswer-correct'));
        expect(flat, contains('youranswer'));
        expect(flat, contains('Note:Rememberformula'));
        expect(flat, contains('Note:Markednote'));
        expect(flat, contains('ExamTrainer'));
        expect(flat, contains('Page1/$pages'));
        expect(flat, contains('A'));
        expect(flat, contains('B'));
      },
    );

    test('wrong and marked filters select the right questions', () async {
      final bank = sampleBank();
      addTearDown(bank.close);
      final s = fixtureSession(bank);
      final wrongOut = p.join(env.tempDir.path, 'wrong.pdf');
      await ReportPdfExporter.exportResultsPdf(wrongOut, s, {
        'pdf_name': 'Algebra',
      }, which: 'wrong');
      final wrongText = pdfText(wrongOut).replaceAll(RegExp(r'\s+'), '');
      expect(wrongText, contains('Showingonlywrongandunansweredquestions.'));
      expect(countMatches(wrongText, 'Question#'), 9);

      final markedOut = p.join(env.tempDir.path, 'marked.pdf');
      await ReportPdfExporter.exportResultsPdf(markedOut, s, {
        'pdf_name': 'Algebra',
      }, which: 'marked');
      final markedText = pdfText(markedOut).replaceAll(RegExp(r'\s+'), '');
      expect(markedText, contains('Showingonlyquestionsmarkedforreview.'));
      expect(countMatches(markedText, 'Question#'), 1);
      expect(markedText, contains('Question#4'));

      final noneOut = p.join(env.tempDir.path, 'none.pdf');
      final s2 = Session.create(
        bank,
        ExamConfig(pdfId: 1, mode: 'sequential', pool: [1], count: 1),
        monotonic: () => 0.0,
        clock: () => DateTime(2026, 1, 1, 0, 0, 0),
      );
      s2.finalize();
      await ReportPdfExporter.exportResultsPdf(noneOut, s2, {
        'pdf_name': 'Empty',
        'finished': '2026-01-01T00:00',
      }, which: 'marked');
      final noneText = pdfText(noneOut).replaceAll(RegExp(r'\s+'), '');
      expect(noneText, contains('Noquestionstoshow.'));
    });

    test('progress cancellation aborts without writing the report', () async {
      final bank = sampleBank();
      addTearDown(bank.close);
      final s = fixtureSession(bank);
      final out = p.join(env.tempDir.path, 'cancel.pdf');
      await expectLater(
        ReportPdfExporter.exportResultsPdf(out, s, {
          'pdf_name': 'Sample',
        }, progress: (f, t) => throw const CancelledError()),
        throwsA(isA<CancelledError>()),
      );
      expect(File(out).existsSync(), isFalse);
    });

    test('Azerbaijani glyphs are embedded and extractable', () async {
      final path = p.normalize(p.absolute('test/fixtures/pdf/azerbaijani.pdf'));
      final questions = loadQuestions(path, fileSha256(path), env.cacheDir);
      final bank = QuestionBank(
        path: path,
        questions: questions,
        pdfId: 1,
        name: 'AZƏRBAYCAN',
      );
      addTearDown(bank.close);
      final s = Session.create(
        bank,
        ExamConfig(
          pdfId: 1,
          mode: 'sequential',
          pool: bank.numbers,
          count: bank.numbers.length,
        ),
        monotonic: () => 0.0,
        clock: () => DateTime(2026, 1, 1, 0, 0, 0),
      );
      final firstPlain = bank.plain(s.ids.first);
      final firstText = firstPlain['text']! as String;
      s.answer(0, 0);
      s.finalize();
      final out = p.join(env.tempDir.path, 'az.pdf');
      await ReportPdfExporter.exportResultsPdf(out, s, {
        'pdf_name': 'AZƏRBAYCAN DİLİ',
        'finished': '2026-01-01T00:00',
      });
      final flat = pdfText(out).replaceAll(RegExp(r'\s+'), '');
      expect(flat, contains('AZƏRBAYCANDİLİ'));
      // Check a distinctive snippet of the first question text.
      final words = firstText.split(RegExp(r'\s+')).where((w) => w.length > 3);
      expect(words, isNotEmpty);
      final snippet = words.take(2).join();
      expect(flat, contains(snippet));
      expect(flat, anyOf(contains('ə'), contains('Ə')));
    });

    test('report with pictures renders without failing', () async {
      final path = p.normalize(
        p.absolute('test/fixtures/pdf/images_formulas.pdf'),
      );
      final questions = loadQuestions(path, fileSha256(path), env.cacheDir);
      final bank = QuestionBank(path: path, questions: questions, pdfId: 1);
      addTearDown(bank.close);
      final s = Session.create(
        bank,
        ExamConfig(
          pdfId: 1,
          mode: 'sequential',
          pool: bank.numbers,
          count: bank.numbers.length,
        ),
        monotonic: () => 0.0,
        clock: () => DateTime(2026, 1, 1, 0, 0, 0),
      );
      s.finalize();
      final out = p.join(env.tempDir.path, 'images.pdf');
      final pages = await ReportPdfExporter.exportResultsPdf(out, s, {
        'pdf_name': 'Images',
        'finished': '2026-01-01T00:00',
      });
      expect(pages, greaterThanOrEqualTo(1));
      expect(File(out).lengthSync(), greaterThan(1000));
      final flat = pdfText(out).replaceAll(RegExp(r'\s+'), '');
      expect(flat, contains('Examresults'));
      expect(flat, contains('Images'));
    });
  });

  group('settings and legacy import', () {
    test(
      'SettingsService merges defaults, stored values and unknowns',
      () async {
        final db = await env.openFixture('legacy_v1.db');
        addTearDown(db.close);
        final s = await SettingsService.open(db);
        expect(s.values['theme'], 'dark');
        expect(s.values['font_size'], 14);
        expect(s.values['default_count'], 25);
        expect(s.values['default_shuffle'], true);
        expect(s.values['default_mode'], 'practice');
        expect(s.values['last_range'], '1,5-10');
        expect(s.values['legacy_imported'], false);
        expect(s.values['custom_flag'], {
          'keep': [1, 2],
          'unicode': 'café',
        });
        expect(s.values.containsKey('broken'), isFalse);
        expect(s.theme, 'dark');
        expect(s.fontSize, 14);
        expect(s.defaultCount, 25);
        expect(s.defaultMode, 'practice');
        expect(s.lastRange, '1,5-10');
        expect(s.autosaveSessions, false);
        expect(s.fullscreenExams, true);
        expect(s.confirmFinish, false);
        expect(s.defaultShuffle, true);
        expect(s.seenHelp, true);
        expect(s.lastPdfId, 1);
        expect(s.legacyImported, false);
        expect(s.get('missing'), isNull);
        expect(s.get('missing', fallback: 'x'), 'x');
        // Unknown stored key is readable.
        expect(s.get('custom_flag'), {
          'keep': [1, 2],
          'unicode': 'café',
        });
        // Broken JSON row is still in the file untouched.
        final broken = await db.queryOne(
          "SELECT value FROM settings WHERE key='broken'",
        );
        expect(broken!['value'], 'not json');

        await s.set('new_key', {
          'text': 'café',
          'list': [1, true],
        });
        await s.set('theme', 'light');
        expect(s.get('theme'), 'light');
        final raw = await db.queryOne(
          "SELECT value FROM settings WHERE key='new_key'",
        );
        expect(raw!['value'], '{"text": "caf\\u00e9", "list": [1, true]}');
        final reopened = await SettingsService.open(db);
        expect(reopened.get('new_key'), {
          'text': 'café',
          'list': [1, true],
        });
        expect(reopened.theme, 'light');
        expect(reopened.get('custom_flag'), {
          'keep': [1, 2],
          'unicode': 'café',
        });
        final brokenAfter = await db.queryOne(
          "SELECT value FROM settings WHERE key='broken'",
        );
        expect(brokenAfter!['value'], 'not json');
      },
    );

    test('fresh database uses exact AppConfig defaults', () async {
      final db = await env.openFresh();
      addTearDown(db.close);
      final s = await SettingsService.open(db);
      expect(s.values, AppConfig.defaultSettings);
      expect(s.theme, 'light');
      expect(s.fontSize, 12);
      expect(s.fullscreenExams, false);
      expect(s.confirmFinish, true);
      expect(s.defaultMode, 'standard');
      expect(s.defaultCount, 30);
      expect(s.defaultShuffle, false);
      expect(s.autosaveSessions, true);
      expect(s.seenHelp, false);
      expect(s.lastPdfId, isNull);
      expect(s.lastRange, '');
      expect(s.legacyImported, false);
      await s.reload();
      expect(s.values, AppConfig.defaultSettings);
    });

    test('typed getters sanitise bad stored value types', () async {
      final db = await env.openFresh();
      addTearDown(db.close);
      final s = await SettingsService.open(db);
      await s.set('theme', 'neon');
      await s.set('font_size', 100);
      await s.set('fullscreen_exams', 1);
      await s.set('default_mode', 42);
      await s.set('default_count', 'many');
      await s.set('last_pdf_id', 'x');
      await s.set('last_range', false);
      expect(s.theme, 'light');
      expect(s.fontSize, 20);
      expect(s.fullscreenExams, true);
      expect(s.defaultMode, 'standard');
      expect(s.defaultCount, 30);
      expect(s.lastPdfId, isNull);
      expect(s.lastRange, '');
      await s.set('font_size', 1);
      expect(s.fontSize, 9);
    });

    test(
      'legacy v1 settings file imports once using the Python mapping',
      () async {
        final legacyFile = File('test/fixtures/settings/legacy_v1.json');
        final before = legacyFile.readAsBytesSync();
        final db = await env.openFresh();
        addTearDown(db.close);
        final s = await SettingsService.open(db);
        final result = await importLegacySettings(s, legacyFile: legacyFile);
        expect(result.imported, isTrue);
        expect(result.skipped, isFalse);
        expect(result.legacyFile, '/tmp/Legacy exam.pdf');
        expect(result.legacyFilePath, '/tmp/Legacy exam.pdf');
        expect(s.get('theme'), 'dark');
        expect(s.get('default_count'), 25);
        expect(s.get('default_shuffle'), true);
        expect(s.get('last_range'), '1,5-10');
        expect(s.get('seen_help'), false);
        expect(s.get('default_mode'), 'practice');
        expect(s.get('legacy_imported'), true);
        expect(s.values.containsKey('unknown_key'), isFalse);
        expect(legacyFile.readAsBytesSync(), before); // file left alone

        final second = await importLegacySettings(s, legacyFile: legacyFile);
        expect(second.imported, isFalse);
        expect(second.skipped, isTrue);
        expect(second.legacyFile, isNull);
      },
    );

    test(
      'missing or malformed legacy file still marks the import done',
      () async {
        for (final content in [null, '{bad', '[1, 2, 3]', '"text"']) {
          final localEnv = M3Env.create('m3_legacy_');
          addTearDown(localEnv.dispose);
          final db = await localEnv.openFresh();
          addTearDown(db.close);
          final s = await SettingsService.open(db);
          String? path;
          if (content != null) {
            path = p.join(
              localEnv.tempDir.path,
              'legacy_${content.hashCode}.json',
            );
            File(path).writeAsStringSync(content);
          } else {
            path = p.join(localEnv.tempDir.path, 'missing_legacy.json');
          }
          final result = await importLegacySettings(s, legacyPath: path);
          expect(result.imported, isTrue);
          expect(result.legacyFile, isNull);
          expect(s.get('legacy_imported'), true);
          expect(s.get('default_count'), 30);
          expect(s.get('theme'), 'light');
          expect(s.get('default_mode'), 'standard');
        }
      },
    );

    test(
      'legacy conversion errors skip the field and convert Python truthiness',
      () async {
        final db = await env.openFresh();
        addTearDown(db.close);
        final s = await SettingsService.open(db);
        final path = p.join(env.tempDir.path, 'legacy_odd.json');
        File(path).writeAsStringSync(
          jsonEncode({
            'dark': 0,
            'count': '12.0',
            'shuffle': null,
            'range': 12,
            'seen_help': 1,
            'practice': false,
            'file': null,
          }),
        );
        final result = await importLegacySettings(s, legacyPath: path);
        expect(result.imported, isTrue);
        expect(result.legacyFile, isNull);
        expect(s.get('theme'), 'light');
        // Python int('12.0') fails, so the field is skipped; default stays 30.
        expect(s.get('default_count'), 30);
        expect(s.get('default_shuffle'), false);
        expect(s.get('last_range'), '12'); // Python str(12)
        expect(s.get('seen_help'), true);
        expect(s.get('default_mode'), 'standard');
        expect(s.get('legacy_imported'), true);
      },
    );

    test('an already imported database does not read the file again', () async {
      final db = await env.openFixture('legacy_v1.db');
      addTearDown(db.close);
      final s = await SettingsService.open(db);
      await s.set('legacy_imported', true);
      await s.set('theme', 'light');
      final result = await importLegacySettings(
        s,
        legacyFile: File('test/fixtures/settings/legacy_v1.json'),
      );
      expect(result.skipped, isTrue);
      expect(s.get('theme'), 'light');
      expect(s.get('default_count'), 25);
    });

    test('AppState.fromSettings loads and persists theme/font size', () async {
      final db = await env.openFixture('legacy_v1.db');
      addTearDown(db.close);
      final s = await SettingsService.open(db);
      final state = AppState.fromSettings(s);
      expect(state.theme, 'dark');
      expect(state.fontSize, 14);
      state.setTheme('light');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      state.toggleTheme();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      state.setFontSize(99);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(s.get('theme'), 'dark');
      expect(s.get('font_size'), 20);
      final reopened = await SettingsService.open(db);
      expect(reopened.theme, 'dark');
      expect(reopened.fontSize, 20);
      // Font size bounds.
      expect(state.setFontSize(5), isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(s.get('font_size'), 9);
      expect(state.setFontSize(9), isFalse);
    });
  });

  group('TaskService and platform helpers', () {
    test('run delivers progress, result and errors', () async {
      final progress = <String>[];
      final errors = <Object>[];
      int? done;
      final result = await TaskService()
          .run<int>(
            work: (p) async {
              for (var i = 1; i <= 10; i++) {
                await Future<void>.delayed(const Duration(milliseconds: 6));
                p(i / 10, 'step $i');
              }
              return 42;
            },
            onProgress: (f, t) => progress.add('$f:$t'),
            onDone: (v) => done = v,
            onError: errors.add,
          )
          .future;
      expect(result, 42);
      expect(done, 42);
      expect(errors, isEmpty);
      expect(progress, contains('1.0:step 10'));
      final err = await TaskService()
          .run<int>(work: (p) => throw StateError('boom'), onError: errors.add)
          .future
          .then<Object?>((v) => v, onError: (Object e) => e);
      expect(err, isA<StateError>());
      expect(errors, hasLength(1));
    });

    test('run cancellation prevents done/error callbacks and throws', () async {
      final progress = <String>[];
      final done = <int>[];
      final errors = <Object>[];
      var cancelled = 0;
      late TaskHandle<int> handle;
      final firstProgress = Completer<void>();
      handle = TaskService().run<int>(
        work: (p) async {
          p(1.0, 'first');
          await firstProgress.future;
          for (var i = 0; i < 100; i++) {
            p(i / 100, 'more');
            await Future<void>.delayed(const Duration(milliseconds: 5));
          }
          return 7;
        },
        onProgress: (f, t) {
          progress.add(t);
          if (!firstProgress.isCompleted) firstProgress.complete();
        },
        onDone: done.add,
        onError: errors.add,
        onCancel: () => cancelled++,
      );
      await firstProgress.future;
      handle.cancel();
      expect(handle.task.cancelled, isTrue);
      await expectLater(handle.future, throwsA(isA<CancelledError>()));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(done, isEmpty);
      expect(errors, isEmpty);
      expect(cancelled, 1);
      expect(progress, ['first']);
    });

    test('runIsolate runs work in a worker with progress and result', () async {
      final progress = <String>[];
      final done = <int>[];
      Object? error;
      final value = await TaskService()
          .runIsolate<int>(
            op: 'slowProgress',
            args: {'steps': 6, 'delayMs': 5, 'result': 123},
            decode: (v) => v! as int,
            onProgress: (f, t) => progress.add('${f.toStringAsFixed(2)}:$t'),
            onDone: done.add,
            onError: (e) => error = e,
          )
          .future;
      expect(value, 123);
      expect(done, [123]);
      expect(error, isNull);
      expect(progress, isNotEmpty);
      expect(progress.last, '1.00:step 6 / 6');
    });

    test(
      'runIsolate cancellation stops the worker and reports cancellation once',
      () async {
        final done = <int>[];
        final errors = <Object>[];
        var cancelled = 0;
        final first = Completer<void>();
        final handle = TaskService().runIsolate<int>(
          op: 'slowProgress',
          args: {'steps': 200, 'delayMs': 20, 'result': 9},
          decode: (v) => v! as int,
          onProgress: (f, t) {
            if (!first.isCompleted) first.complete();
          },
          onDone: done.add,
          onError: errors.add,
          onCancel: () => cancelled++,
        );
        await first.future;
        handle.cancel();
        handle.cancel(); // idempotent
        await expectLater(handle.future, throwsA(isA<CancelledError>()));
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(done, isEmpty);
        expect(errors, isEmpty);
        expect(cancelled, 1);
      },
    );

    test('runIsolate propagates errors from the worker', () async {
      Object? seen;
      final handle = TaskService().runIsolate<int>(
        op: 'noSuchOp',
        decode: (v) => v! as int,
        onError: (e) => seen = e,
      );
      await expectLater(handle.future, throwsA(isA<Exception>()));
      expect(seen, isA<Exception>());
      expect(handle.task.cancelled, isFalse);
    });

    test(
      'PlatformService opens folders with platform-specific commands',
      () async {
        final calls = <String>[];
        var started = '';
        final win = PlatformService(
          platform: 'windows',
          startfile: (path) async => started = path,
        );
        await win.openFolder(r'C:\data');
        expect(started, r'C:\data');

        final mac = PlatformService(
          platform: 'macos',
          run: (exe, args) async {
            calls.add('$exe ${args.join(' ')}');
            return ProcessResult(1, 0, '', '');
          },
        );
        await mac.openFolder('/Users/me/data');
        expect(calls.last, 'open /Users/me/data');

        final linux = PlatformService(
          platform: 'linux',
          run: (exe, args) async {
            calls.add('$exe ${args.join(' ')}');
            return ProcessResult(1, 0, '', '');
          },
        );
        await linux.openFolder('/home/me/data');
        expect(calls.last, 'xdg-open /home/me/data');

        final failing = PlatformService(
          platform: 'linux',
          run: (exe, args) async => ProcessResult(1, 3, '', 'cannot open'),
        );
        await expectLater(
          failing.openFolder('/nope'),
          throwsA(isA<ProcessException>()),
        );
      },
    );
  });
}
