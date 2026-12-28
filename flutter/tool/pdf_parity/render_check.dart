// Renders PDF pages with PDFium and reports whether each page produced ink.
//
// Run from flutter/:
//   dart run tool/pdf_parity/render_check.dart [--scale 1.0] file.pdf [...]
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:pdfium_flutter/pdfium_flutter.dart' as pdfium;

void main(List<String> args) {
  var scale = 1.0;
  final files = <String>[];
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--scale' && i + 1 < args.length) {
      scale = double.parse(args[++i]);
    } else {
      files.add(args[i]);
    }
  }
  if (files.isEmpty) {
    stderr.writeln('usage: render_check.dart [--scale S] file.pdf [...]');
    exitCode = 2;
    return;
  }
  final pdf = pdfium.getPdfium();
  pdf.FPDF_InitLibrary();
  var failures = 0;
  for (final path in files) {
    final bytes = File(path).readAsBytesSync();
    final buffer = calloc<Uint8>(bytes.length);
    buffer.asTypedList(bytes.length).setAll(0, bytes);
    final doc = pdf.FPDF_LoadMemDocument(buffer.cast(), bytes.length, nullptr);
    if (doc == nullptr) {
      stderr.writeln('$path: cannot open (error ${pdf.FPDF_GetLastError()})');
      calloc.free(buffer);
      failures++;
      continue;
    }
    final pageCount = pdf.FPDF_GetPageCount(doc);
    var blank = 0;
    var minInk = 1 << 62;
    var maxInk = 0;
    var totalInk = 0;
    for (var p = 0; p < pageCount; p++) {
      final page = pdf.FPDF_LoadPage(doc, p);
      if (page == nullptr) {
        stderr.writeln('$path page $p: cannot load');
        failures++;
        continue;
      }
      final width = (pdf.FPDF_GetPageWidthF(page) * scale).round();
      final height = (pdf.FPDF_GetPageHeightF(page) * scale).round();
      final bitmap = pdf.FPDFBitmap_Create(width, height, 1);
      if (bitmap == nullptr) {
        stderr.writeln('$path page $p: bitmap create failed');
        pdf.FPDF_ClosePage(page);
        failures++;
        continue;
      }
      pdf.FPDFBitmap_FillRect(bitmap, 0, 0, width, height, 0xFFFFFFFF);
      pdf.FPDF_RenderPageBitmap(bitmap, page, 0, 0, width, height, 0, 0);
      final stride = pdf.FPDFBitmap_GetStride(bitmap);
      final pixels = pdf.FPDFBitmap_GetBuffer(bitmap).cast<Uint8>();
      final data = pixels.asTypedList(stride * height);
      var ink = 0;
      for (var y = 0; y < height; y++) {
        final row = y * stride;
        for (var x = 0; x < width; x++) {
          final o = row + x * 4;
          if (data[o] < 250 || data[o + 1] < 250 || data[o + 2] < 250) {
            ink++;
          }
        }
      }
      if (ink < 50) blank++;
      if (ink < minInk) minInk = ink;
      if (ink > maxInk) maxInk = ink;
      totalInk += ink;
      pdf.FPDFBitmap_Destroy(bitmap);
      pdf.FPDF_ClosePage(page);
    }
    pdf.FPDF_CloseDocument(doc);
    calloc.free(buffer);
    stdout.writeln(
      '${path.split(Platform.pathSeparator).last.padRight(28)} '
      'pages=$pageCount blankPages=$blank '
      'inkPixels(min/max/total)=$minInk/$maxInk/$totalInk',
    );
    if (blank > 0) failures++;
  }
  exitCode = failures == 0 ? 0 : 1;
}
