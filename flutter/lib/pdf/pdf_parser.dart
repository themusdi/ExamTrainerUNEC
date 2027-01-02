/// Verbatim Dart port of the Python exam parser in `pdf_parser.py`.
///
/// The numeric thresholds, regular expressions and control flow follow the
/// Python reference implementation line by line. Text extraction itself lives
/// in `pdfium_engine.dart` / `pdf_text_layout.dart` and feeds [collectItems].
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'pdf_format.dart';
import 'pdf_models.dart';
import 'pdf_text_layout.dart';

// ============================== VERBATIM (original parser) ==============================
const double scale = 2.0; // render quality of image crops
const double gapNewQ =
    10; // vertical gap (pt) after a variant => new question starts
final RegExp numRe = RegExp(
  r'^(\p{Nd}{1,5})\.\s*(.*)$',
  unicode: true,
  dotAll: true,
);
final RegExp junkRe = RegExp(
  r'^[\s.,;:\/…_\-]*$',
); // placeholder text next to pictures
const List<String> marks = ['•', '√'];

/// Python's `round()` for non-negative/negative doubles (half to even).
int pyRound(double value) {
  if (value.isNaN || value.isInfinite) {
    throw ArgumentError.value(value, 'value', 'Cannot round non-finite value');
  }
  final floorValue = value.floorToDouble();
  final diff = value - floorValue;
  final i = floorValue.toInt();
  if (diff > 0.5) return i + 1;
  if (diff < 0.5) return i;
  return i.isEven ? i : i + 1;
}

/// Python's `str.strip()` (Unicode whitespace on both ends).
String pyStrip(String text) {
  final runes = text.runes.toList();
  var start = 0;
  var end = runes.length;
  while (start < end && isPyWhitespace(String.fromCharCode(runes[start]))) {
    start++;
  }
  while (end > start && isPyWhitespace(String.fromCharCode(runes[end - 1]))) {
    end--;
  }
  if (start == 0 && end == runes.length) return text;
  return String.fromCharCodes(runes.sublist(start, end));
}

String firstChar(String text) {
  final it = text.runes.iterator;
  if (!it.moveNext()) return '';
  return String.fromCharCode(it.current);
}

String dropFirstChar(String text) {
  final runes = text.runes;
  final it = runes.iterator;
  if (!it.moveNext()) return '';
  final rest = <int>[];
  while (it.moveNext()) {
    rest.add(it.current);
  }
  return String.fromCharCodes(rest);
}

bool isDigitRune(int rune) {
  // Unicode general category Nd (decimal digits), matching Python's \d.
  return _digitValue(rune) >= 0;
}

int _digitValue(int rune) {
  if (rune >= 0x30 && rune <= 0x39) return rune - 0x30;
  for (final zero in _ndZeroCodePoints) {
    if (rune >= zero && rune <= zero + 9) return rune - zero;
  }
  return -1;
}

const List<int> _ndZeroCodePoints = [
  0x30,
  0x660,
  0x6F0,
  0x7C0,
  0x966,
  0x9E6,
  0xA66,
  0xAE6,
  0xB66,
  0xBE6,
  0xC66,
  0xCE6,
  0xD66,
  0xDE6,
  0xE50,
  0xED0,
  0xF20,
  0x1040,
  0x1090,
  0x17E0,
  0x1810,
  0x1946,
  0x19D0,
  0x1A80,
  0x1A90,
  0x1B50,
  0x1BB0,
  0x1C40,
  0x1C50,
  0xA620,
  0xA8D0,
  0xA900,
  0xA9D0,
  0xA9F0,
  0xAA50,
  0xABF0,
  0xFF10,
  0x104A0,
  0x10D30,
  0x11066,
  0x110F0,
  0x11136,
  0x111D0,
  0x112F0,
  0x11450,
  0x114D0,
  0x11650,
  0x116C0,
  0x11730,
  0x118E0,
  0x11950,
  0x11C50,
  0x11D50,
  0x11DA0,
  0x16A60,
  0x16B50,
  0x1D7CE,
  0x1D7D8,
  0x1D7E2,
  0x1D7EC,
  0x1D7F6,
  0x1E140,
  0x1E2F0,
  0x1E4F0,
  0x1E950,
  0x1FBF0,
];

