// Tests for PDFium page rendering, bitmap cropping and engine helpers.
import 'dart:io';
import 'dart:typed_data';

import 'package:exam_trainer/pdf/pdfium_engine.dart';
import 'package:exam_trainer/pdf/pdfium_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('PdfBitmap.crop copies the requested pixel rectangle', () {
    // 3x2 RGBA image, one distinct red value per pixel.
    final bytes = Uint8List.fromList([
      1,
      10,
      20,
      255,
      2,
      11,
      21,
      255,
      3,
      12,
      22,
      255,
      4,
      13,
      23,
      255,
      5,
      14,
      24,
      255,
      6,
      15,
      25,
      255,
    ]);
    final bitmap = PdfBitmap(width: 3, height: 2, rgba: bytes);
    final crop = bitmap.crop(1, 0, 3, 2);
    expect(crop.width, 2);
    expect(crop.height, 2);
    expect(crop.rgba, [
      2,
      11,
      21,
      255,
      3,
      12,
      22,
      255,
      5,
      14,
      24,
      255,
      6,
      15,
      25,
      255,
    ]);
    expect(bitmap.crop(0, 1, 1, 2).rgba, [4, 13, 23, 255]);
  });

  test('PdfBitmap.crop rejects empty/out-of-bounds boxes', () {
    final bitmap = PdfBitmap(width: 2, height: 2, rgba: Uint8List(16));
    expect(() => bitmap.crop(0, 0, 0, 1), throwsRangeError);
    expect(() => bitmap.crop(1, 0, 1, 1), throwsRangeError);
    expect(() => bitmap.crop(-1, 0, 1, 1), throwsRangeError);
    expect(() => bitmap.crop(0, 0, 3, 1), throwsRangeError);
    expect(() => bitmap.crop(0, 0, 1, 3), throwsRangeError);
  });

  test('renders a page with the pypdfium2 scale and ceil dimensions', () {
    final session = PdfiumRenderSession.openFile(
      'test/fixtures/pdf/sample_40.pdf',
    );
    addTearDown(session.close);
    final page = session.renderPage(0, scale: 2.0);
    expect(page.width, 1190);
    expect(page.height, 1684);
    expect(page.rgba.length, page.width * page.height * 4);
    var nonWhite = 0;
    for (var i = 0; i < page.rgba.length; i += 4) {
      if (page.rgba[i] != 255 ||
          page.rgba[i + 1] != 255 ||
          page.rgba[i + 2] != 255) {
        nonWhite++;
      }
      expect(page.rgba[i + 3], 255);
    }
    expect(nonWhite, greaterThan(100));

    final cropped = page.crop(300, 200, 500, 400);
    expect(cropped.width, 200);
    expect(cropped.height, 200);
  });

  test('rotated pages use the same MediaBox bitmap size as pypdfium2', () {
    final session = PdfiumRenderSession.openFile(
      'test/fixtures/pdf/rotations.pdf',
    );
    addTearDown(session.close);
    // pypdfium2 keeps the MediaBox dimensions for all /Rotate values here.
    for (var pageIndex = 0; pageIndex < 4; pageIndex++) {
      final page = session.renderPage(pageIndex, scale: 2.0);
      expect(page.width, 1190, reason: 'page $pageIndex width');
      expect(page.height, 1684, reason: 'page $pageIndex height');
    }
  });

  test('session close is idempotent and rendering after close fails', () {
    final session = PdfiumRenderSession.openBytes(
      File('test/fixtures/pdf/sample_40.pdf').readAsBytesSync(),
    );
    session.close();
    expect(session.isClosed, isTrue);
    session.close();
    expect(() => session.renderPage(0), throwsStateError);
  });

  test('invalid files and bytes raise friendly PDFium errors', () {
    expect(
      () => PdfiumRenderSession.openFile('no/such/file.pdf'),
      throwsA(isA<FileSystemException>()),
    );
    expect(
      () => PdfiumRenderSession.openBytes(Uint8List.fromList([1, 2, 3])),
      throwsA(isA<PdfOpenException>()),
    );
  });

  test('open error messages match the engine mapping', () {
    expect(
      PdfiumEngine.openErrorMessage(3),
      'The PDF could not be read - it may be damaged, encrypted or unsupported.',
    );
    expect(
      PdfiumEngine.openErrorMessage(4),
      'The PDF is password protected and cannot be opened.',
    );
    expect(
      PdfiumEngine.openErrorMessage(5),
      'The PDF uses an unsupported security scheme.',
    );
  });
}
