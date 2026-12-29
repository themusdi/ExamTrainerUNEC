// Permanent regression baseline for the supplied 166-page real UNEC PDF.
//
// The baseline in test/real_pdf/UNEC__1766473181.reference.json.gz was
// produced by the unmodified Python parser (pdf_parser.py) and records the
// full page output, item stream, questions and fingerprints. The test compares
// the Dart/PDFium pipeline against it with the same 1.0 pt coordinate tolerance
// as the fixture parity tests; text, structure and fingerprints are exact.
import 'dart:convert';
import 'dart:io';

import 'package:exam_trainer/pdf/pdf_loader.dart';
import 'package:exam_trainer/pdf/pdf_models.dart';
import 'package:exam_trainer/pdf/pdf_parser.dart';
import 'package:exam_trainer/pdf/pdfium_engine.dart';
import 'package:flutter_test/flutter_test.dart';

const double _coordTol = 1.0;
const String _expectedSha =
    'a047616e00fcfc6544d4446c6c3906e20b95535deaf6cffedfd678bfb972a162';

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
    final a = ref[k]! as num;
    final b = got[k];
    expect(b, isNotNull, reason: '$path: missing $k');
    final diff = (a - (b! as num)).abs();
    expect(
      diff,
      lessThanOrEqualTo(_coordTol),
      reason: '$path.$k: ref=$a got=$b',
    );
  }
}

void _compareItems(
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
      expect(g['opt'], r['opt'], reason: '$p opt');
      _expectClose(r, g, const ['x0', 'x1', 'top', 'bot', 'maxx'], p);
    } else {
      _expectClose(r, g, const ['x0', 'x1', 'top', 'bot'], p);
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  PdfiumEngine.ensureInitialized();

  final realPdf = File('../example/UNEC__1766473181.pdf');
  final baselineFile = File('test/real_pdf/UNEC__1766473181.reference.json.gz');

  test(
    '166-page real PDF matches the permanent Python baseline',
    () {
      final pdf = realPdf;
      expect(
        pdf.existsSync(),
        isTrue,
        reason: 'real PDF baseline requires example/UNEC__1766473181.pdf',
      );
      expect(baselineFile.existsSync(), isTrue);
      final ref = jsonDecode(
        utf8.decode(gzip.decode(baselineFile.readAsBytesSync())),
      ) as Map<String, Object?>;
      expect(ref['sha256'], _expectedSha);
      expect(fileSha256(pdf.path), _expectedSha);

      final extraction = PdfiumEngine.extractFile(pdf.path);
      final items = collectItems(extraction);
      final questions = groupQuestions(items);

      final refPages = ref['pages']! as List<Object?>;
      expect(refPages, hasLength(166));
      expect(
        extraction.pages,
        hasLength(refPages.length),
        reason: 'page count',
      );
      var lineCount = 0;
      var imageCount = 0;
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
          maxx,
          closeTo((rp['maxx']! as num).toDouble(), _coordTol),
          reason: '$p maxx',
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
          lineCount++;
        }
        final refImages = rp['images']! as List<Object?>;
        expect(gp.images.length, refImages.length, reason: '$p image count');
        for (var ii = 0; ii < refImages.length; ii++) {
          final ri = refImages[ii]! as Map<String, Object?>;
          final gi = gp.images[ii];
          final ip = '$p.images[$ii]';
          _expectClose(
            ri,
            {'x0': gi.x0, 'x1': gi.x1, 'top': gi.top, 'bottom': gi.bottom},
            const ['x0', 'x1', 'top', 'bottom'],
            ip,
          );
          imageCount++;
        }
      }
      expect(lineCount, 4487);
      expect(imageCount, 1081);

      final refItems = ref['items']! as List<Object?>;
      expect(refItems, hasLength(5555));
      _compareItems(refItems, [for (final it in items) _itemJson(it)], 'items');

      final refQuestions = ref['questions']! as List<Object?>;
      expect(refQuestions, hasLength(700));
      expect(
        questions,
        hasLength(refQuestions.length),
        reason: 'question count',
      );
      for (var qi = 0; qi < refQuestions.length; qi++) {
        final rq = refQuestions[qi]! as Map<String, Object?>;
        final gq = questions[qi];
        final qp = 'questions[$qi]';
        expect(gq.num, rq['num'], reason: '$qp num');
        expect(
          gq.stem.length,
          (rq['stem']! as List<Object?>).length,
          reason: '$qp stem count',
        );
        expect(
          gq.opts.length,
          (rq['opts']! as List<Object?>).length,
          reason: '$qp opt count',
        );
        _compareItems(rq['stem']! as List<Object?>, [
          for (final it in gq.stem) _itemJson(it),
        ], '$qp.stem');
        final rOpts = rq['opts']! as List<Object?>;
        for (var oi = 0; oi < rOpts.length; oi++) {
          final ro = rOpts[oi]! as Map<String, Object?>;
          expect(
            gq.opts[oi].correct,
            ro['correct'],
            reason: '$qp.opts[$oi] correct',
          );
          _compareItems(ro['items']! as List<Object?>, [
            for (final it in gq.opts[oi].items) _itemJson(it),
          ], '$qp.opts[$oi].items');
        }
      }
      expect([for (final q in questions) fingerprint(q)], ref['fingerprints']);
    },
    skip: (!realPdf.existsSync() || !baselineFile.existsSync())
        ? 'Private real UNEC PDF/reference is not redistributed in the public release branch'
        : false,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
