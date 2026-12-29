// Compares Dart QuestionBank output/pixels with the Python reference dump.
//
// Run from flutter/ after dump_bank_reference.py:
//   dart run tool/pdf_parity/compare_bank.dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:exam_trainer/pdf/pdf_loader.dart';
import 'package:exam_trainer/pdf/question_bank.dart';

String _normalizePlain(Map<String, Object?> plain) => jsonEncode(plain);

void main() {
  final refDir = Directory('test/fixtures/bank_reference');
  final ref = jsonDecode(
    File('${refDir.path}/bank_reference.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final pdfs = ref['pdfs'] as Map<String, dynamic>;
  var failures = 0;
  var maxChannelDiff = 0;
  var maxDiffPixels = 0;
  var totalImages = 0;
  for (final entry in pdfs.entries) {
    final data = entry.value as Map<String, dynamic>;
    final pdfPath = 'test/fixtures/pdf/${data['file']}';
    final questions = loadQuestions(
      pdfPath,
      data['sha256'] as String,
      Directory.systemTemp.createTempSync('bank_cmp').path,
      useCache: false,
    );
    final bank = QuestionBank(path: pdfPath, questions: questions);
    final refQuestions = data['questions'] as Map<String, dynamic>;
    for (final qEntry in refQuestions.entries) {
      final num = int.parse(qEntry.key);
      final q = qEntry.value as Map<String, dynamic>;
      if (bank.preview(num) != q['preview']) {
        failures++;
        stdout.writeln('${entry.key} q$num preview mismatch');
      }
      if (_normalizePlain(bank.plain(num)) !=
          _normalizePlain(q['plain'] as Map<String, Object?>)) {
        failures++;
        stdout.writeln('${entry.key} q$num plain mismatch');
      }
      if (bank.fp(num) != q['fp']) {
        failures++;
        stdout.writeln('${entry.key} q$num fp mismatch');
      }
      final loaded = bank.load(num);
      final sides = <String, List<BankBlock>>{};
      final refSides = <String, List<dynamic>>{};
      sides['stem'] = loaded.stem;
      refSides['stem'] = q['stem'] as List<dynamic>;
      final refOpts = q['opts'] as List<dynamic>;
      for (var i = 0; i < refOpts.length; i++) {
        final o = refOpts[i] as Map<String, dynamic>;
        if (loaded.opts[i].correct != o['correct']) {
          failures++;
          stdout.writeln('${entry.key} q$num opt$i correct mismatch');
        }
        sides['opt$i'] = loaded.opts[i].blocks;
        refSides['opt$i'] = o['blocks'] as List<dynamic>;
      }
      for (final side in sides.keys) {
        final blocks = sides[side]!;
        final rblocks = refSides[side]!;
        if (blocks.length != rblocks.length) {
          failures++;
          stdout.writeln(
            '${entry.key} q$num $side block count ${blocks.length} vs ${rblocks.length}',
          );
          continue;
        }
        for (var i = 0; i < blocks.length; i++) {
          final b = blocks[i];
          final rb = rblocks[i] as Map<String, dynamic>;
          if (rb['k'] == 't') {
            if (b is! BankTextBlock || b.text != rb['text']) {
              failures++;
              stdout.writeln('${entry.key} q$num $side[$i] text mismatch');
            }
          } else {
            if (b is! BankImageBlock) {
              failures++;
              stdout.writeln(
                '${entry.key} q$num $side[$i] expected image, got text',
              );
              continue;
            }
            totalImages++;
            final im = b.image;
            if (im.width != rb['width'] || im.height != rb['height']) {
              failures++;
              stdout.writeln(
                '${entry.key} q$num $side[$i] size ${im.width}x${im.height} vs ${rb['width']}x${rb['height']}',
              );
              continue;
            }
            final refRgb = File('${refDir.path}/${rb['rgb']}')
                .readAsBytesSync();
            final diffPixels = _compareRgb(
              im.rgba,
              refRgb,
              im.width,
              im.height,
              (channelDiff, pixelIndex) {
                if (channelDiff > maxChannelDiff) maxChannelDiff = channelDiff;
              },
            );
            if (diffPixels > 0) {
              stdout.writeln(
                '${entry.key} q$num $side[$i] ${im.width}x${im.height} diffPixels=$diffPixels/${im.width * im.height}',
              );
            }
            if (diffPixels > maxDiffPixels) maxDiffPixels = diffPixels;
          }
        }
      }
    }
    bank.close();
  }
  stdout.writeln(
    'failures=$failures images=$totalImages maxChannelDiff=$maxChannelDiff maxDiffPixels=$maxDiffPixels',
  );
  exitCode = failures == 0 ? 0 : 1;
}

int _compareRgb(
  Uint8List rgba,
  Uint8List refRgb,
  int width,
  int height,
  void Function(int, int) onDiff,
) {
  var diffPixels = 0;
  for (var i = 0; i < width * height; i++) {
    final r = rgba[i * 4], g = rgba[i * 4 + 1], b = rgba[i * 4 + 2];
    final dr = (r - refRgb[i * 3]).abs();
    final dg = (g - refRgb[i * 3 + 1]).abs();
    final db = (b - refRgb[i * 3 + 2]).abs();
    final d = dr > dg ? (dr > db ? dr : db) : (dg > db ? dg : db);
    if (d > 0) {
      diffPixels++;
      onDiff(d, i);
    }
  }
  return diffPixels;
}
