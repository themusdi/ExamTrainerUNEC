/// One PDF's questions, text previews, and lazily cropped picture blocks.
///
/// Port of `question_bank.py`:
///
/// * `q` keeps the first question for a duplicate number; `numbers` is sorted.
/// * `preview`, `plain`, `fp`, `fingerprints`, `numForFp` are text-only.
/// * `load` renders and crops picture/formula blocks at [scale] (2.0), keeps
///   at most [maxRenderedPages] full pages, and at most [maxCachedQuestions]
///   loaded question block lists (LRU; audit PF-1). Missing/unreadable pages
///   become the text placeholder `[picture not available]`.
/// * `close` releases the PDF handle, rendered pages, and block caches; text
///   previews/plain/fingerprints remain usable.
library;

import 'dart:math' as math;

import 'pdf_models.dart';
import 'pdf_parser.dart';
import 'pdf_text_layout.dart';
import 'pdfium_source.dart';

/// Placeholder used when a picture cannot be cropped any more.
const String missingImageText = '[picture not available]';

/// One block of a loaded question: styled text or a cropped picture.
sealed class BankBlock {
  const BankBlock();
}

final class BankTextBlock extends BankBlock {
  const BankTextBlock(this.text);

  final String text;
}

final class BankImageBlock extends BankBlock {
  const BankImageBlock(this.image);

  final PdfBitmap image;
}

/// One option variant after layout: its correctness and rendered blocks.
typedef BankOptionBlocks = ({bool correct, List<BankBlock> blocks});

/// Loaded stem and option blocks of one question.
typedef BankLoadedQuestion = ({
  List<BankBlock> stem,
  List<BankOptionBlocks> opts,
});

/// Bounded caches and text/rendering helpers for a single PDF's questions.
class QuestionBank {
  QuestionBank({
    required this.path,
    required List<PdfQuestion> questions,
    this.pdfId,
    this.name = '',
    this.maxRenderedPages = defaultMaxRenderedPages,
    this.maxCachedQuestions = defaultMaxCachedQuestions,
  }) : assert(maxRenderedPages > 0),
       assert(maxCachedQuestions > 0) {
    for (final question in questions) {
      q.putIfAbsent(question.num, () => question);
    }
    numbers = q.keys.toList()..sort();
  }

  /// Matching `Bank`: 4 rendered pages (Python evicts one when > 3 exist).
  static const int defaultMaxRenderedPages = 4;

  /// Matching the bound Python checks in `close` (150 loaded questions).
  static const int defaultMaxCachedQuestions = 150;

  /// PDF path. Mutable because a moved/removed file turns crops into
  /// placeholders instead of failing.
  String path;
  int? pdfId;
  String name;

  final int maxRenderedPages;
  final int maxCachedQuestions;

  /// First question wins for a duplicate number, like `dict.setdefault`.
  final Map<int, PdfQuestion> q = <int, PdfQuestion>{};
  late final List<int> numbers;

  final Map<int, String> _fps = <int, String>{};
  Map<String, int>? _fpToNum;

  PdfiumRenderSession? _doc;
  final Map<int, PdfBitmap> _pages = <int, PdfBitmap>{};
  final Map<int, BankLoadedQuestion> _blocksCache = <int, BankLoadedQuestion>{};

  // ---------------------------------------------------------------- identity
  String fp(int num) {
    final cached = _fps[num];
    if (cached != null) return cached;
    final question = q[num];
    if (question == null) {
      throw StateError('No question $num');
    }
    final value = fingerprint(question);
    _fps[num] = value;
    return value;
  }

  Map<int, String> fingerprints() => {for (final n in numbers) n: fp(n)};

  int? numForFp(String fpValue) {
    var map = _fpToNum;
    if (map == null) {
      map = <String, int>{};
      for (final n in numbers) {
        map.putIfAbsent(fp(n), () => n);
      }
      _fpToNum = map;
    }
    return map[fpValue];
  }

  // ----------------------------------------------------- text only (no render)
  /// First [limit] code points of the stem text; `[question with pictures]`
  /// when the stem has no text.
  String preview(int num, {int limit = 110}) {
    final question = q[num];
    if (question == null) return '';
    final raw = [
      for (final item in question.stem)
        if (item is PdfTextItem) item.text,
    ].join(' ');
    return _formatPreview(raw, limit: limit);
  }

  /// Text and option summary for JSON export / reports.
  Map<String, Object?> plain(int num) {
    final question = q[num];
    if (question == null) {
      throw StateError('No question $num');
    }
    String textOf(List<PdfItem> items) {
      final lines = [
        for (final item in items)
          if (item is PdfTextItem) item,
      ];
      return lines.isEmpty ? '' : pyStrip(joinLines(lines));
    }

    return {
      'number': num,
      'text': textOf(question.stem),
      'options': [
        for (final option in question.opts)
          {
            'text': textOf(option.items),
            'correct': option.correct,
            'has_image': option.items.any((item) => item is PdfImageItem),
          },
      ],
      'images': question.stem.whereType<PdfImageItem>().length,
    };
  }

