/// PDFium-backed extraction of page text lines and image boxes.
///
/// The extraction reproduces the geometry model of pdfminer.six/pdfplumber
/// (used by the Python application) as closely as PDFium allows:
///
/// * Character boxes come from `FPDFText_GetLooseCharBox` (advance-width box)
///   combined with the PDFium font descent and the character text matrix, so a
///   character box has the same shape as pdfminer's `LTChar` box: width is the
///   advance and height is the font size.
/// * Page rotation is applied with the same transformation pdfplumber exposes:
///   the layout box is rotated inside the unrotated page box (which is why
///   pdfplumber reports coordinates outside the page for /Rotate pages).
/// * Characters are turned into lines with [buildTextLines], a port of the
///   pdfplumber 0.11.11 word/line clustering used by `extract_text_lines`.
/// * Image boxes come from the page objects (including images inside form
///   XObjects), with the same coordinate conversion.
///
/// All methods are synchronous FFI calls; callers that need to keep the UI
/// responsive must run them in a worker isolate.
library;

import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:pdfium_flutter/pdfium_flutter.dart' as pdfium;

import 'pdf_models.dart';
import 'pdf_text_layout.dart';

/// Error raised when a PDF cannot be opened by PDFium.
class PdfOpenException implements Exception {
  const PdfOpenException(this.message, {this.errorCode});

  final String message;
  final int? errorCode;

  @override
  String toString() => 'PdfOpenException($message)';
}

/// PDFium runtime access and page extraction.
class PdfiumEngine {
  PdfiumEngine._();

  static pdfium.PDFium? _pdfium;
  static bool _libraryInitialized = false;

  /// Loads (once per isolate) and initializes PDFium.
  ///
  /// PDFium must be initialized in the isolate that calls it. The app keeps a
  /// single PDF worker isolate (or serializes calls) so `FPDF_InitLibrary` is
  /// called once per process in the normal case.
  static pdfium.PDFium ensureInitialized() {
    final existing = _pdfium;
    if (existing != null) return existing;
    final instance = pdfium.getPdfium();
    if (!_libraryInitialized) {
      instance.FPDF_InitLibrary();
      _libraryInitialized = true;
    }
    _pdfium = instance;
    return instance;
  }

  /// Extracts all pages from [path]. Reads the file synchronously.
  ///
  /// [onPage] is called after each page with `(done, total)`; throwing from it
  /// aborts extraction (used by [loadQuestions] for progress/cancellation).
  static PdfExtraction extractFile(
    String path, {
    void Function(int done, int total)? onPage,
  }) => extractBytes(File(path).readAsBytesSync(), onPage: onPage);

  /// Extracts all pages from PDF [bytes].
  static PdfExtraction extractBytes(
    Uint8List bytes, {
    void Function(int done, int total)? onPage,
  }) {
    final pdf = ensureInitialized();
    final buffer = calloc<Uint8>(bytes.isEmpty ? 1 : bytes.length);
    if (bytes.isNotEmpty) {
      buffer.asTypedList(bytes.length).setAll(0, bytes);
    }
    pdfium.FPDF_DOCUMENT doc = nullptr;
    try {
      doc = pdf.FPDF_LoadMemDocument(buffer.cast(), bytes.length, nullptr);
      if (doc == nullptr) {
        final code = pdf.FPDF_GetLastError();
        throw PdfOpenException(openErrorMessage(code), errorCode: code);
      }
      final pageCount = pdf.FPDF_GetPageCount(doc);
      final pages = <PdfPageContent>[];
      for (var i = 0; i < pageCount; i++) {
        pages.add(_extractPage(pdf, doc, i));
        onPage?.call(i + 1, pageCount);
      }
      return PdfExtraction(pages: pages);
    } finally {
      if (doc != nullptr) pdf.FPDF_CloseDocument(doc);
      calloc.free(buffer);
    }
  }