/// Python's `int()` for a string of Unicode decimal digits.
int parsePyInt(String text) {
  var value = 0;
  var digits = 0;
  for (final rune in text.runes) {
    final d = _digitValue(rune);
    if (d < 0) {
      throw FormatException('Invalid digit in "$text"');
    }
    value = value * 10 + d;
    digits++;
  }
  if (digits == 0) {
    throw FormatException('No digits in "$text"');
  }
  return value;
}

bool _isPyDigits(String text) {
  if (text.isEmpty) return false;
  for (final rune in text.runes) {
    if (_digitValue(rune) < 0) return false;
  }
  return true;
}

/// Flattens the extracted pages to the Python parser's reading-order stream.
List<PdfItem> collectItems(
  PdfExtraction extraction, {
  void Function(int done, int total)? progress,
}) {
  final items = <PdfItem>[];
  final total = extraction.pages.length;
  for (var pi = 0; pi < total; pi++) {
    final page = extraction.pages[pi];
    final pageItems = <PdfItem>[];
    var maxx = 0.0;
    var hasLines = false;
    for (final l in page.lines) {
      if (!hasLines || l.x1 > maxx) maxx = l.x1;
      hasLines = true;
    }
    for (final l in page.lines) {
      pageItems.add(
        PdfTextItem(
          page: pi,
          top: l.top,
          bottom: l.bottom,
          x0: l.x0,
          x1: l.x1,
          text: l.text,
          maxx: maxx,
        ),
      );
    }
    for (final im in page.images) {
      if ((im.x1 - im.x0) < 3 || (im.bottom - im.top) < 3) continue;
      pageItems.add(
        PdfImageItem(
          page: pi,
          top: im.top,
          bottom: im.bottom,
          x0: im.x0,
          x1: im.x1,
        ),
      );
    }
    // A bullet drawn on a slightly different baseline than its text -> glue
    // them together.
    final markerItems = [
      for (final d in pageItems)
        if (d is PdfTextItem && d.x0 < 45 && marks.contains(d.text)) d,
    ];
    for (final m in markerItems) {
      final cy = (m.top + m.bottom) / 2;
      PdfTextItem? best;
      var bestDistance = double.infinity;
      for (final d in pageItems) {
        if (d is! PdfTextItem || identical(d, m)) continue;
        if (!(d.x0 > m.x0 && d.x0 < 80)) continue;
        if (marks.contains(firstChar(d.text))) continue;
        final distance = ((d.top + d.bottom) / 2 - cy).abs();
        if (distance < 9 && distance < bestDistance) {
          best = d;
          bestDistance = distance;
        }
      }
      if (best != null) {
        final glued = m.copyWith(
          text: '${m.text} ${best.text}',
          x1: m.x1 > best.x1 ? m.x1 : best.x1,
        );
        final index = pageItems.indexOf(m);
        pageItems[index] = glued;
        pageItems.remove(best);
      }
    }
    pageItems.sort((a, b) {
      final ta = pyRound(a.top);
      final tb = pyRound(b.top);
      if (ta != tb) return ta.compareTo(tb);
      return a.x0.compareTo(b.x0);
    });
    items.addAll(pageItems);
    progress?.call(pi + 1, total);
  }
  return items;
}

bool isMarker(PdfItem? item) =>
    item is PdfTextItem && item.x0 < 45 && marks.contains(firstChar(item.text));