  // ----------------------------------------------------------- rendering
  PdfBitmap _renderPage(int pageIndex) {
    var doc = _doc;
    if (doc == null) {
      doc = PdfiumRenderSession.openFile(path);
      _doc = doc;
    }
    final cached = _pages.remove(pageIndex);
    if (cached != null) {
      _pages[pageIndex] = cached; // LRU touch
      return cached;
    }
    final rendered = doc.renderPage(pageIndex, scale: scale);
    while (_pages.length >= maxRenderedPages) {
      _pages.remove(_pages.keys.first);
    }
    _pages[pageIndex] = rendered;
    return rendered;
  }

  PdfBitmap? _crop(int page, double x0, double top, double x1, double bot) {
    try {
      final image = _renderPage(page);
      final left = math.max(0, (x0 * scale).toInt());
      final topPx = math.max(0, (top * scale).toInt());
      final right = math.min(image.width, (x1 * scale).toInt() + 1);
      final bottom = math.min(image.height, (bot * scale).toInt() + 1);
      if (right <= left || bottom <= topPx) return null;
      return image.crop(left, topPx, right, bottom);
    } catch (_) {
      // File moved / damaged / page missing -> placeholder.
      return null;
    }
  }

  BankBlock _imageBlock(
    int page,
    double x0,
    double top,
    double x1,
    double bot,
  ) {
    final image = _crop(page, x0, top, x1, bot);
    return image == null
        ? const BankTextBlock(missingImageText)
        : BankImageBlock(image);
  }

  List<BankBlock> _blocks(List<PdfItem> items) {
    final images = [
      for (final item in items)
        if (item is PdfImageItem) item,
    ];
    final out = <BankBlock>[];
    final buf = <PdfTextItem>[];

    void flush() {
      if (buf.isEmpty) return;
      final text = pyStrip(joinLines(List<PdfTextItem>.of(buf)));
      if (text.isNotEmpty) out.add(BankTextBlock(text));
      buf.clear();
    }

    for (final item in items) {
      if (item is PdfImageItem) {
        flush();
        out.add(
          _imageBlock(
            item.page,
            item.x0 - 2,
            item.top - 2,
            item.x1 + 2,
            item.bottom + 2,
          ),
        );
        continue;
      }
      final text = item as PdfTextItem;
      final h = text.bottom - text.top;
      final hit = [
        for (final image in images)
          if (image.page == text.page &&
              math.min(text.bottom, image.bottom) -
                      math.max(text.top, image.top) >
                  0.5 * h)
            image,
      ];
      if (hit.isNotEmpty) {
        // Formula sitting inside the text line.
        flush();
        final left = text.isOption ? 44.0 : text.x0 - 1;
        var right = text.x1;
        for (final image in hit) {
          if (image.x1 > right) right = image.x1;
        }
        out.add(
          _imageBlock(
            text.page,
            left,
            text.top - 1,
            right + 2,
            text.bottom + 1,
          ),
        );
      } else {
        buf.add(text);
      }
    }
    flush();
    if (out.any((block) => block is BankImageBlock)) {
      out.removeWhere(
        (block) => block is BankTextBlock && junkRe.hasMatch(block.text),
      );
    }
    return out;
  }

  /// Returns (and caches) the stem and option blocks for question [num].
  BankLoadedQuestion load(int num) {
    final cached = _blocksCache.remove(num);
    if (cached != null) {
      _blocksCache[num] = cached; // LRU touch
      return cached;
    }
    final question = q[num];
    if (question == null) {
      throw StateError('No question $num');
    }
    final loaded = (
      stem: _blocks(question.stem),
      opts: <BankOptionBlocks>[
        for (final option in question.opts)
          (correct: option.correct, blocks: _blocks(option.items)),
      ],
    );
    _blocksCache[num] = loaded;
    while (_blocksCache.length > maxCachedQuestions) {
      _blocksCache.remove(_blocksCache.keys.first);
    }
    return loaded;
  }

  /// Releases the PDF handle, rendered pages and block caches.
  ///
  /// Text-only helpers (`preview`, `plain`, `fp`) stay usable; loading a
  /// question after `close` renders from [path] again (or produces the
  /// placeholder when the file is gone).
  void close() {
    _pages.clear();
    final doc = _doc;
    if (doc != null) {
      try {
        doc.close();
      } catch (_) {
        // Ignore close errors, like the Python reference.
      }
      _doc = null;
    }
    _blocksCache.clear();
  }

  /// Current number of cached full rendered pages (for tests/bounds).
  int get debugRenderedPageCacheSize => _pages.length;

  /// Current number of cached loaded question block lists (for tests/bounds).
  int get debugLoadedQuestionCacheSize => _blocksCache.length;

  /// Python `preview` formatting: collapse whitespace, limit code points.
  String _formatPreview(String rawText, {required int limit}) {
    final parts = <String>[];
    final runes = rawText.runes.toList();
    var start = -1;
    for (var i = 0; i < runes.length; i++) {
      if (isPyWhitespace(String.fromCharCode(runes[i]))) {
        if (start >= 0) {
          parts.add(String.fromCharCodes(runes.sublist(start, i)));
          start = -1;
        }
      } else if (start < 0) {
        start = i;
      }
    }
    if (start >= 0) parts.add(String.fromCharCodes(runes.sublist(start)));
    final txt = parts.join(' ');
    if (txt.isEmpty) return '[question with pictures]';
    final txtRunes = txt.runes.toList();
    if (txtRunes.length <= limit) return txt;
    final head = pyStrip(String.fromCharCodes(txtRunes.sublist(0, limit - 1)));
    return '$head\u2026';
  }
}