  /// Number of pages in a PDF file (used by exporters that report page count).
  static int pageCountFile(String path) {
    final pdf = ensureInitialized();
    final bytes = File(path).readAsBytesSync();
    final buffer = calloc<Uint8>(bytes.isEmpty ? 1 : bytes.length);
    if (bytes.isNotEmpty) {
      buffer.asTypedList(bytes.length).setAll(0, bytes);
    }
    pdfium.FPDF_DOCUMENT doc = nullptr;
    try {
      doc = pdf.FPDF_LoadMemDocument(buffer.cast(), bytes.length, nullptr);
      if (doc == nullptr) return 0;
      return pdf.FPDF_GetPageCount(doc);
    } finally {
      if (doc != nullptr) pdf.FPDF_CloseDocument(doc);
      calloc.free(buffer);
    }
  }

  /// Friendly message for a PDFium `FPDF_GetLastError()` code.
  static String openErrorMessage(int errorCode) {
    // PDFium error codes: 1 unknown, 2 file, 3 format, 4 password, 5 security,
    // 6 page.
    return switch (errorCode) {
      3 => 'The PDF could not be read - it may be damaged, encrypted or unsupported.',
      4 => 'The PDF is password protected and cannot be opened.',
      5 => 'The PDF uses an unsupported security scheme.',
      _ => 'The PDF could not be read - it may be damaged, encrypted or unsupported.',
    };
  }

  static PdfPageContent _extractPage(
    pdfium.PDFium pdf,
    pdfium.FPDF_DOCUMENT doc,
    int pageIndex,
  ) {
    final page = pdf.FPDF_LoadPage(doc, pageIndex);
    if (page == nullptr) {
      throw const PdfOpenException('The PDF page could not be loaded.');
    }
    try {
      final cropLeft = calloc<Float>();
      final cropBottom = calloc<Float>();
      final cropRight = calloc<Float>();
      final cropTop = calloc<Float>();
      final bounds = calloc<pdfium.FS_RECTF>();
      try {
        // pdfminer/pdfplumber layout coordinates use the MediaBox as the page
        // box (not the CropBox), and PDFium reports the raw MediaBox values for
        // the page. FPDF_GetPageBoundingBox is only a fallback if both are
        // unavailable. pdfplumber swaps the dimensions for 90/270 degree pages
        // while keeping the raw box for the coordinate transform.
        var ok =
            pdf.FPDFPage_GetMediaBox(
              page,
              cropLeft,
              cropBottom,
              cropRight,
              cropTop,
            ) !=
            0;
        if (!ok) {
          ok =
              pdf.FPDFPage_GetCropBox(
                page,
                cropLeft,
                cropBottom,
                cropRight,
                cropTop,
              ) !=
              0;
        }
        if (!ok) {
          pdf.FPDF_GetPageBoundingBox(page, bounds);
          cropLeft.value = bounds.ref.left;
          cropBottom.value = bounds.ref.bottom;
          cropRight.value = bounds.ref.right;
          cropTop.value = bounds.ref.top;
        }
        final mediaLeft = cropLeft.value;
        final mediaBottom = cropBottom.value;
        final mediaRight = cropRight.value;
        final mediaTop = cropTop.value;
        final rotation = pdf.FPDFPage_GetRotation(page);
        // pdfplumber swaps the MediaBox dimensions for 90/270 degree pages
        // while keeping the raw box for the coordinate transform.
        final rotatedBox = rotation == 1 || rotation == 3;
        final width = rotatedBox
            ? cropTop.value - cropBottom.value
            : cropRight.value - cropLeft.value;
        final height = rotatedBox
            ? cropRight.value - cropLeft.value
            : cropTop.value - cropBottom.value;
        final chars = _extractChars(
          pdf,
          page,
          mediaLeft,
          mediaBottom,
          mediaRight,
          mediaTop,
          rotation,
        );
        final lines = buildTextLines(chars);
        final images = _extractImages(
          pdf,
          page,
          mediaLeft: mediaLeft,
          mediaBottom: mediaBottom,
          mediaRight: mediaRight,
          mediaTop: mediaTop,
          rotation: rotation,
        );
        return PdfPageContent(
          page: pageIndex,
          width: width,
          height: height,
          rotation: rotation < 0 ? 0 : rotation,
          lines: lines,
          images: images,
        );
      } finally {
        calloc.free(cropLeft);
        calloc.free(cropBottom);
        calloc.free(cropRight);
        calloc.free(cropTop);
        calloc.free(bounds);
      }
    } finally {
      pdf.FPDF_ClosePage(page);
    }
  }

