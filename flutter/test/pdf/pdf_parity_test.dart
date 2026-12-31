// Differential tests against the recorded Python/pdfplumber reference output.
//
// The reference JSON files in test/fixtures/reference were produced by the
// original Python parser (pdf_parser.py) via tool/pdf_parity/dump_reference.py.
// These tests run without Python so CI can verify the Dart/PDFium port.
import 'dart:convert';
import 'dart:io';

import 'package:exam_trainer/pdf/pdf_models.dart';
import 'package:exam_trainer/pdf/pdf_parser.dart';
import 'package:exam_trainer/pdf/pdfium_engine.dart';
import 'package:flutter_test/flutter_test.dart';

const double _coordTol = 1.0;

Map<String, Object?> _itemJson(PdfItem it) {
  if (it is PdfTextItem) {
    return {
      'k': 't',
      'p': it.page,
      'top': it.top,
      'bot': it.bottom,
      'x0': it.x0,
      'x1': it.x1,
      'text': it.text,
      'maxx': it.maxx,
      if (it.isOption) 'opt': true,
    };
  }
  return {
    'k': 'i',
    'p': it.page,
    'top': it.top,
    'bot': it.bottom,
    'x0': it.x0,
    'x1': it.x1,
  };
}

void _expectClose(
  Map<String, Object?> ref,
  Map<String, Object?> got,
  List<String> keys,
  String path,
) {
  for (final k in keys) {
    final a = ref[k];
    final b = got[k];
    expect(b, isNotNull, reason: '$path: missing $k');
    final diff = ((a as num) - (b as num)).abs();
    expect(
      diff,
      lessThanOrEqualTo(_coordTol),
      reason: '$path.$k: ref=$a got=$b',
    );
  }
}

