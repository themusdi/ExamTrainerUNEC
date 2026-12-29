// Dumps the Dart/PDFium extraction and parser output for each parity fixture.
// The output has the same shape as flutter/tool/pdf_parity/dump_reference.py,
// so compare.py can diff the two.
//
// Run from flutter/:
//   dart run tool/pdf_parity/dump_dart.dart [pdf...]
// Without arguments it processes every PDF in test/fixtures/pdf and writes
// test/fixtures/dart/<name>.json (used by the differential tests).
import 'dart:convert';
import 'dart:io';

import 'package:exam_trainer/pdf/pdf_models.dart';
import 'package:exam_trainer/pdf/pdf_parser.dart';
import 'package:exam_trainer/pdf/pdfium_engine.dart';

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

Map<String, Object?> dump(String path) {
  final bytes = File(path).readAsBytesSync();
  final extraction = PdfiumEngine.extractBytes(bytes);
  final pages = <Map<String, Object?>>[];
  for (final page in extraction.pages) {
    var maxx = 0.0;
    var hasLines = false;
    for (final l in page.lines) {
      if (!hasLines || l.x1 > maxx) maxx = l.x1;
      hasLines = true;
    }
    pages.add({
      'page': page.page,
      'width': page.width,
      'height': page.height,
      'rotation': page.rotation * 90,
      'maxx': maxx,
      'lines': [
        for (final l in page.lines)
          {
            'text': l.text,
            'x0': l.x0,
            'top': l.top,
            'x1': l.x1,
            'bottom': l.bottom,
          },
      ],
      'images': [
        for (final im in page.images)
          {'x0': im.x0, 'top': im.top, 'x1': im.x1, 'bottom': im.bottom},
      ],
    });
  }
  final items = collectItems(extraction);
  final questions = groupQuestions(items);
  return {
    'file': path.split(Platform.pathSeparator).last,
    'pages': pages,
    'items': [for (final it in items) _itemJson(it)],
    'questions': [
      for (final q in questions)
        {
          'num': q.num,
          'stem': [for (final it in q.stem) _itemJson(it)],
          'opts': [
            for (final o in q.opts)
              {
                'correct': o.correct,
                'items': [for (final it in o.items) _itemJson(it)],
              },
          ],
        },
    ],
    'fingerprints': [for (final q in questions) fingerprint(q)],
  };
}

void main(List<String> args) {
  final cwd = Directory.current;
  var outPath = '${cwd.path}/test/fixtures/dart';
  final files = <String>[];
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--out' && i + 1 < args.length) {
      outPath = args[++i];
    } else {
      files.add(args[i]);
    }
  }
  if (files.isEmpty) {
    files.addAll(
      Directory('${cwd.path}/test/fixtures/pdf')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.pdf'))
          .map((f) => f.path)
          .toList()
        ..sort(),
    );
  }
  final outDir = Directory(outPath)..createSync(recursive: true);
  for (final path in files) {
    final data = dump(path);
    final name = data['file'] as String;
    final out = '${outDir.path}/${name.replaceAll('.pdf', '.json')}';
    File(
      out,
    ).writeAsStringSync('${const JsonEncoder.withIndent(' ').convert(data)}\n');
    stdout.writeln(
      '${name.padRight(24)} pages=${(data['pages'] as List).length} '
      'questions=${(data['questions'] as List).length}',
    );
  }
}