  static List<PdfChar> _extractChars(
    pdfium.PDFium pdf,
    pdfium.FPDF_PAGE page,
    double mediaLeft,
    double mediaBottom,
    double mediaRight,
    double mediaTop,
    int rotation,
  ) {
    final tp = pdf.FPDFText_LoadPage(page);
    if (tp == nullptr) return const [];
    final rect = calloc<pdfium.FS_RECTF>();
    final matrix = calloc<pdfium.FS_MATRIX>();
    final originX = calloc<Double>();
    final originY = calloc<Double>();
    final boxLeft = calloc<Double>();
    final boxRight = calloc<Double>();
    final boxBottom = calloc<Double>();
    final boxTop = calloc<Double>();
    final ascent = calloc<Float>();
    final descent = calloc<Float>();
    final glyphWidth = calloc<Float>();
    final metricCache = <String, ({double ascent, double descent})>{};
    try {
      final count = pdf.FPDFText_CountChars(tp);
      final chars = <PdfChar>[];
      var skipThrough = -1;
      for (var i = 0; i < count; i++) {
        if (i <= skipThrough) continue;
        var code = pdf.FPDFText_GetUnicode(tp, i);
        // PDFium includes line separator characters in its text stream;
        // pdfplumber's page.chars has only glyphs.
        if (code == 0x0A || code == 0x0D) continue;
        // PDFium replaces a hyphen drawn at the end of a line with U+0002
        // (soft-hyphen marker) in FPDFText_GetUnicode. pdfplumber keeps the
        // real glyph text, so restore '-' when PDFium flags it as a hyphen.
        if (code == 0x02 && pdf.FPDFText_IsHyphen(tp, i) != 0) {
          code = 0x2D;
        }

        double rawLeft, rawRight, rawBottom, rawTop;
        if (pdf.FPDFText_GetLooseCharBox(tp, i, rect) != 0) {
          rawLeft = rect.ref.left;
          rawRight = rect.ref.right;
          rawBottom = rect.ref.bottom;
          rawTop = rect.ref.top;
        } else if (pdf.FPDFText_GetCharBox(
              tp,
              i,
              boxLeft,
              boxRight,
              boxBottom,
              boxTop,
            ) !=
            0) {
          rawLeft = boxLeft.value;
          rawRight = boxRight.value;
          rawBottom = boxBottom.value;
          rawTop = boxTop.value;
        } else {
          continue;
        }
        // PDFium reports glyph geometry in absolute PDF user space.
        final looseLeft = rawLeft;
        final looseRight = rawRight;
        final looseTop = rawTop;
        final looseBottom = rawBottom;
        final looseWidth = looseRight - looseLeft;
        final looseHeight = looseTop - looseBottom;
        // PDFium inserts synthetic space characters to represent gaps
        // between text runs. pdfplumber's page.chars has only real glyphs
        // and splits words geometrically (> 3 pt gap), so drop these.
        if (code == 0x20 &&
            looseWidth.abs() < 1e-6 &&
            looseHeight.abs() < 1e-6) {
          continue;
        }

        final size = pdf.FPDFText_GetFontSize(tp, i);

        // Font ascent/descent (in points at this font size). PDFium's
        // FPDFFont_GetDescent matches the PDF FontDescriptor descent for
        // embedded fonts, which is what pdfminer uses for the character box.
        var fontAscent = size;
        var fontDescent = -0.25 * size;
        var fontMetricsFound = false;
        double? glyphAdvance;
        final obj = pdf.FPDFText_GetTextObject(tp, i);
        if (obj != nullptr) {
          final font = pdf.FPDFTextObj_GetFont(obj);
          if (font != nullptr) {
            final key = '${font.address}:$size';
            final cached = metricCache[key];
            if (cached != null) {
              fontAscent = cached.ascent;
              fontDescent = cached.descent;
              fontMetricsFound = true;
            } else {
              var ok = true;
              if (pdf.FPDFFont_GetAscent(font, size, ascent) != 0) {
                fontAscent = ascent.value;
              } else {
                ok = false;
              }
              if (pdf.FPDFFont_GetDescent(font, size, descent) != 0) {
                fontDescent = descent.value;
              } else {
                ok = false;
              }
              if (ok) {
                fontMetricsFound = true;
                metricCache[key] = (ascent: fontAscent, descent: fontDescent);
              }
            }
            // Glyph advance width (the PDFium equivalent of pdfminer's
            // /Widths * fontsize). This is exact for embedded and standard
            // fonts; the loose glyph box is only a fallback because italic
            // glyphs overhang their advance box.
            final ligatureParts = _ligatureComponents[code];
            if (ligatureParts != null) {
              // For ligature code points (U+FB00..U+FB06) PDFium's glyph
              // width lookup does not return the ligature advance. Sum the
              // advances of the component letters instead.
              var sum = 0.0;
              var ok = true;
              for (final part in ligatureParts) {
                if (pdf.FPDFFont_GetGlyphWidth(font, part, size, glyphWidth) !=
                        0 &&
                    glyphWidth.value > 0) {
                  sum += glyphWidth.value;
                } else {
                  ok = false;
                  break;
                }
              }
              if (ok && sum > 0) glyphAdvance = sum;
            } else if (pdf.FPDFFont_GetGlyphWidth(
                      font,
                      code,
                      size,
                      glyphWidth,
                    ) !=
                    0 &&
                glyphWidth.value > 0) {
              glyphAdvance = glyphWidth.value;
            }
          }
        }

        // Per-character origin (baseline start). FPDFText_GetMatrix is the
        // text object's matrix: its linear part gives the orientation and
        // scale, while e/f stay at the start of the text object.
        double a = 1, b = 0, c = 0, d = 1;
        if (pdf.FPDFText_GetMatrix(tp, i, matrix) != 0) {
          a = matrix.ref.a;
          b = matrix.ref.b;
          c = matrix.ref.c;
          d = matrix.ref.d;
        }
        double e, f;
        if (pdf.FPDFText_GetCharOrigin(tp, i, originX, originY) != 0) {
          e = originX.value;
          f = originY.value;
        } else {
          e = looseLeft;
          f = looseBottom - fontDescent;
        }
        if (!fontMetricsFound) {
          final descFromBox = looseBottom - f;
          fontDescent = descFromBox < 0 && descFromBox > -size
              ? descFromBox
              : -0.25 * size;
          fontAscent = fontDescent + size;
        }

        // Advance width. Prefer the font's glyph width; fall back to the
        // loose glyph box + font box height when PDFium cannot report it.
        final fontBox = fontAscent - fontDescent;
        final aa = a.abs(), bb = b.abs(), cc = c.abs(), dd = d.abs();
        double advance;
        if (glyphAdvance != null) {
          advance = glyphAdvance;
        } else if (bb < 1e-6 && cc < 1e-6) {
          advance = looseWidth;
        } else if (aa >= bb) {
          advance = aa == 0 ? looseWidth : (looseWidth - cc * fontBox) / aa;
        } else {
          advance = bb == 0 ? looseWidth : (looseHeight - dd * fontBox) / bb;
        }
        if (!advance.isFinite || advance < 0) advance = looseWidth;

        // PDFium sometimes reports a ligature glyph as separate letters that
        // share one glyph box and origin (e.g. 'fi' -> 'f' + 'i' with the
        // same loose box). pdfplumber sees one ligature glyph with the full
        // advance. Merge such runs so word splitting and line extents match.
        var charText = String.fromCharCode(code);
        var j = i + 1;
        while (j < count) {
          final nextCode = pdf.FPDFText_GetUnicode(tp, j);
          final candidate = charText + String.fromCharCode(nextCode);
          if (!_ligatureTexts.contains(candidate)) break;
          if (pdf.FPDFText_GetLooseCharBox(tp, j, rect) == 0) break;
          if ((rect.ref.left - looseLeft).abs() > 1e-3 ||
              (rect.ref.right - looseRight).abs() > 1e-3 ||
              (rect.ref.top - looseTop).abs() > 1e-3 ||
              (rect.ref.bottom - looseBottom).abs() > 1e-3) {
            break;
          }
          if (pdf.FPDFText_GetCharOrigin(tp, j, originX, originY) == 0) break;
          if ((originX.value - e).abs() > 1e-4 ||
              (originY.value - f).abs() > 1e-4) {
            break;
          }
          final nextSize = pdf.FPDFText_GetFontSize(tp, j);
          final nextObj = pdf.FPDFText_GetTextObject(tp, j);
          final nextFont = nextObj == nullptr
              ? nullptr
              : pdf.FPDFTextObj_GetFont(nextObj);
          if (nextFont == nullptr ||
              pdf.FPDFFont_GetGlyphWidth(
                    nextFont,
                    nextCode,
                    nextSize,
                    glyphWidth,
                  ) ==
                  0 ||
              glyphWidth.value <= 0) {
            break;
          }
          charText = candidate;
          advance += glyphWidth.value;
          j++;
        }
        skipThrough = j - 1;

        // pdfminer LTChar box in PDF coordinates:
        // x in [0, advance], y in [descent, descent + fontsize], transformed
        // by the text matrix.
        var px0 = double.infinity, px1 = double.negativeInfinity;
        var py0 = double.infinity, py1 = double.negativeInfinity;
        final yLow = fontDescent;
        final yHigh = fontDescent + size;
        for (final (lx, ly) in [
          (0.0, yLow),
          (advance, yLow),
          (0.0, yHigh),
          (advance, yHigh),
        ]) {
          final x = a * lx + c * ly + e;
          final y = b * lx + d * ly + f;
          if (x < px0) px0 = x;
          if (x > px1) px1 = x;
          if (y < py0) py0 = y;
          if (y > py1) py1 = y;
        }

        final box = _pdfBoxToLayout(
          px0,
          px1,
          py0,
          py1,
          rotation,
          mediaLeft,
          mediaBottom,
          mediaRight,
          mediaTop,
        );

        // pdfminer rotates the character matrix by the page /Rotate matrix in
        // PDF coordinates, then tests upright = a*d > 0 and b*c <= 0.
        double ra, rb, rc, rd;
        switch (rotation) {
          case 1:
            ra = b;
            rb = a;
            rc = d;
            rd = c;
          case 2:
            ra = -a;
            rb = -b;
            rc = -c;
            rd = -d;
          case 3:
            ra = -b;
            rb = -a;
            rc = -d;
            rd = -c;
          default:
            ra = a;
            rb = b;
            rc = c;
            rd = d;
        }
        final upright = ra * rd > 0 && rb * rc <= 0;

        chars.add(
          PdfChar(
            text: charText,
            x0: box.x0,
            x1: box.x1,
            top: box.top,
            bottom: box.bottom,
            upright: upright,
            order: chars.length,
          ),
        );
      }
      return chars;
    } finally {
      calloc.free(rect);
      calloc.free(matrix);
      calloc.free(originX);
      calloc.free(originY);
      calloc.free(boxLeft);
      calloc.free(boxRight);
      calloc.free(boxBottom);
      calloc.free(boxTop);
      calloc.free(ascent);
      calloc.free(descent);
      calloc.free(glyphWidth);
      pdf.FPDFText_ClosePage(tp);
    }
  }