void _compareItemStream(
  List<Object?> refItems,
  List<Object?> gotItems,
  String path,
) {
  expect(gotItems.length, refItems.length, reason: '$path: item count');
  for (var i = 0; i < refItems.length; i++) {
    final r = refItems[i]! as Map<String, Object?>;
    final g = gotItems[i]! as Map<String, Object?>;
    final p = '$path[$i]';
    expect(g['k'], r['k'], reason: '$p kind');
    expect(g['p'], r['p'], reason: '$p page');
    if (r['k'] == 't') {
      expect(g['text'], r['text'], reason: '$p text');
      expect(
        g.containsKey('opt') ? g['opt'] : null,
        r.containsKey('opt') ? r['opt'] : null,
        reason: '$p opt',
      );
      _expectClose(r, g, const ['x0', 'x1', 'top', 'bot', 'maxx'], p);
    } else {
      _expectClose(r, g, const ['x0', 'x1', 'top', 'bot'], p);
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  PdfiumEngine.ensureInitialized();

  final refDir = Directory('test/fixtures/reference');
  final pdfDir = Directory('test/fixtures/pdf');
  final refFiles =
      refDir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  test('reference fixtures exist', () {
    expect(refFiles, isNotEmpty);
  });

  test('parseQuestions keeps supported historical legacy fixtures exact', () {
    const legacyFixtures = [
      'azerbaijani',
      'form_xobject',
      'images_formulas',
      'layout_quirks',
      'mixed_fonts',
      'rotated_text',
      'rotations',
      'sample_40',
      'spacing_kerning',
      'two_columns',
      'unusual_numbering',
    ];
    for (final name in legacyFixtures) {
      final pdf = File('${pdfDir.path}/$name.pdf');
      expect(pdf.existsSync(), isTrue, reason: name);
      final items = collectItems(PdfiumEngine.extractFile(pdf.path));
      final grouped = groupQuestions(items);
      final parsed = parseQuestions(items);
      expect(parsed.profile['profile'], 'legacy', reason: name);
      expect(
        [for (final q in parsed.questions) fingerprint(q)],
        [for (final q in grouped) fingerprint(q)],
        reason: name,
      );
      for (var i = 0; i < grouped.length; i++) {
        expect(
          parsed.questions[i].opts.map((o) => o.correct).toList(),
          grouped[i].opts.map((o) => o.correct).toList(),
          reason: '$name questions[$i]',
        );
      }
    }
  });

  for (final refFile in refFiles) {
    final name = refFile.uri.pathSegments.last.replaceAll('.json', '');
    test('parity fixture: $name', () {
      final ref =
          jsonDecode(refFile.readAsStringSync()) as Map<String, Object?>;
      final pdf = File('${pdfDir.path}/$name.pdf');
      expect(pdf.existsSync(), isTrue, reason: 'missing fixture ${pdf.path}');

      final extraction = PdfiumEngine.extractFile(pdf.path);
      final items = collectItems(extraction);
      final questions = groupQuestions(items);

      final refPages = ref['pages']! as List<Object?>;
      expect(extraction.pages.length, refPages.length, reason: 'page count');
      for (var pi = 0; pi < refPages.length; pi++) {
        final rp = refPages[pi]! as Map<String, Object?>;
        final gp = extraction.pages[pi];
        final p = 'page[$pi]';
        expect(gp.rotation * 90, rp['rotation'], reason: '$p rotation');
        expect(gp.width, (rp['width']! as num).toDouble(), reason: '$p width');
        expect(
          gp.height,
          (rp['height']! as num).toDouble(),
          reason: '$p height',
        );
        var maxx = 0.0;
        var hasLines = false;
        for (final l in gp.lines) {
          if (!hasLines || l.x1 > maxx) maxx = l.x1;
          hasLines = true;
        }
        expect(
          (maxx - (rp['maxx']! as num)).abs(),
          lessThanOrEqualTo(_coordTol),
          reason: '$p maxx: ref=${rp['maxx']} got=$maxx',
        );
        final refLines = rp['lines']! as List<Object?>;
        expect(gp.lines.length, refLines.length, reason: '$p line count');
        for (var li = 0; li < refLines.length; li++) {
          final rl = refLines[li]! as Map<String, Object?>;
          final gl = gp.lines[li];
          final lp = '$p.lines[$li]';
          expect(gl.text, rl['text'], reason: '$lp text');
          _expectClose(
            rl,
            {'x0': gl.x0, 'x1': gl.x1, 'top': gl.top, 'bottom': gl.bottom},
            const ['x0', 'x1', 'top', 'bottom'],
            lp,
          );
        }
        final refImages = rp['images']! as List<Object?>;
        expect(gp.images.length, refImages.length, reason: '$p image count');
        for (var ii = 0; ii < refImages.length; ii++) {
          final ri = refImages[ii]! as Map<String, Object?>;
          final gi = gp.images[ii];
          _expectClose(
            ri,
            {'x0': gi.x0, 'x1': gi.x1, 'top': gi.top, 'bottom': gi.bottom},
            const ['x0', 'x1', 'top', 'bottom'],
            '$p.images[$ii]',
          );
        }
      }

      _compareItemStream(ref['items']! as List<Object?>, [
        for (final it in items) _itemJson(it),
      ], 'items');

      final refQuestions = ref['questions']! as List<Object?>;
      expect(questions.length, refQuestions.length, reason: 'question count');
      for (var qi = 0; qi < refQuestions.length; qi++) {
        final rq = refQuestions[qi]! as Map<String, Object?>;
        final gq = questions[qi];
        final qp = 'questions[$qi]';
        expect(gq.num, rq['num'], reason: '$qp num');
        _compareItemStream(rq['stem']! as List<Object?>, [
          for (final it in gq.stem) _itemJson(it),
        ], '$qp.stem');
        final refOpts = rq['opts']! as List<Object?>;
        expect(gq.opts.length, refOpts.length, reason: '$qp opt count');
        for (var oi = 0; oi < refOpts.length; oi++) {
          final ro = refOpts[oi]! as Map<String, Object?>;
          final go = gq.opts[oi];
          expect(go.correct, ro['correct'], reason: '$qp.opts[$oi] correct');
          _compareItemStream(ro['items']! as List<Object?>, [
            for (final it in go.items) _itemJson(it),
          ], '$qp.opts[$oi].items');
        }
      }

      final refFingerprints = ref['fingerprints']! as List<Object?>;
      expect(
        [for (final q in questions) fingerprint(q)],
        refFingerprints,
        reason: 'fingerprints',
      );
    });
  }
}
