/// pdfplumber-compatible text line reconstruction.
///
/// The Python parser calls `page.extract_text_lines(strip=True)` from
/// pdfplumber 0.11.11. This file reproduces that pipeline for PDFium character
/// boxes:
///
/// 1. `WordExtractor` groups characters by `upright`, clusters them into lines
///    (by `top` for upright text, by `x0` for non-upright text) with a 3 pt
///    tolerance, sorts characters inside a line, splits words at whitespace,
///    at a gap of more than 3 pt, or at a line jump of more than 3 pt.
/// 2. `WordMap.to_textmap` clusters the words into lines by `top` (3 pt
///    tolerance), sorts words inside a line by `x0`, and joins them with one
///    space.
/// 3. `TextMap.extract_text_lines(strip=True)` strips the surrounding spaces
///    and computes each line's box from its non-space characters.
///
/// Ligatures are expanded in the output text exactly like pdfplumber.
library;

import 'pdf_models.dart';

const double _xTolerance = 3;
const double _yTolerance = 3;

const Map<String, String> _ligatures = {
  'ﬀ': 'ff',
  'ﬃ': 'ffi',
  'ﬄ': 'ffl',
  'ﬁ': 'fi',
  'ﬂ': 'fl',
  'ﬆ': 'st',
  'ﬅ': 'st',
};

/// Python's `str.isspace()` for a single character.
bool isPyWhitespace(String ch) {
  for (final rune in ch.runes) {
    if (rune == 0x20 ||
        (rune >= 0x09 && rune <= 0x0D) ||
        (rune >= 0x1C && rune <= 0x1F) ||
        rune == 0x85 ||
        rune == 0xA0 ||
        rune == 0x1680 ||
        (rune >= 0x2000 && rune <= 0x200A) ||
        rune == 0x2028 ||
        rune == 0x2029 ||
        rune == 0x202F ||
        rune == 0x205F ||
        rune == 0x3000) {
      return true;
    }
  }
  return false;
}

String _expandLigatures(String text) {
  final out = StringBuffer();
  for (final rune in text.runes) {
    final ch = String.fromCharCode(rune);
    out.write(_ligatures[ch] ?? ch);
  }
  return out.toString();
}

/// Mirrors `pdfplumber.utils.clustering.cluster_list` + `make_cluster_dict`.
///
/// Consecutive unique values are grouped while the next value is not more than
/// [tolerance] above the previous value. Returns value -> cluster index; the
/// cluster indices follow the ascending order of the values.
Map<double, int> _valueClusters(Iterable<double> values, double tolerance) {
  final unique = values.toSet().toList()..sort();
  final map = <double, int>{};
  var cluster = -1;
  double? last;
  for (final v in unique) {
    if (last == null || v > last + tolerance) {
      cluster++;
    }
    map[v] = cluster;
    last = v;
  }
  return map;
}

class _Word {
  _Word({
    required this.text,
    required this.x0,
    required this.x1,
    required this.top,
    required this.bottom,
    required this.chars,
    required this.order,
  });

  final String text;
  final double x0;
  final double x1;
  final double top;
  final double bottom;
  final List<PdfChar> chars;
  final int order;
}

bool _beginsNewWord(PdfChar prev, PdfChar curr, String direction) {
  double xTol, yTol, ax, bx, cx, ay, cy;
  if (direction == 'ltr' || direction == 'rtl') {
    xTol = _xTolerance;
    yTol = _yTolerance;
    ay = prev.top;
    cy = curr.top;
    if (direction == 'ltr') {
      ax = prev.x0;
      bx = prev.x1;
      cx = curr.x0;
    } else {
      ax = -prev.x1;
      bx = -prev.x0;
      cx = -curr.x1;
    }
  } else {
    xTol = _yTolerance;
    yTol = _xTolerance;
    ay = prev.x0;
    cy = curr.x0;
    if (direction == 'ttb') {
      ax = prev.top;
      bx = prev.bottom;
      cx = curr.top;
    } else {
      ax = -prev.bottom;
      bx = -prev.top;
      cx = -curr.bottom;
    }
  }
  return cx < ax || cx > bx + xTol || (cy - ay).abs() > yTol;
}