  /// Converts an axis-aligned PDF user-space box to pdfplumber layout
  /// coordinates, reproducing pdfminer's page CTM and pdfplumber's MediaBox
  /// adjustment (including non-zero MediaBox origins and /Rotate pages).
  static ({double x0, double x1, double top, double bottom}) _pdfBoxToLayout(
    double px0,
    double px1,
    double py0,
    double py1,
    int rotation,
    double mediaLeft,
    double mediaBottom,
    double mediaRight,
    double mediaTop,
  ) {
    final r = rotation < 0 ? 0 : rotation;
    final rawWidth = mediaRight - mediaLeft;
    final rawHeight = mediaTop - mediaBottom;
    double a, b, c, d, e, f;
    switch (r) {
      case 1:
        a = 0;
        b = -1;
        c = 1;
        d = 0;
        e = -mediaBottom;
        f = mediaRight;
      case 2:
        a = -1;
        b = 0;
        c = 0;
        d = -1;
        e = mediaRight;
        f = mediaTop;
      case 3:
        a = 0;
        b = 1;
        c = -1;
        d = 0;
        e = mediaTop;
        f = -mediaLeft;
      default:
        a = 1;
        b = 0;
        c = 0;
        d = 1;
        e = -mediaLeft;
        f = -mediaBottom;
    }
    var xd0 = double.infinity, xd1 = double.negativeInfinity;
    var yd0 = double.infinity, yd1 = double.negativeInfinity;
    for (final (px, py) in [(px0, py0), (px1, py0), (px0, py1), (px1, py1)]) {
      final x = a * px + c * py + e;
      final y = b * px + d * py + f;
      if (x < xd0) xd0 = x;
      if (x > xd1) xd1 = x;
      if (y < yd0) yd0 = y;
      if (y > yd1) yd1 = y;
    }
    final swapped = r == 1 || r == 3;
    final pageHeight = swapped ? rawWidth : rawHeight;
    final mediaX0 = swapped ? mediaBottom : mediaLeft;
    final mediaTopEdge = swapped ? -mediaLeft : -mediaBottom;
    return (
      x0: xd0 + mediaX0,
      x1: xd1 + mediaX0,
      top: pageHeight - yd1 + mediaTopEdge,
      bottom: pageHeight - yd0 + mediaTopEdge,
    );
  }

