/// Evidence-based PDF exam-format detection and grouping (Dart port of
/// `pdf_format.py`).
///
/// The legacy `12.` + `•`/`√` layout stays in `pdf_parser.dart`. This file
/// recognises other layouts (question numbering styles, check/cross marks,
/// filled/empty circles or boxes, lettered options with marks, staggered
/// columns) and refuses to guess: a profile is accepted only when every
/// question has at least two options, exactly one correct option, increasing
/// numbers and a consistent marker meaning. Otherwise [PdfFormatException] is
/// thrown with an actionable message.
library;

import 'dart:math' as math;

import 'pdf_models.dart';

const Set<String> checkMarks = {'√', '✓', '✔', '☑', '✅'};
const Set<String> crossMarks = {'×', '✗', '✘', '✖'};
const Set<String> filledMarks = {'●', '■', '◉', '⬤'};
const Set<String> emptyMarks = {'○', '□', '☐', '◯', '◦', '◻', '▫'};
const Set<String> neutralMarks = {'•', '▪', '·', '–', '-', '*'};
const Set<String> legacyMarks = {'•', '√'};
final Set<String> allMarkers = {
  ...checkMarks,
  ...crossMarks,
  ...filledMarks,
  ...emptyMarks,
  ...neutralMarks,
};

/// Format problem that can be shown to the user as is.
class PdfFormatException implements Exception {
  PdfFormatException(this.message);

  final String message;

  @override
  String toString() => 'PdfFormatException($message)';
}

final List<({String name, RegExp re})> questionStyles = [
  (
    name: 'dot',
    re: RegExp(r'^(\p{Nd}{1,5})\.\s*(.*)$', unicode: true, dotAll: true),
  ),
  (
    name: 'rparen',
    re: RegExp(r'^(\p{Nd}{1,5})\)\s*(.*)$', unicode: true, dotAll: true),
  ),
  (
    name: 'paren',
    re: RegExp(r'^\((\p{Nd}{1,5})\)\s*(.*)$', unicode: true, dotAll: true),
  ),
  (
    name: 'colon',
    re: RegExp(r'^(\p{Nd}{1,5}):\s+(.*)$', unicode: true, dotAll: true),
  ),
];

final RegExp _letterOnly = RegExp(
  r'^\(([A-Ha-h])\)\s*(.*)$',
  unicode: true,
  dotAll: true,
);
final RegExp _letterLabel = RegExp(
  r'^\(?([A-Ha-h])[\).:]\s*(.*)$',
  unicode: true,
  dotAll: true,
);

String _escapeClass(String chars) {
  final out = StringBuffer();
  for (final rune in chars.runes) {
    final ch = String.fromCharCode(rune);
    if (ch == r'\' || ch == ']' || ch == '-' || ch == '^') {
      out.write(r'\');
    }
    out.write(ch);
  }
  return out.toString();
}

final RegExp _trailingMark = RegExp(
  '^(.*?)\\s*([${_escapeClass(allMarkers.join())}])\\s*\$',
  unicode: true,
  dotAll: true,
);

String _strip(String text) => text.trim();

bool _isPrefixMarker(String text) =>
    text.isNotEmpty && allMarkers.contains(text[0]);

/// Python's `round()` (half to even) for the values used in ordering.
int _pyRound(double value) {
  final floorValue = value.floorToDouble();
  final diff = value - floorValue;
  final i = floorValue.toInt();
  if (diff > 0.5) return i + 1;
  if (diff < 0.5) return i;
  return i.isEven ? i : i + 1;
}

int _parseNum(String text) {
  final ascii = int.tryParse(text);
  if (ascii != null) return ascii;
  // Unicode decimal digits (category Nd) fallback: use the ASCII digits if
  // present, otherwise 0 (formats in the wild use ASCII numbering).
  final digits = StringBuffer();
  for (final rune in text.runes) {
    final asciiDigit = _digitValue(rune);
    if (asciiDigit >= 0) digits.write(asciiDigit);
  }
  return int.tryParse(digits.toString()) ?? 0;
}

