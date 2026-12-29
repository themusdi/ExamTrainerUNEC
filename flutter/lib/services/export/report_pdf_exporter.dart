/// Formatted PDF report of an exam, port of `export.export_results_pdf`.
///
/// The Python version draws a 1240x1754 px A4 page with Pillow at 150 dpi.
/// Here the same layout is produced as a vector PDF with the `pdf` package
/// (A4 at 150 dpi -> 595.2 x 841.92 pt), using the bundled Noto Sans fonts and
/// PNG-encoded pictures from the question bank.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/formatters.dart';
import '../../core/result.dart';
import '../../data/models/exam_models.dart';
import '../../pdf/pdfium_engine.dart';
import '../../pdf/pdfium_source.dart';
import '../../pdf/question_bank.dart';

const String _letters = 'ABCDEFGH';

// Same palette as export.py (RGB 0..255).
const PdfColor _ink = PdfColor.fromInt(0xFF1D2330);
const PdfColor _muted = PdfColor.fromInt(0xFF667085);
const PdfColor _line = PdfColor.fromInt(0xFFD9DDE5);
const PdfColor _green = PdfColor.fromInt(0xFF1A8F4C);
const PdfColor _greenBg = PdfColor.fromInt(0xFFDEF5E8);
const PdfColor _red = PdfColor.fromInt(0xFFD33B3B);
const PdfColor _redBg = PdfColor.fromInt(0xFFFCE2E2);
const PdfColor _blue = PdfColor.fromInt(0xFF2F6FED);
const PdfColor _amber = PdfColor.fromInt(0xFFD99A1A);

// 150 dpi: 1 px = 72/150 pt.
const double _px = 0.48;
const double _pageW = 1240 * _px;
const double _pageH = 1754 * _px;
const double _margin = 90 * _px;

final Map<int, pw.Font> _fontCache = {};

Future<pw.Font> _loadFont(String asset) async {
  final cached = _fontCache[asset.hashCode];
  if (cached != null) return cached;
  Uint8List? bytes;
  try {
    final data = await rootBundle.load(asset);
    bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } catch (_) {
    // Pure Dart tests may run without the Flutter asset bundle.
    final file = File(asset);
    if (file.existsSync()) bytes = file.readAsBytesSync();
  }
  if (bytes == null) {
    throw StateError('Font asset not found: $asset');
  }
  final font = pw.Font.ttf(ByteData.sublistView(bytes));
  _fontCache[asset.hashCode] = font;
  return font;
}

pw.TextStyle _style({
  required double pxSize,
  bool bold = false,
  PdfColor? color,
}) => pw.TextStyle(
  fontSize: pxSize * _px,
  fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
  color: color ?? _ink,
);

int _crc32(List<int> bytes, int crc) {
  var c = crc ^ 0xFFFFFFFF;
  for (final b in bytes) {
    c ^= b;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? (0xEDB88320 ^ (c >> 1)) : (c >> 1);
    }
  }
  return (c ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}

List<int> _be32(int value) => [
  (value >> 24) & 0xFF,
  (value >> 16) & 0xFF,
  (value >> 8) & 0xFF,
  value & 0xFF,
];

List<int> _chunk(String type, List<int> data) {
  final typeBytes = ascii.encode(type);
  final crc = _crc32([...typeBytes, ...data], 0);
  return [..._be32(data.length), ...typeBytes, ...data, ..._be32(crc)];
}

/// Minimal RGBA -> PNG encoder (no extra package dependency).
List<int> encodePngRgba(PdfBitmap bitmap) {
  final raw = <int>[];
  final rowBytes = bitmap.width * 4;
  for (var y = 0; y < bitmap.height; y++) {
    raw.add(0); // filter: none
    raw.addAll(bitmap.rgba.sublist(y * rowBytes, (y + 1) * rowBytes));
  }
  // PNG IDAT holds a zlib stream (RFC 1950), not raw deflate.
  final compressed = ZLibEncoder(level: 6).convert(raw);
  final ihdr = <int>[
    ..._be32(bitmap.width),
    ..._be32(bitmap.height),
    8, // bit depth
    6, // colour type RGBA
    0,
    0,
    0,
  ];
  return [
    0x89,
    0x50,
    0x4E,
    0x47,
    0x0D,
    0x0A,
    0x1A,
    0x0A,
    ..._chunk('IHDR', ihdr),
    ..._chunk('IDAT', compressed),
    ..._chunk('IEND', const []),
  ];
}

List<int> _selected(Session session, String which) {
  final out = <int>[];
  for (var i = 0; i < session.ids.length; i++) {
    final st = session.status(i);
    if (which == 'wrong' && st == 'correct') continue;
    if (which == 'marked' && !session.flags.contains(i)) continue;
    out.add(i);
  }
  return out;
}

