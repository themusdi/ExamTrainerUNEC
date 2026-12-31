// Parity tests for the non-legacy format profiles against Python-generated
// references in `test/fixtures/reference_format`.
import 'dart:convert';
import 'dart:io';

import 'package:exam_trainer/pdf/pdf_format.dart';
import 'package:exam_trainer/pdf/pdf_models.dart';
import 'package:exam_trainer/pdf/pdf_parser.dart';
import 'package:exam_trainer/pdf/pdfium_engine.dart';
import 'package:flutter_test/flutter_test.dart';

List<String> _texts(List<PdfItem> items) => [
  for (final it in items)
    if (it is PdfTextItem) it.text,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  PdfiumEngine.ensureInitialized();

  final refDir = Directory('test/fixtures/reference_format');
  final pdfDir = Directory('test/fixtures/pdf');
  final refFiles =
      refDir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  test('format reference fixtures exist', () {
    expect(refFiles, isNotEmpty);
  });

  test('legacy bullet-only fixture is rejected with a specific error', () {
    final pdf = File('test/fixtures/pdf/legacy_bullets_without_correct.pdf');
    expect(pdf.existsSync(), isTrue);
    final extraction = PdfiumEngine.extractFile(pdf.path);
    final items = collectItems(extraction);
    expect(
      () => parseQuestions(items),
      throwsA(
        isA<PdfFormatException>().having(
          (e) => e.message,
          'message',
          allOf(contains('legacy bullet'), contains('empty answer key')),
        ),
      ),
    );
  });

  for (final refFile in refFiles) {
    final name = refFile.uri.pathSegments.last.replaceAll('.json', '');
    test('format parity fixture: $name', () {
      final ref =
          jsonDecode(refFile.readAsStringSync()) as Map<String, Object?>;
      final pdf = File('${pdfDir.path}/$name.pdf');
      expect(pdf.existsSync(), isTrue, reason: 'missing fixture ${pdf.path}');

      final extraction = PdfiumEngine.extractFile(pdf.path);
      final items = collectItems(extraction);
      final profile = (ref['profile'] as Map?)?['profile'];
      final List<PdfQuestion> questions;
      if (profile == 'legacy') {
        final result = parseQuestions(items);
        expect(result.profile['profile'], 'legacy', reason: name);
        questions = result.questions;
      } else {
        final result = detectAndGroup(items);
        expect(result, isNotNull, reason: '$name: no format detected');
        questions = result!.questions;
      }

      final refQuestions = ref['questions']! as List<Object?>;
      expect(questions.length, refQuestions.length, reason: 'question count');
      for (var qi = 0; qi < refQuestions.length; qi++) {
        final rq = refQuestions[qi]! as Map<String, Object?>;
        final gq = questions[qi];
        expect(gq.num, rq['num'], reason: 'questions[$qi].num');
        expect(
          _texts(gq.stem),
          _texts([
            for (final it in (rq['stem']! as List<Object?>))
              _itemFromRef(it! as Map<String, Object?>),
          ]),
          reason: 'questions[$qi].stem',
        );
        final rOpts = rq['opts']! as List<Object?>;
        expect(gq.opts.length, rOpts.length, reason: 'questions[$qi].opts');
        for (var oi = 0; oi < rOpts.length; oi++) {
          final ro = rOpts[oi]! as Map<String, Object?>;
          expect(gq.opts[oi].correct, ro['correct']);
          expect(
            _texts(gq.opts[oi].items),
            _texts([
              for (final it in (ro['items']! as List<Object?>))
                _itemFromRef(it! as Map<String, Object?>),
            ]),
          );
        }
      }
      expect([for (final q in questions) fingerprint(q)], ref['fingerprints']);
    });
  }
}

PdfItem _itemFromRef(Map<String, Object?> it) {
  if (it['k'] == 't') {
    return PdfTextItem(
      page: (it['p']! as num).toInt(),
      top: (it['top']! as num).toDouble(),
      bottom: (it['bot']! as num).toDouble(),
      x0: (it['x0']! as num).toDouble(),
      x1: (it['x1']! as num).toDouble(),
      text: it['text']! as String,
      maxx: (it['maxx']! as num).toDouble(),
    );
  }
  return PdfImageItem(
    page: (it['p']! as num).toInt(),
    top: (it['top']! as num).toDouble(),
    bottom: (it['bot']! as num).toDouble(),
    x0: (it['x0']! as num).toDouble(),
    x1: (it['x1']! as num).toDouble(),
  );
}