int _digitValue(int rune) {
  if (rune >= 0x30 && rune <= 0x39) return rune - 0x30;
  for (final zero in _ndZeros) {
    if (rune >= zero && rune <= zero + 9) return rune - zero;
  }
  return -1;
}

const List<int> _ndZeros = [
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

/// Parses an option line into `(marker, body, kind)`, or null.
({String? marker, String body, String kind})? splitOption(String text) {
  final stripped = _strip(text);
  if (stripped.isEmpty) return null;

  if (allMarkers.contains(stripped[0])) {
    final marker = stripped[0];
    var rest = stripped.substring(1).trimLeft();
    final m = _letterLabel.firstMatch(rest) ?? _letterOnly.firstMatch(rest);
    if (m != null) rest = m.group(2)!.trim();
    return (marker: marker, body: rest, kind: 'prefix-symbol');
  }

  final m =
      _letterOnly.firstMatch(stripped) ?? _letterLabel.firstMatch(stripped);
  if (m != null) {
    final rest = m.group(2)!.trim();
    if (rest.isNotEmpty && allMarkers.contains(rest[0])) {
      return (
        marker: rest[0],
        body: rest.substring(1).trimLeft(),
        kind: 'letter-prefix-symbol',
      );
    }
    final tail = _trailingMark.firstMatch(rest);
    if (tail != null && tail.group(1)!.trim().isNotEmpty) {
      return (
        marker: tail.group(2),
        body: tail.group(1)!.trim(),
        kind: 'letter-suffix-symbol',
      );
    }
    return (marker: null, body: rest, kind: 'letter');
  }

  final tail = _trailingMark.firstMatch(stripped);
  if (tail != null && tail.group(1)!.trim().isNotEmpty) {
    return (
      marker: tail.group(2),
      body: tail.group(1)!.trim(),
      kind: 'suffix-symbol',
    );
  }
  return null;
}

List<PdfItem> _glueMarkers(List<PdfItem> items) {
  final out = [for (final it in items) it];
  final markers = <int>[];
  for (var i = 0; i < out.length; i++) {
    final it = out[i];
    if (it is PdfTextItem && allMarkers.contains(_strip(it.text))) {
      markers.add(i);
    }
  }
  final removed = <int>{};
  for (final idx in markers) {
    if (removed.contains(idx)) continue;
    final m = out[idx] as PdfTextItem;
    final cy = (m.top + m.bottom) / 2;
    int? best;
    double? bestD;
    for (var j = 0; j < out.length; j++) {
      if (j == idx || removed.contains(j)) continue;
      final d = out[j];
      if (d is! PdfTextItem) continue;
      if (!(d.x0 > m.x0 && d.x0 < m.x0 + 60)) continue;
      if (_isPrefixMarker(_strip(d.text))) continue;
      final dist = ((d.top + d.bottom) / 2 - cy).abs();
      if (dist < 9 && (bestD == null || dist < bestD)) {
        best = j;
        bestD = dist;
      }
    }
    if (best != null) {
      final label = out[best] as PdfTextItem;
      out[idx] = m.copyWith(
        text: '${m.text.trim()} ${label.text}',
        x1: math.max(m.x1, label.x1),
      );
      removed.add(best);
    }
  }
  return [
    for (var i = 0; i < out.length; i++)
      if (!removed.contains(i)) out[i],
  ];
}

class _Start {
  _Start(this.index, this.item, this.num, this.rest);

  final int index;
  final PdfTextItem item;
  final int num;
  final String rest;
}

List<_Start> _questionCandidates(List<PdfItem> items, RegExp styleRe) {
  final out = <_Start>[];
  for (var i = 0; i < items.length; i++) {
    final it = items[i];
    if (it is! PdfTextItem) continue;
    final m = styleRe.firstMatch(_strip(it.text));
    if (m == null) continue;
    out.add(_Start(i, it, _parseNum(m.group(1)!), m.group(2)!));
  }
  return out;
}

List<_Start> _acceptedStarts(
  List<PdfItem> items,
  RegExp styleRe,
  Map<int, double> minXByPage,
) {
  final cands = _questionCandidates(items, styleRe);
  if (cands.isEmpty) return const [];
  final sorted = [...cands]..sort((a, b) => a.item.x0.compareTo(b.item.x0));
  final clusters = <({double x, List<_Start> members})>[];
  for (final cand in sorted) {
    final x = cand.item.x0;
    if (clusters.isNotEmpty && x - clusters.last.x <= 14) {
      clusters.last.members.add(cand);
    } else {
      clusters.add((x: x, members: [cand]));
    }
  }
  final accepted = <_Start>[];
  for (final cluster in clusters) {
    final members = cluster.members;
    final marginOk = members.any(
      (m) => m.item.x0 <= (minXByPage[m.item.page] ?? 0) + 30,
    );
    if (members.length >= 2 || marginOk) {
      accepted.addAll(members);
    }
  }
  return accepted;
}

List<PdfItem> _orderItems(List<PdfItem> items, List<double> columns) {
  if (columns.isEmpty) {
    final sorted = [...items];
    sorted.sort((a, b) {
      final p = a.page.compareTo(b.page);
      if (p != 0) return p;
      final t = _pyRound(a.top).compareTo(_pyRound(b.top));
      if (t != 0) return t;
      return a.x0.compareTo(b.x0);
    });
    return sorted;
  }
  final bands = <({double lo, double hi})>[];
  for (var i = 0; i < columns.length; i++) {
    bands.add((
      lo: columns[i] - 20,
      hi: i + 1 < columns.length ? columns[i + 1] - 10 : double.infinity,
    ));
  }
  final byPage = <int, List<PdfItem>>{};
  for (final it in items) {
    byPage.putIfAbsent(it.page, () => []).add(it);
  }
  final pages = byPage.keys.toList()..sort();
  final ordered = <PdfItem>[];
  for (final page in pages) {
    final pageItems = byPage[page]!;
    final placed = <int>{};
    for (final band in bands) {
      final bandItems = <(int, PdfItem)>[];
      for (var i = 0; i < pageItems.length; i++) {
        final it = pageItems[i];
        if (it.x0 >= band.lo && it.x0 < band.hi && !placed.contains(i)) {
          bandItems.add((i, it));
        }
      }
      bandItems.sort((a, b) {
        final t = _pyRound(a.$2.top).compareTo(_pyRound(b.$2.top));
        if (t != 0) return t;
        return a.$2.x0.compareTo(b.$2.x0);
      });
      for (final pair in bandItems) {
        placed.add(pair.$1);
        ordered.add(pair.$2);
      }
    }
    final leftovers = <PdfItem>[];
    for (var i = 0; i < pageItems.length; i++) {
      if (!placed.contains(i)) leftovers.add(pageItems[i]);
    }
    if (leftovers.isNotEmpty) {
      leftovers.sort((a, b) {
        final t = _pyRound(a.top).compareTo(_pyRound(b.top));
        if (t != 0) return t;
        return a.x0.compareTo(b.x0);
      });
      ordered.addAll(leftovers);
    }
  }
  return ordered;
}

class _QuestionBuilder {
  _QuestionBuilder(this.num);

  final int num;
  final List<PdfItem> stem = [];
  final List<PdfOption> opts = [];
  final List<({String? marker, String? kind})> raw = [];
}

Map<String, String> _assignRoles(List<_QuestionBuilder> questions) {
  final markerCounts = <Map<String, int>>[];
  final allSymbols = <String>{};
  for (final q in questions) {
    final counts = <String, int>{};
    for (final opt in q.raw) {
      final mk = opt.marker;
      if (mk != null) {
        counts[mk] = (counts[mk] ?? 0) + 1;
        allSymbols.add(mk);
      }
    }
    markerCounts.add(counts);
  }

  if (allSymbols.isEmpty) {
    throw PdfFormatException(
      'Question ${questions[0].num} has answer options but no '
      'correct-answer mark was found.\n\nExam Trainer can recognise check '
      'marks (√ ✓ ✔ ☑), filled circles/boxes (● ■), cross marks (× ✗) and '
      'lettered options with a mark. If this PDF only uses colours or '
      'highlighting, it cannot be read reliably.',
    );
  }

  final roles = <String, String>{};
  if (allSymbols.any(checkMarks.contains)) {
    for (final sym in allSymbols) {
      roles[sym] = checkMarks.contains(sym) ? 'correct' : 'wrong';
    }
  } else if (allSymbols.any(crossMarks.contains)) {
    throw PdfFormatException(
      'The PDF uses cross marks (× / ✗) to identify wrong answers, but no '
      'correct-answer marker was found.\n\nUse a check mark (√ / ✓) or a '
      'filled circle/box for the correct answer, or add an explicit answer '
      'key.',
    );
  } else if (allSymbols.any(filledMarks.contains)) {
    for (final sym in allSymbols) {
      roles[sym] = filledMarks.contains(sym) ? 'correct' : 'wrong';
    }
  } else if (allSymbols.any(emptyMarks.contains)) {
    throw PdfFormatException(
      'The PDF uses only empty circles/boxes for its options, so the correct '
      'answer cannot be identified.\n\nMark the correct option with a check '
      'mark (√ / ✓) or a filled circle/box.',
    );
  } else {
    throw PdfFormatException(
      'The options use the same bullet symbol without a clear '
      'correct-answer marker.\n\nMark the correct option with a check mark '
      '(√ / ✓) or a filled circle/box.',
    );
  }

  for (var i = 0; i < questions.length; i++) {
    final q = questions[i];
    final counts = markerCounts[i];
    final correct = counts.entries
        .where((e) => roles[e.key] == 'correct')
        .fold<int>(0, (sum, e) => sum + e.value);
    final total = q.raw.length;
    if (total < 2) {
      throw PdfFormatException(
        'Question ${q.num} has $total recognised answer option(s); at least '
        '2 are required.',
      );
    }
    if (correct == 0) {
      throw PdfFormatException(
        'Question ${q.num} has no option marked as the correct answer.\n\n'
        'Supported correct-answer marks: √ ✓ ✔ ☑ ● ■ ◉.',
      );
    }
    if (correct > 1) {
      throw PdfFormatException(
        'Question ${q.num} has $correct options marked as correct. The '
        'correct answers cannot be determined reliably.\n\nUse exactly one '
        'correct-answer mark per question.',
      );
    }
  }
  return roles;
}

String legacyNoCorrectErrorMessage() =>
    'This PDF uses the legacy bullet (•) options but has no check mark (√) '
    'for the correct answer.\n\nExam Trainer will not import it with an empty '
    'answer key. Add a √ marker to the correct option, or use a supported '
    'marker layout.';

String recognitionErrorMessage() =>
    'No questions were found in a recognised layout.\n\n'
    'Supported layouts: numbered questions ("12.", "12)", "(12)" or "12:") '
    'and answer options with a clear marker (√/✓ = correct, ●/■ = '
    'filled/selected, ○/□/• = not selected), or lettered options (A), B), ...) '
    'that carry a correctness mark.\n\nIf the PDF uses coloured highlights, '
    'images or drawn shapes for its answers, it cannot be read reliably. '
    'Convert the PDF to text markers and try again.';

/// Tries to recognise a non-legacy exam layout.
///
/// Returns `(questions, profile)` when a reliable format is found, or null
/// when no question numbering style is present. Throws [PdfFormatException]
/// when a layout is recognised but cannot be interpreted with confidence.
({List<PdfQuestion> questions, Map<String, Object?> profile})? detectAndGroup(
  List<PdfItem> items,
) {
  if (items.isEmpty) return null;
  final textItems = items.whereType<PdfTextItem>().toList();
  if (textItems.isEmpty) return null;

  final minXByPage = <int, double>{};
  for (final it in textItems) {
    final current = minXByPage[it.page];
    if (current == null || it.x0 < current) minXByPage[it.page] = it.x0;
  }

  final glued = _glueMarkers(items);

  int? bestScore;
  String? bestName;
  RegExp? bestRe;
  List<_Start> bestAccepted = const [];
  List<double> bestColumns = const [];

  for (final style in questionStyles) {
    final accepted = _acceptedStarts(glued, style.re, minXByPage);
    if (accepted.isEmpty) continue;
    final columns = <double>{
      for (final start in accepted) (start.item.x0 * 10).round() / 10,
    }.toList()..sort();
    if (bestScore == null || accepted.length > bestScore) {
      bestScore = accepted.length;
      bestName = style.name;
      bestRe = style.re;
      bestAccepted = accepted;
      bestColumns = columns;
    }
  }
  if (bestRe == null) return null;

  final starts = <String, ({int num, String rest})>{};
  for (final start in bestAccepted) {
    starts[_startKey(
      start.item.page,
      start.item.top,
      start.item.x0,
      start.num,
    )] = (
      num: start.num,
      rest: start.rest,
    );
  }

  final ordered = _orderItems(glued, bestColumns);
  final questions = <_QuestionBuilder>[];
  _QuestionBuilder? cur;
  String? state;

  for (final it in ordered) {
    var isStart = false;
    var qnum = 0;
    var qrest = '';
    if (it is PdfTextItem) {
      final m = bestRe.firstMatch(_strip(it.text));
      if (m != null) {
        qnum = _parseNum(m.group(1)!);
        qrest = m.group(2)!;
        isStart = starts.containsKey(_startKey(it.page, it.top, it.x0, qnum));
      }
    }
    if (isStart) {
      cur = _QuestionBuilder(qnum);
      questions.add(cur);
      state = 'stem';
      if (qrest.trim().isNotEmpty) {
        cur.stem.add((it as PdfTextItem).copyWith(text: qrest.trim()));
      }
      continue;
    }
    final q = cur;
    if (q == null) continue;
    final opt = it is PdfTextItem ? splitOption(it.text) : null;
    if (opt != null) {
      final bodyItem = it is PdfTextItem
          ? it.copyWith(text: opt.body, isOption: true)
          : it;
      state = 'options';
      q.opts.add(PdfOption(correct: false, items: [bodyItem]));
      q.raw.add((marker: opt.marker, kind: opt.kind));
    } else if (state == 'options' && q.opts.isNotEmpty) {
      q.opts.last.items.add(it);
    } else {
      q.stem.add(it);
    }
  }

  if (questions.isEmpty) return null;
  for (var i = 1; i < questions.length; i++) {
    if (questions[i].num <= questions[i - 1].num) {
      throw PdfFormatException(
        'Question numbers do not increase consistently '
        '(${questions.map((q) => q.num).join(', ')}). The exam layout '
        'cannot be read reliably.',
      );
    }
  }

  final roles = _assignRoles(questions);
  final result = <PdfQuestion>[];
  for (final q in questions) {
    for (var i = 0; i < q.opts.length; i++) {
      final marker = q.raw[i].marker;
      if (marker != null && roles[marker] == 'correct') {
        final old = q.opts[i];
        q.opts[i] = PdfOption(correct: true, items: old.items);
      }
    }
    result.add(PdfQuestion(num: q.num, stem: q.stem, opts: q.opts));
  }
  return (
    questions: result,
    profile: {
      'profile': 'symbol-or-letter',
      'numbering': bestName,
      'columns': bestColumns.length,
    },
  );
}

String _startKey(int page, double top, double x0, int num) =>
    '$page|${(top * 100).round()}|${(x0 * 100).round()}|$num';
