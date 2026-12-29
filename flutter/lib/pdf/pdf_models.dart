/// Geometry and parser data models shared by the PDF extraction layer.
///
/// Coordinates are in PDF points with the origin at the top-left corner of the
/// page, matching the pdfplumber layout coordinates used by the Python parser.
library;

/// A single character as extracted from a PDF page, with its layout box.
class PdfChar {
  const PdfChar({
    required this.text,
    required this.x0,
    required this.x1,
    required this.top,
    required this.bottom,
    required this.upright,
    required this.order,
  });

  /// Character text (a single Unicode code point; may be a surrogate pair).
  final String text;
  final double x0;
  final double x1;
  final double top;
  final double bottom;

  /// Whether the character is upright in the final (rotated) page layout.
  final bool upright;

  /// Index in the PDFium text stream; used to keep sorting stable like Python.
  final int order;

  double get width => x1 - x0;
  double get height => bottom - top;
}

/// One text line produced by the pdfplumber-compatible line builder.
class PdfTextLine {
  const PdfTextLine({
    required this.text,
    required this.x0,
    required this.top,
    required this.x1,
    required this.bottom,
  });

  final String text;
  final double x0;
  final double top;
  final double x1;
  final double bottom;
}

/// Bounding box of an image drawn on a page.
class PdfImageRect {
  const PdfImageRect({
    required this.x0,
    required this.top,
    required this.x1,
    required this.bottom,
    required this.pixelWidth,
    required this.pixelHeight,
  });

  final double x0;
  final double top;
  final double x1;
  final double bottom;
  final int pixelWidth;
  final int pixelHeight;
}

/// Extracted content of one page.
class PdfPageContent {
  const PdfPageContent({
    required this.page,
    required this.width,
    required this.height,
    required this.rotation,
    required this.lines,
    required this.images,
  });

  /// Zero-based page index.
  final int page;

  /// Page size in points (unrotated, matching pdfplumber's page box).
  final double width;
  final double height;

  /// Page rotation in clockwise quarter turns (0..3).
  final int rotation;

  final List<PdfTextLine> lines;
  final List<PdfImageRect> images;
}

/// Extracted content of a whole PDF document.
class PdfExtraction {
  const PdfExtraction({required this.pages});

  final List<PdfPageContent> pages;
}

/// An item in the reading-order stream of [PdfParser.collectItems].
///
/// Mirrors the Python parser's item dicts (`k == 't'` text line or `k == 'i'`
/// image). Coordinates keep the Python names through the getters.
sealed class PdfItem {
  const PdfItem({
    required this.page,
    required this.top,
    required this.bottom,
    required this.x0,
    required this.x1,
  });

  final int page;
  final double top;
  final double bottom;
  final double x0;
  final double x1;

  double get bot => bottom;
}

/// A text line item.
final class PdfTextItem extends PdfItem {
  const PdfTextItem({
    required super.page,
    required super.top,
    required super.bottom,
    required super.x0,
    required super.x1,
    required this.text,
    required this.maxx,
    this.isOption = false,
  });

  final String text;

  /// Right edge of the widest line on the same page (wrap detection).
  final double maxx;

  /// Set on items inside an option variant (Python `opt=True`).
  final bool isOption;

  PdfTextItem copyWith({String? text, double? x1, bool? isOption}) =>
      PdfTextItem(
        page: page,
        top: top,
        bottom: bottom,
        x0: x0,
        x1: x1 ?? this.x1,
        text: text ?? this.text,
        maxx: maxx,
        isOption: isOption ?? this.isOption,
      );
}

/// An image item. The Python parser keeps only the bounding box.
final class PdfImageItem extends PdfItem {
  const PdfImageItem({
    required super.page,
    required super.top,
    required super.bottom,
    required super.x0,
    required super.x1,
  });
}

/// One answer variant of a question.
class PdfOption {
  PdfOption({required this.correct, required this.items});

  final bool correct;
  final List<PdfItem> items;
}

/// One parsed question.
class PdfQuestion {
  PdfQuestion({required this.num, required this.stem, required this.opts});

  final int num;
  final List<PdfItem> stem;
  final List<PdfOption> opts;
}