/// Groups the item stream into questions (verbatim port of `group_questions`).
List<PdfQuestion> groupQuestions(List<PdfItem> items) {
  final questions = <_QuestionBuilder>[];
  _QuestionBuilder? cur;
  String? state;
  PdfItem? prev;

  void start() {
    cur = _QuestionBuilder();
    questions.add(cur!);
    state = 'stem';
  }

  for (var it in items) {
    final mk = isMarker(it);
    int? num;
    RegExpMatch? match;
    if (it is PdfTextItem && !mk && it.x0 < 20) {
      match = numRe.firstMatch(it.text);
      if (match != null) {
        num = parsePyInt(match.group(1)!);
      }
    }
    final before = cur;
    var newQ = false;
    if (num != null) {
      // Number arriving after its own stem text (detached number) -> same
      // question.
      if (!(before != null &&
          before.num == null &&
          state == 'stem' &&
          before.stem.isNotEmpty)) {
        newQ = true;
      }
    } else if (before != null && state == 'options' && !mk) {
      if (prev != null && prev.page == it.page && it.top - prev.bot > gapNewQ) {
        newQ = true; // number-less stem start
      }
    }
    if (before == null && !mk && !newQ) {
      prev = it; // title / preamble before the first question
      continue;
    }
    if (newQ) {
      start();
    }
    final q = cur;
    if (q == null) {
      prev = it;
      continue;
    }
    if (num != null && q.num == null) {
      q.num = num;
      final rest = match!.group(2)!;
      if (it is PdfTextItem) {
        it = it.copyWith(text: rest);
      }
      if (rest.isEmpty) {
        prev = it;
        continue;
      }
    }
    if (mk) {
      state = 'options';
      final text = (it as PdfTextItem).text;
      final marker = firstChar(text);
      final body = pyStrip(dropFirstChar(text));
      q.opts.add(
        PdfOption(
          correct: marker == '√',
          items: [it.copyWith(text: body, isOption: true)],
        ),
      );
    } else if (state == 'options') {
      q.opts.last.items.add(it);
    } else {
      q.stem.add(it);
    }
    prev = it;
  }
  return [
    for (final q in questions)
      if (q.num != null) PdfQuestion(num: q.num!, stem: q.stem, opts: q.opts),
  ];
}

class _QuestionBuilder {
  int? num;
  final List<PdfItem> stem = [];
  final List<PdfOption> opts = [];
}

/// Joins wrapped lines into paragraphs; keeps a break after short lines / list
/// items (verbatim port of `join_lines`).
String joinLines(List<PdfTextItem> lines) {
  var out = '';
  final startsWithListNumber = RegExp(r'^\p{Nd}+\s*[\.\)]', unicode: true);
  for (var i = 0; i < lines.length; i++) {
    final l = lines[i];
    if (i == 0) {
      out = l.text;
      continue;
    }
    final prev = lines[i - 1];
    final hard =
        prev.x1 < prev.maxx - 25 || startsWithListNumber.hasMatch(l.text);
    out += (hard ? '\n' : ' ') + l.text;
  }
  return out;
}

final RegExp _rangeRe = RegExp(r'^(\p{Nd}+)[-–—](\p{Nd}+)$', unicode: true);
final RegExp _rangeDashSpaces = RegExp(r'\s*([-–—])\s*');
final RegExp _rangeSplit = RegExp(r'[,;\s]+');

/// '1,5-61,69' -> (sorted unique ids that exist in `available`, unknown tokens).
(int, int)? _asRangePair(String token) {
  final m = _rangeRe.firstMatch(token);
  if (m == null) return null;
  final a = parsePyInt(m.group(1)!);
  final b = parsePyInt(m.group(2)!);
  return a <= b ? (a, b) : (b, a);
}

({List<int> ids, List<String> bad}) parseRanges(
  String text,
  Set<int> available,
) {
  final normalized = pyStrip(text)
      .replaceAllMapped(_rangeDashSpaces, (m) => m.group(1)!);
  final ids = <int>{};
  final bad = <String>[];
  for (final tok in normalized.split(_rangeSplit)) {
    if (tok.isEmpty) continue;
    final pair = _asRangePair(tok);
    if (pair != null) {
      final (a, b) = pair;
      final hit = <int>[];
      for (var i = a; i <= b; i++) {
        if (available.contains(i)) hit.add(i);
      }
      ids.addAll(hit);
      if (hit.isEmpty) bad.add(tok);
    } else if (_isPyDigits(tok)) {
      final v = parsePyInt(tok);
      if (available.contains(v)) {
        ids.add(v);
      } else {
        bad.add(tok);
      }
    } else {
      bad.add(tok);
    }
  }
  final sorted = ids.toList()..sort();
  return (ids: sorted, bad: bad);
}

// ============================== END VERBATIM ==============================

bool _isCasedLetter(int rune) {
  return (rune >= 0x41 && rune <= 0x5A) ||
      (rune >= 0x61 && rune <= 0x7A) ||
      (rune >= 0xC0 && rune <= 0x24F) ||
      (rune >= 0x370 && rune <= 0x3FF) ||
      (rune >= 0x400 && rune <= 0x4FF) ||
      (rune >= 0x531 && rune <= 0x58F);
}

