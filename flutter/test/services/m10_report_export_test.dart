import 'dart:io';

import 'package:exam_trainer/data/models/exam_models.dart';
import 'package:exam_trainer/pdf/pdf_loader.dart';
import 'package:exam_trainer/pdf/pdfium_engine.dart';
import 'package:exam_trainer/pdf/question_bank.dart';
import 'package:exam_trainer/services/export/report_pdf_exporter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../m3_test_utils.dart';

/// M10 report export parity checks (see M10_FINAL_REPORT.md for the manual
/// Python raster report comparison; this test locks the Flutter report's
/// structure, page size, embedded fonts, content order and glyphs).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late M3Env env;
  setUp(() => env = M3Env.create('m10_report_'));
  tearDown(() => env.dispose());

  test('report structure, page size, fonts and Azerbaijani glyphs', () async {
    final bank = QuestionBank(
      path: p.normalize(p.absolute('test/fixtures/pdf/sample_40.pdf')),
      questions: sampleQuestions(env),
      pdfId: 1,
      name: 'Algebra',
    );
    addTearDown(bank.close);
    final ref = readJson('test/fixtures/export/session_results.json');
    final s = Session.create(
      bank,
      ExamConfig.fromDict(ref['config']),
      monotonic: () => 0.0,
      clock: () => DateTime(2026, 12, 24, 12, 0, 0),
    );
    for (var i = 0; i < 14; i++) {
      s.answer(i, i % 3);
    }
    s.flags.add(3);
    s.finalize();
    final out =
        Platform.environment['M10_REPORT_OUT'] ??
        p.join(env.tempDir.path, 'report.pdf');
    Directory(p.dirname(out)).createSync(recursive: true);
    final pages = await ReportPdfExporter.exportResultsPdf(
      out,
      s,
      {
        'pdf_name': 'Sample',
        'finished': '2026-12-24T12:00:00',
        'summary': s.summary().toMap(),
      },
      notes: {2: 'Remember formula', 4: 'Marked note'},
    );
    expect(pages, greaterThanOrEqualTo(2));
    final bytes = File(out).readAsBytesSync();
    final raw = String.fromCharCodes(bytes);
    // Page dimensions: A4 at 150 dpi (1240x1754 px -> 595.2x841.92 pt).
    expect(raw, contains('/MediaBox[0 0 595.2 841.92]'));
    // Bundled Noto Sans Regular/Bold embedded in the report.
    expect(raw, contains('/BaseFont/NotoSans-Regular'));
    expect(raw, contains('/BaseFont/NotoSans-Bold'));
    expect(raw, contains('/Title(Exam results)'));
    final flat = PdfiumEngine.extractFile(out).pages
        .expand((page) => page.lines)
        .map((line) => line.text)
        .join('\n')
        .replaceAll(RegExp(r'\s+'), '');
    // Order: title, PDF name, summary, then questions 1..14 in order.
    final markers = [
      'Examresults',
      'Sample',
      'Sequentialmode',
      '2026-12-2412:00',
      '5/14correct',
      '35.7%',
      'Correct5',
      'Wrong9',
      'Unanswered0',
      'Question#1',
      'Question#4-Wrong(marked)',
      'Question#14',
    ];
    var last = -1;
    for (final marker in markers) {
      final pos = flat.indexOf(marker);
      expect(
        pos,
        greaterThan(last),
        reason: 'missing or out of order: $marker',
      );
      last = pos;
    }
    expect(flat, contains('Note:Rememberformula'));
    expect(flat, contains('Note:Markednote'));
    expect(flat, contains('youranswer-correct'));
    expect(flat, contains('correctanswer'));
    expect(flat, contains('ExamTrainer'));
    expect(flat, contains('Page1/$pages'));
  });

  test('Azerbaijani report text is embedded and extractable', () async {
    final bank = QuestionBank(
      path: p.normalize(p.absolute('test/fixtures/pdf/sample_40.pdf')),
      questions: sampleQuestions(env),
      pdfId: 1,
      name: 'AZƏRBAYCAN DİLİ',
    );
    addTearDown(bank.close);
    final s = Session.create(
      bank,
      ExamConfig(pdfId: 1, mode: 'sequential', pool: [1, 2, 3], count: 3),
      monotonic: () => 0.0,
      clock: () => DateTime(2026, 1, 1, 0, 0, 0),
    );
    s.answer(0, 0);
    s.finalize();
    final out = p.join(env.tempDir.path, 'az.pdf');
    await ReportPdfExporter.exportResultsPdf(out, s, {
      'pdf_name': 'AZƏRBAYCAN DİLİ',
      'finished': '2026-01-01T00:00',
    });
    final flat = PdfiumEngine.extractFile(out).pages
        .expand((page) => page.lines)
        .map((line) => line.text)
        .join('\n')
        .replaceAll(RegExp(r'\s+'), '');
    expect(flat, contains('AZƏRBAYCANDİLİ'));
  });

  test('report with images, wrong filter and Azerbaijani/symbol/emoji/math note embeds fallback fonts and keeps order', () async {
    final path = p.normalize(
      p.absolute('test/fixtures/pdf/images_formulas.pdf'),
    );
    final bank = QuestionBank(
      path: path,
      questions: loadQuestions(path, fileSha256(path), env.cacheDir),
      pdfId: 1,
      name: 'Riyaziyyat və məntiq',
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
      clock: () => DateTime(2026, 1, 2, 3, 4, 5),
    );
    // Mix correct and wrong answers; flags exercise the marked filter too.
    for (var i = 0; i < s.ids.length; i++) {
      final opts = bank.q[s.ids[i]]!.opts;
      final correctIndex = opts.indexWhere((o) => o.correct);
      s.answer(i, i.isEven ? correctIndex : (correctIndex + 1) % opts.length);
    }
    s.flags.add(0);
    s.finalize();
    final out =
        Platform.environment['RC1_EXPORT_MULTI_OUT'] ??
        p.join(env.tempDir.path, 'multi.pdf');
    Directory(p.dirname(out)).createSync(recursive: true);
    const note = 'Qeyd: ə ğ ı İ ö ş ü ç — ✔ ✘ ⚑ ★ 😀 ∑ √ ≤';
    final pages = await ReportPdfExporter.exportResultsPdf(
      out,
      s,
      {
        'pdf_name': 'Riyaziyyat və məntiq',
        'finished': '2026-01-02T03:04:00',
        'summary': s.summary().toMap(),
      },
      which: 'wrong',
      notes: {
        for (var i = 0; i < s.ids.length; i++)
          if (s.status(i) != 'correct') s.ids[i]: note,
        s.ids.last: 'Son qeyd: ∑ √ ≤ 😀',
      },
    );
    expect(pages, greaterThanOrEqualTo(1));
    final raw = String.fromCharCodes(File(out).readAsBytesSync());
    expect(raw, contains('/MediaBox[0 0 595.2 841.92]'));
    expect(raw, contains('/Title(Exam results)'));
    expect(raw, contains('/BaseFont/NotoSans-Regular'));
    expect(
      raw,
      anyOf(
        contains('/BaseFont/NotoSansSymbols2'),
        contains('/BaseFont/NotoSansSymbols'),
      ),
    );
    expect(raw, contains('/BaseFont/NotoEmoji-Regular'));
    expect(raw, contains('/BaseFont/NotoSansMath-Regular'));
    final extraction = PdfiumEngine.extractFile(out);
    final flat = extraction.pages
        .expand((page) => page.lines)
        .map((line) => line.text)
        .join('\n')
        .replaceAll(RegExp(r'\s+'), '');
    expect(flat, contains('Riyaziyyatvəməntiq'));
    expect(flat, contains('Showingonlywrongandunansweredquestions.'));
    expect(flat, contains('Qeyd:əğıİöşüç'));
    expect(flat, contains('✔'));
    expect(flat, contains('★'));
    expect(flat, contains('∑'));
    expect(flat, contains('ExamTrainer'));
    // The filtered report contains only wrong/unanswered questions, in order.
    final wrongNums = <int>[];
    final correctNums = <int>[];
    for (var i = 0; i < s.ids.length; i++) {
      (s.status(i) == 'correct' ? correctNums : wrongNums).add(s.ids[i]);
    }
    expect(wrongNums, isNotEmpty);
    expect(correctNums, isNotEmpty);
    var last = -1;
    for (final n in wrongNums) {
      final marker = 'Question#$n';
      final pos = flat.indexOf(marker);
      expect(
        pos,
        greaterThan(last),
        reason: 'missing or out of order: $marker',
      );
      last = pos;
    }
    for (final n in correctNums) {
      expect(flat, isNot(contains('Question#$n')));
    }
    // The image/formula fixture report embeds at least one picture.
    expect(extraction.pages.expand((page) => page.images), isNotEmpty);
  });

  test('report embeds symbol and emoji fallback fonts for notes', () async {
    final bank = QuestionBank(
      path: p.normalize(p.absolute('test/fixtures/pdf/sample_40.pdf')),
      questions: sampleQuestions(env),
      pdfId: 1,
      name: 'Symbols',
    );
    addTearDown(bank.close);
    final s = Session.create(
      bank,
      ExamConfig(pdfId: 1, mode: 'sequential', pool: [1, 2], count: 2),
      monotonic: () => 0.0,
      clock: () => DateTime(2026, 1, 1, 0, 0, 0),
    );
    s.answer(0, 0);
    s.finalize();
    final out = p.join(env.tempDir.path, 'symbols.pdf');
    await ReportPdfExporter.exportResultsPdf(
      out,
      s,
      {'pdf_name': 'Symbols', 'finished': '2026-01-01T00:00'},
      notes: {1: 'Marks: ✔ ✘ ⚑ ★ and maths: ∑ √ ≤'},
    );
    final raw = String.fromCharCodes(File(out).readAsBytesSync());
    // The fallback fonts are embedded because the note uses their glyphs.
    expect(
      raw,
      anyOf(
        contains('/BaseFont/NotoSansSymbols2'),
        contains('/BaseFont/NotoSansSymbols'),
      ),
    );
    expect(raw, contains('/BaseFont/NotoSansMath'));
    final flat = PdfiumEngine.extractFile(out).pages
        .expand((page) => page.lines)
        .map((line) => line.text)
        .join('\n');
    expect(flat, contains('✔'));
    expect(flat, contains('★'));
    expect(flat, contains('∑'));
  });
}