String _displayWhen(Object? finished, DateTime now) {
  final when = finished?.toString() ?? isoLocalSeconds(now).substring(0, 16);
  final text = when.replaceFirst('T', ' ');
  return text.length <= 16 ? text : text.substring(0, 16);
}

class ReportPdfExporter {
  /// Writes [path] and returns the number of pages.
  ///
  /// [meta] keys: `pdf_name`, `finished`, `summary` (map with n, correct,
  /// wrong, unanswered, percent, duration). [which] is `all`, `wrong` or
  /// `marked`. [notes] maps question numbers to note text. [progress] may
  /// throw [CancelledError] to abort.
  static Future<int> exportResultsPdf(
    String path,
    Session session,
    Map<String, Object?> meta, {
    String which = 'all',
    Map<int, String>? notes,
    void Function(double fraction, String text)? progress,
    DateTime? now,
  }) async {
    final regular = await _loadFont('assets/fonts/NotoSans-Regular.ttf');
    final bold = await _loadFont('assets/fonts/NotoSans-Bold.ttf');
    // Same glyph fallback set as the UI (see AppTypography.fontFamilyFallback)
    // so symbols, maths and emoji in question text and notes do not become
    // empty boxes in the exported report.
    final fallback = <pw.Font>[
      await _loadFont('assets/fonts/NotoSansSymbols2-Regular.ttf'),
      await _loadFont('assets/fonts/NotoSansSymbols-Regular.ttf'),
      await _loadFont('assets/fonts/NotoEmoji-Regular.ttf'),
      await _loadFont('assets/fonts/NotoSansMath-Regular.ttf'),
    ];
    final doc = pw.Document(
      title: 'Exam results',
      theme: pw.ThemeData.withFont(
        base: regular,
        bold: bold,
        fontFallback: fallback,
      ),
    );
    final summary = (meta['summary'] is Map)
        ? (meta['summary']! as Map).cast<String, Object?>()
        : session.summary().toMap();
    final int n = _asInt(summary['n']);
    final int correct = _asInt(summary['correct']);
    final int wrong = _asInt(summary['wrong']);
    final int unanswered = _asInt(summary['unanswered']);
    final double percent = _asDouble(summary['percent']);
    final double duration = _asDouble(summary['duration']);
    final statusColor = percent >= 70
        ? _green
        : percent >= 50
        ? _amber
        : _red;
    final idx = _selected(session, which);
    final pdfName = meta['pdf_name']?.toString() ?? '';
    final whenText = _displayWhen(meta['finished'], now ?? DateTime.now());

    const availWidth = _pageW - 2 * _margin;

    Future<pw.Widget?>? imageWidget(PdfBitmap bitmap, double width) async {
      final png = encodePngRgba(bitmap);
      var w = bitmap.width * _px;
      if (w > width) w = width;
      const maxH = _pageH - 2 * _margin - 200 * _px;
      var h = w * bitmap.height / bitmap.width;
      if (h > maxH) {
        h = maxH;
        w = h * bitmap.width / bitmap.height;
      }
      return pw.Image(
        pw.MemoryImage(Uint8List.fromList(png)),
        width: w,
        height: h,
      );
    }

    Future<List<pw.Widget>> blockWidgets(
      List<BankBlock> blocks,
      double width, {
      bool isOption = false,
    }) async {
      final out = <pw.Widget>[];
      for (final block in blocks) {
        if (block is BankTextBlock) {
          out.add(
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 1.5),
              child: pw.Text(
                block.text,
                style: _style(pxSize: 22, bold: isOption && false),
              ),
            ),
          );
        } else if (block is BankImageBlock) {
          final img = await imageWidget(
            block.image,
            width - (isOption ? 0 : 26),
          );
          if (img != null) {
            out.add(
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 2),
                child: img,
              ),
            );
          }
        }
      }
      return out;
    }

    final questionWidgets = <pw.Widget>[];
    for (var done = 0; done < idx.length; done++) {
      progress?.call(
        done / (idx.isEmpty ? 1 : idx.length),
        'Question ${done + 1} / ${idx.length}',
      );
      final i = idx[done];
      final num = session.ids[i];
      final st = session.status(i);
      final vcol = st == 'correct'
          ? _green
          : st == 'wrong'
          ? _red
          : _amber;
      final vtxt = st == 'correct'
          ? 'Correct'
          : st == 'wrong'
          ? 'Wrong'
          : 'Unanswered';
      final marked = session.flags.contains(i);
      questionWidgets.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 12),
          child: pw.Text(
            '${i + 1}.   Question #$num   -   $vtxt'
            '${marked ? '   (marked)' : ''}',
            style: _style(pxSize: 22, bold: true, color: vcol),
          ),
        ),
      );
      final loaded = session.bank.load(num);
      for (final w in await blockWidgets(loaded.stem, availWidth)) {
        questionWidgets.add(w);
      }
      questionWidgets.add(pw.SizedBox(height: 3));
      for (var k = 0; k < session.order[i].length; k++) {
        final oi = session.order[i][k];
        final opt = loaded.opts[oi];
        final chosen = session.ans[i] == oi;
        final ok = opt.correct;
        final bg = ok
            ? _greenBg
            : chosen
            ? _redBg
            : PdfColors.white;
        final edge = ok
            ? _green
            : chosen
            ? _red
            : _line;
        final letter = k < _letters.length ? _letters[k] : '?';
        final tag = ok && chosen
            ? 'your answer - correct'
            : ok
            ? 'correct answer'
            : chosen
            ? 'your answer'
            : '';
        final optionBlocks = await blockWidgets(
          opt.blocks,
          availWidth - 64 * _px - 10,
          isOption: true,
        );
        questionWidgets.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 4),
            child: pw.Container(
              width: availWidth,
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 8 * _px,
                vertical: 4.5 * _px,
              ),
              decoration: pw.BoxDecoration(
                color: bg,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
                border: pw.Border.all(color: edge, width: 1),
              ),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.SizedBox(
                    width: 25 * _px,
                    child: pw.Text(
                      letter,
                      style: _style(
                        pxSize: 22,
                        bold: true,
                        color: edge == _line ? _muted : edge,
                      ),
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: optionBlocks.isEmpty
                          ? [pw.SizedBox(height: 1)]
                          : optionBlocks,
                    ),
                  ),
                  if (tag.isNotEmpty)
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(left: 6, top: 2),
                      child: pw.Text(
                        tag,
                        style: _style(pxSize: 16, bold: true, color: edge),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      }
      final note = notes?[num];
      if (note != null && note.isNotEmpty) {
        questionWidgets.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(left: 5, top: 2, bottom: 2),
            child: pw.Text(
              'Note: $note',
              style: _style(pxSize: 19, color: _muted),
            ),
          ),
        );
      }
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: const PdfPageFormat(_pageW, _pageH, marginAll: _margin),
        maxPages: 500,
        footer: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 8),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Exam Trainer', style: _style(pxSize: 16, color: _muted)),
              pw.Text(
                'Page ${ctx.pageNumber} / ${ctx.pagesCount}',
                style: _style(pxSize: 16, color: _muted),
              ),
            ],
          ),
        ),
        build: (ctx) => [
          pw.Text('Exam results', style: _style(pxSize: 40, bold: true)),
          pw.SizedBox(height: 2),
          pw.Text(pdfName, style: _style(pxSize: 26, color: _blue)),
          pw.SizedBox(height: 2),
          pw.Text(
            '${modeLabel(session.mode)} mode   |   $whenText   |   '
            'time ${fmtClock(duration)}',
            style: _style(pxSize: 20, color: _muted),
          ),
          pw.SizedBox(height: 5),
          pw.Divider(color: _line, thickness: 1),
          pw.SizedBox(height: 5),
          pw.Text(
            '$correct / $n correct   (${fmtPct(percent)})',
            style: _style(pxSize: 34, bold: true, color: statusColor),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'Correct $correct     Wrong $wrong     Unanswered $unanswered',
            style: _style(pxSize: 22, color: _muted),
          ),
          if (which != 'all') ...[
            pw.SizedBox(height: 3),
            pw.Text(
              which == 'wrong'
                  ? 'Showing only wrong and unanswered questions.'
                  : 'Showing only questions marked for review.',
              style: _style(pxSize: 20, color: _muted),
            ),
          ],
          pw.SizedBox(height: 6),
          pw.Divider(color: _line, thickness: 1),
          pw.SizedBox(height: 8),
          if (idx.isEmpty)
            pw.Text(
              'No questions to show.',
              style: _style(pxSize: 24, color: _muted),
            ),
          ...questionWidgets,
        ],
      ),
    );
    final bytes = await doc.save();
    await File(path).writeAsBytes(bytes, flush: true);
    progress?.call(1.0, 'Done');
    return PdfiumEngine.pageCountFile(path);
  }
}

int _asInt(Object? v) {
  if (v == null) return 0;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString()) ?? 0;
}

double _asDouble(Object? v) {
  if (v == null) return 0.0;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? 0.0;
}
