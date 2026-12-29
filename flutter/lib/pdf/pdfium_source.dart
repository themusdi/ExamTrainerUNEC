/// PDFium page rendering and pixel cropping for the question bank.
///
/// Mirrors the rendering part of `question_bank.py`, which uses pypdfium2
/// with `scale=2.0`, a white fill, and a bitmap size of
/// `ceil(pageSize * scale)`. Pixels are produced as BGRx by PDFium and exposed
/// here as tightly packed RGBA (alpha 255).
library;

import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:pdfium_flutter/pdfium_flutter.dart' as pdfium;

import 'pdfium_engine.dart';

/// A rendered raster image with tightly packed RGBA pixels (4 bytes/pixel).
class PdfBitmap {
  PdfBitmap({required this.width, required this.height, required this.rgba})
    : assert(rgba.length == width * height * 4);

  final int width;
  final int height;
  final Uint8List rgba;

  /// Returns a copy of the pixel rectangle `[left, right) x [top, bottom)`.
  PdfBitmap crop(int left, int top, int right, int bottom) {
    if (left < 0 ||
        top < 0 ||
        right > width ||
        bottom > height ||
        right <= left ||
        bottom <= top) {
      throw RangeError(
        'Crop ($left,$top)-($right,$bottom) is outside ${width}x$height',
      );
    }
    final w = right - left;
    final h = bottom - top;
    final out = Uint8List(w * h * 4);
    final rowBytes = w * 4;
    for (var y = 0; y < h; y++) {
      final src = ((top + y) * width + left) * 4;
      out.setRange(y * rowBytes, (y + 1) * rowBytes, rgba, src);
    }
    return PdfBitmap(width: w, height: h, rgba: out);
  }
}

/// An open PDF document held in memory for page rendering.
///
/// Keep one session per bank; call [close] to release the PDFium document and
/// the byte buffer. Rendering is synchronous and must stay on the isolate that
/// opened the session (PDFium library state is per isolate).
class PdfiumRenderSession {
  PdfiumRenderSession._(this._pdf, this._doc, this._buffer);

  final pdfium.PDFium _pdf;
  pdfium.FPDF_DOCUMENT _doc;
  Pointer<Uint8> _buffer;
  bool _closed = false;

  /// Opens [path] synchronously and keeps its bytes alive for PDFium.
  static PdfiumRenderSession openFile(String path) =>
      openBytes(File(path).readAsBytesSync());

  /// Opens PDF [bytes] synchronously and keeps a native copy alive.
  static PdfiumRenderSession openBytes(Uint8List bytes) {
    final pdf = PdfiumEngine.ensureInitialized();
    final buffer = calloc<Uint8>(bytes.isEmpty ? 1 : bytes.length);
    if (bytes.isNotEmpty) {
      buffer.asTypedList(bytes.length).setAll(0, bytes);
    }
    final doc = pdf.FPDF_LoadMemDocument(buffer.cast(), bytes.length, nullptr);
    if (doc == nullptr) {
      final code = pdf.FPDF_GetLastError();
      calloc.free(buffer);
      throw PdfOpenException(
        PdfiumEngine.openErrorMessage(code),
        errorCode: code,
      );
    }
    return PdfiumRenderSession._(pdf, doc, buffer);
  }

  bool get isClosed => _closed;

  /// Renders zero-based [pageIndex] at [scale] into a white-filled bitmap.
  ///
  /// Page rotation is applied by PDFium, and the bitmap dimensions use
  /// `ceil(pageWidth * scale)` / `ceil(pageHeight * scale)` like pypdfium2.
  PdfBitmap renderPage(int pageIndex, {double scale = 2.0}) {
    if (_closed) {
      throw StateError('The render session is closed.');
    }
    final page = _pdf.FPDF_LoadPage(_doc, pageIndex);
    if (page == nullptr) {
      throw PdfOpenException('The PDF page $pageIndex could not be loaded.');
    }
    try {
      final width = (_pdf.FPDF_GetPageWidthF(page) * scale).ceil();
      final height = (_pdf.FPDF_GetPageHeightF(page) * scale).ceil();
      if (width <= 0 || height <= 0) {
        throw PdfOpenException('The PDF page $pageIndex has no size.');
      }
      final bitmap = _pdf.FPDFBitmap_Create(width, height, 0);
      if (bitmap == nullptr) {
        throw PdfOpenException(
          'The PDF page $pageIndex could not be rendered.',
        );
      }
      try {
        _pdf.FPDFBitmap_FillRect(bitmap, 0, 0, width, height, 0xFFFFFFFF);
        _pdf.FPDF_RenderPageBitmap(bitmap, page, 0, 0, width, height, 0, 0);
        final stride = _pdf.FPDFBitmap_GetStride(bitmap);
        final buffer = _pdf.FPDFBitmap_GetBuffer(bitmap).cast<Uint8>();
        final source = buffer.asTypedList(stride * height);
        final rgba = Uint8List(width * height * 4);
        for (var y = 0; y < height; y++) {
          final srcRow = y * stride;
          final dstRow = y * width * 4;
          for (var x = 0; x < width; x++) {
            final s = srcRow + x * 4;
            final d = dstRow + x * 4;
            // PDFium BGRx -> RGBA.
            rgba[d] = source[s + 2];
            rgba[d + 1] = source[s + 1];
            rgba[d + 2] = source[s];
            rgba[d + 3] = 255;
          }
        }
        return PdfBitmap(width: width, height: height, rgba: rgba);
      } finally {
        _pdf.FPDFBitmap_Destroy(bitmap);
      }
    } finally {
      _pdf.FPDF_ClosePage(page);
    }
  }

  /// Releases the PDFium document and its byte buffer. Safe to call twice.
  void close() {
    if (_closed) return;
    _closed = true;
    if (_doc != nullptr) {
      _pdf.FPDF_CloseDocument(_doc);
      _doc = nullptr;
    }
    calloc.free(_buffer);
    _buffer = nullptr;
  }
}