  static List<PdfImageRect> _extractImages(
    pdfium.PDFium pdf,
    pdfium.FPDF_PAGE page, {
    required double mediaLeft,
    required double mediaBottom,
    required double mediaRight,
    required double mediaTop,
    required int rotation,
  }) {
    final infos = <_ImageInfo>[];
    final quad = calloc<pdfium.FS_QUADPOINTSF>();
    final sizes = calloc<UnsignedInt>(2);
    final matrix = calloc<pdfium.FS_MATRIX>();
    try {
      final count = pdf.FPDFPage_CountObjects(page);
      for (var i = 0; i < count; i++) {
        _collectImageObject(
          pdf,
          pdf.FPDFPage_GetObject(page, i),
          const [],
          quad,
          sizes,
          matrix,
          infos,
        );
      }
    } finally {
      calloc.free(quad);
      calloc.free(sizes);
      calloc.free(matrix);
    }
    final result = <PdfImageRect>[];
    for (final info in infos) {
      final box = _pdfBoxToLayout(
        info.left,
        info.right,
        info.bottom,
        info.top,
        rotation,
        mediaLeft,
        mediaBottom,
        mediaRight,
        mediaTop,
      );
      result.add(
        PdfImageRect(
          x0: box.x0,
          x1: box.x1,
          top: box.top,
          bottom: box.bottom,
          pixelWidth: info.pixelWidth,
          pixelHeight: info.pixelHeight,
        ),
      );
    }
    return result;
  }