/// Python's `str.lower()` differs from Dart's simple case mapping for a few
/// characters. The important one for Azerbaijani text is U+0130 (İ), which
/// Python lowercases to "i" + combining dot above; Greek capital sigma also
/// takes the final form at word end.
String pyLower(String s) {
  final runes = s.runes.toList();
  final out = StringBuffer();
  for (var i = 0; i < runes.length; i++) {
    final r = runes[i];
    if (r == 0x0130) {
      out.write('i\u0307');
      continue;
    }
    if (r == 0x03A3) {
      var prevCased = false;
      for (var j = i - 1; j >= 0; j--) {
        final p = runes[j];
        if (_isCasedLetter(p)) {
          prevCased = true;
          break;
        }
        // Ignore combining marks / case-ignorable characters.
        if (p >= 0x300 && p <= 0x36F) continue;
        break;
      }
      var nextCased = false;
      for (var j = i + 1; j < runes.length; j++) {
        final n = runes[j];
        if (_isCasedLetter(n)) {
          nextCased = true;
          break;
        }
        if (n >= 0x300 && n <= 0x36F) continue;
        break;
      }
      out.write(prevCased && !nextCased ? '\u03C2' : '\u03C3');
      continue;
    }
    out.write(String.fromCharCode(r).toLowerCase());
  }
  return out.toString();
}

String _norm(String s) =>
    pyLower(pyStrip(s.replaceAll(RegExp(r'\s+', unicode: true), ' ')));

String _itemsSig(List<PdfItem> items) {
  final parts = <String>[];
  for (final it in items) {
    if (it is PdfTextItem) {
      parts.add(_norm(it.text));
    } else {
      parts.add('IMG${pyRound(it.x1 - it.x0)}x${pyRound(it.bot - it.top)}');
    }
  }
  return parts.where((p) => p.isNotEmpty).join('|');
}

/// Identity of a question that does not depend on its number or on which
/// variant is correct.
String fingerprint(PdfQuestion q) {
  final sig =
      '${_itemsSig(q.stem)}##${q.opts.map((o) => _itemsSig(o.items)).join('##')}';
  final digest = sha1.convert(utf8.encode(sig));
  return digest.toString().substring(0, 16);
}

bool _hasLegacyLayout(List<PdfItem> items) {
  final markers = <String>{};
  final other = <String>{};
  for (final it in items) {
    if (it is! PdfTextItem || it.x0 >= 45) continue;
    final ch = firstChar(it.text);
    if (legacyMarks.contains(ch)) {
      markers.add(ch);
    } else if (allMarkers.contains(ch)) {
      other.add(ch);
    }
  }
  return markers.isNotEmpty && other.isEmpty;
}

/// Detects the exam layout and returns `(questions, profile)`.
///
/// The original `•`/`√` layout keeps the verbatim legacy parser and its exact
/// output. Other layouts use the evidence-based profiles in `pdf_format.dart`.
/// Layouts that cannot be interpreted with confidence throw
/// [PdfFormatException]; questions are never returned with an uncertain
/// answer key.
({List<PdfQuestion> questions, Map<String, Object?> profile}) parseQuestions(
  List<PdfItem> items,
) {
  if (_hasLegacyLayout(items)) {
    final qs = groupQuestions(items);
    final hasOptions = qs.any((q) => q.opts.isNotEmpty);
    final hasCorrect = qs.any((q) => q.opts.any((o) => o.correct));
    if (hasOptions && !hasCorrect) {
      throw PdfFormatException(legacyNoCorrectErrorMessage());
    }
    return (questions: qs, profile: {'profile': 'legacy'});
  }
  final result = detectAndGroup(items);
  if (result != null) {
    return (questions: result.questions, profile: result.profile);
  }
  final qs = groupQuestions(items);
  final hasOptions = qs.any((q) => q.opts.isNotEmpty);
  final hasCorrect = qs.any((q) => q.opts.any((o) => o.correct));
  if (hasOptions && !hasCorrect) {
    throw PdfFormatException(recognitionErrorMessage());
  }
  final hasNumberedLines = items.any(
    (it) =>
        it is PdfTextItem &&
        questionStyles.any((style) => style.re.hasMatch(it.text.trim())),
  );
  if (qs.isEmpty && hasNumberedLines) {
    throw PdfFormatException(recognitionErrorMessage());
  }
  if (qs.isNotEmpty && !hasOptions) {
    throw PdfFormatException(recognitionErrorMessage());
  }
  return (questions: qs, profile: {'profile': 'legacy'});
}