_Word _mergeChars(List<PdfChar> chars, String direction, int order) {
  var x0 = double.infinity, x1 = double.negativeInfinity;
  var top = double.infinity, bottom = double.negativeInfinity;
  final sb = StringBuffer();
  for (final c in chars) {
    if (c.x0 < x0) x0 = c.x0;
    if (c.x1 > x1) x1 = c.x1;
    if (c.top < top) top = c.top;
    if (c.bottom > bottom) bottom = c.bottom;
    sb.write(_expandLigatures(c.text));
  }
  return _Word(
    text: sb.toString(),
    x0: x0,
    x1: x1,
    top: top,
    bottom: bottom,
    chars: chars,
    order: order,
  );
}

List<_Word> _wordsFromLine(
  List<PdfChar> lineChars,
  String direction,
  int startOrder,
) {
  final words = <_Word>[];
  var current = <PdfChar>[];
  void flush() {
    if (current.isEmpty) return;
    words.add(_mergeChars(current, direction, startOrder + words.length));
    current = <PdfChar>[];
  }

  for (final ch in lineChars) {
    if (isPyWhitespace(ch.text)) {
      flush();
      continue;
    }
    if (current.isNotEmpty && _beginsNewWord(current.last, ch, direction)) {
      flush();
    }
    current.add(ch);
  }
  flush();
  return words;
}

int _compareCharsUpright(PdfChar a, PdfChar b) {
  final c = a.x0.compareTo(b.x0);
  if (c != 0) return c;
  return a.order.compareTo(b.order);
}

int _compareCharsRotated(PdfChar a, PdfChar b) {
  final c = a.top.compareTo(b.top);
  if (c != 0) return c;
  final d = a.bottom.compareTo(b.bottom);
  if (d != 0) return d;
  return a.order.compareTo(b.order);
}

/// Builds pdfplumber-equivalent text lines from [chars] (in any order).
List<PdfTextLine> buildTextLines(List<PdfChar> chars) {
  if (chars.isEmpty) return const [];

  // itertools.groupby(chars, key=upright): only consecutive runs are grouped.
  final groups = <List<PdfChar>>[];
  for (final c in chars) {
    if (groups.isEmpty || groups.last.first.upright != c.upright) {
      groups.add([c]);
    } else {
      groups.last.add(c);
    }
  }

  final allWords = <_Word>[];
  for (final group in groups) {
    final upright = group.first.upright;
    // line_dir = ttb when upright, else char_dir_rotated = ltr.
    // char_dir = ltr when upright, else line_dir_rotated = ttb.
    final charDir = upright ? 'ltr' : 'ttb';
    final clusterKey = upright ? (PdfChar c) => c.top : (PdfChar c) => c.x0;
    final clusters = _valueClusters(group.map(clusterKey), _yTolerance);
    final byCluster = <int, List<PdfChar>>{};
    for (final c in group) {
      byCluster.putIfAbsent(clusters[clusterKey(c)]!, () => []).add(c);
    }
    final ids = byCluster.keys.toList()..sort();
    for (final id in ids) {
      final lineChars = byCluster[id]!
        ..sort(upright ? _compareCharsUpright : _compareCharsRotated);
      allWords.addAll(_wordsFromLine(lineChars, charDir, allWords.length));
    }
  }
  if (allWords.isEmpty) return const [];

  // WordMap.to_textmap with pdfplumber's defaults plus `presorted=True`
  // (chars_to_textmap sets it): cluster ids come from word.top with a 3 pt
  // tolerance, but words keep their extraction order and only consecutive
  // words with the same cluster id form a line (itertools.groupby with
  // preserve_order=True). Word order inside a line is also left as is.
  final lineClusters = _valueClusters(allWords.map((w) => w.top), _yTolerance);
  final lines = <PdfTextLine>[];
  var current = <_Word>[];
  int? currentCluster;
  void flushLine() {
    if (current.isEmpty) return;
    var x0 = double.infinity, x1 = double.negativeInfinity;
    var top = double.infinity, bottom = double.negativeInfinity;
    for (final w in current) {
      if (w.x0 < x0) x0 = w.x0;
      if (w.x1 > x1) x1 = w.x1;
      if (w.top < top) top = w.top;
      if (w.bottom > bottom) bottom = w.bottom;
    }
    final text = current.map((w) => w.text).join(' ');
    lines.add(
      PdfTextLine(text: text, x0: x0, top: top, x1: x1, bottom: bottom),
    );
    current = <_Word>[];
  }

  for (final w in allWords) {
    final cluster = lineClusters[w.top]!;
    if (current.isNotEmpty && cluster != currentCluster) {
      flushLine();
    }
    currentCluster = cluster;
    current.add(w);
  }
  flushLine();
  return lines;
}