  static void _collectImageObject(
    pdfium.PDFium pdf,
    pdfium.FPDF_PAGEOBJECT obj,
    List<List<double>> formMatrices,
    Pointer<pdfium.FS_QUADPOINTSF> quad,
    Pointer<UnsignedInt> sizes,
    Pointer<pdfium.FS_MATRIX> matrix,
    List<_ImageInfo> out,
  ) {
    if (obj == nullptr) return;
    final type = pdf.FPDFPageObj_GetType(obj);
    if (type == pdfium.FPDF_PAGEOBJ_IMAGE) {
      if (pdf.FPDFImageObj_GetImagePixelSize(obj, sizes, sizes + 1) == 0) {
        return;
      }
      final pw = sizes[0];
      final ph = sizes[1];
      if (pw == 0 || ph == 0) return;
      if (pdf.FPDFPageObj_GetRotatedBounds(obj, quad) == 0) return;
      var left = double.infinity, bottom = double.infinity;
      var right = double.negativeInfinity, top = double.negativeInfinity;
      for (final (x0, y0) in [
        (quad.ref.x1, quad.ref.y1),
        (quad.ref.x2, quad.ref.y2),
        (quad.ref.x3, quad.ref.y3),
        (quad.ref.x4, quad.ref.y4),
      ]) {
        var x = x0, y = y0;
        for (final m in formMatrices) {
          final nx = m[0] * x + m[2] * y + m[4];
          final ny = m[1] * x + m[3] * y + m[5];
          x = nx;
          y = ny;
        }
        if (x < left) left = x;
        if (x > right) right = x;
        if (y < bottom) bottom = y;
        if (y > top) top = y;
      }
      out.add(
        _ImageInfo(
          left: left,
          right: right,
          top: top,
          bottom: bottom,
          pixelWidth: pw,
          pixelHeight: ph,
        ),
      );
    } else if (type == pdfium.FPDF_PAGEOBJ_FORM) {
      if (formMatrices.length >= 32) return;
      if (pdf.FPDFPageObj_GetMatrix(obj, matrix) == 0) return;
      final m = <double>[
        matrix.ref.a,
        matrix.ref.b,
        matrix.ref.c,
        matrix.ref.d,
        matrix.ref.e,
        matrix.ref.f,
      ];
      final count = pdf.FPDFFormObj_CountObjects(obj);
      for (var i = 0; i < count; i++) {
        _collectImageObject(
          pdf,
          pdf.FPDFFormObj_GetObject(obj, i),
          [m, ...formMatrices],
          quad,
          sizes,
          matrix,
          out,
        );
      }
    }
  }
}

const Set<String> _ligatureTexts = {'ff', 'fi', 'fl', 'ffi', 'ffl', 'st'};

const Map<int, List<int>> _ligatureComponents = {
  0xFB00: [0x66, 0x66], // ff
  0xFB01: [0x66, 0x69], // fi
  0xFB02: [0x66, 0x6C], // fl
  0xFB03: [0x66, 0x66, 0x69], // ffi
  0xFB04: [0x66, 0x66, 0x6C], // ffl
  0xFB05: [0x73, 0x74], // st
  0xFB06: [0x73, 0x74], // st
};

class _ImageInfo {
  const _ImageInfo({
    required this.left,
    required this.right,
    required this.top,
    required this.bottom,
    required this.pixelWidth,
    required this.pixelHeight,
  });

  final double left;
  final double right;
  final double top;
  final double bottom;
  final int pixelWidth;
  final int pixelHeight;
}
