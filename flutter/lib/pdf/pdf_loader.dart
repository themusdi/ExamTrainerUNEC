/// Loading questions from a PDF, with the Python-compatible gzip parse cache.
///
/// Port of the cache/error part of `pdf_parser.py`:
///
/// * `file_sha256` streams the file in 1 MiB chunks and reports progress.
/// * Cache files live at `<cacheDir>/<sha>.v<parserVersion>.json.gz` and hold
///   the same JSON structure as Python (`num`, `stem`, `opts`; item keys
///   `k,p,top,bot,x0,x1` plus `text,maxx` or optional `opt`).
/// * Invalid/corrupt caches are ignored and rebuilt; cache write errors are
///   ignored, like the Python reference.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../core/config.dart';
import '../core/result.dart';
import 'pdf_format.dart';
import 'pdf_models.dart';
import 'pdf_parser.dart';
import 'pdfium_engine.dart';

/// Python's `PDFLoadError` message for a PDF without a single question.
const String noQuestionsMessage =
    'No questions were found in this PDF.\n\n'
    'Questions must start with a number ("12. text") and every variant with  '
    '\u2022  (wrong) or \u221a  (correct).';

/// Error shown after a cache miss and before reading the PDF bytes.
const String notPdfMessage = 'This file is not a PDF document.';

/// Streams [path] through SHA-256 in [chunk]-byte reads.
///
/// The digest is lower-case hex, identical to `pdf_parser.file_sha256`.
/// Progress reports `(min(done, size), max(1, size))` after each chunk.
String fileSha256(
  String path, {
  void Function(int done, int total)? progress,
  int chunk = 1 << 20,
}) {
  final size = File(path).lengthSync();
  final total = size < 1 ? 1 : size;
  final input = File(path).openSync();
  try {
    final sink = _DigestSink();
    final hasher = sha256.startChunkedConversion(sink);
    final buffer = Uint8List(chunk);
    var done = 0;
    while (true) {
      final read = input.readIntoSync(buffer);
      if (read == 0) break;
      hasher.add(Uint8List.sublistView(buffer, 0, read));
      done += read;
      progress?.call(done > total ? total : done, total);
    }
    hasher.close();
    return sink.value.toString();
  } finally {
    input.closeSync();
  }
}

class _DigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) {
    value = data;
  }

  @override
  void close() {}
}

final RegExp _sha256Pattern = RegExp(r'^[0-9a-fA-F]{64}$');

/// `<cacheDir>/<sha>.v<parserVersion>.json.gz`, matching `pdf_parser._cache_path`.
///
/// [sha] must be a 64-character hexadecimal SHA-256 digest; anything else
/// (for example a path-traversal string from a damaged database) is rejected.
String parseCachePath(
  String cacheDir,
  String sha, {
  int parserVersion = AppConfig.parserVersion,
}) {
  if (!_sha256Pattern.hasMatch(sha)) {
    throw ArgumentError.value(sha, 'sha', 'Not a SHA-256 digest');
  }
  return p.join(cacheDir, '${sha.toLowerCase()}.v$parserVersion.json.gz');
}

/// Converts parsed questions to the Python cache JSON structure.
///
/// Map insertion order matches the Python reference so the serialized JSON is
/// directly comparable/diffable even though whitespace is compact.
List<Map<String, Object?>> questionsToJson(List<PdfQuestion> questions) => [
  for (final q in questions)
    {
      'num': q.num,
      'stem': [for (final item in q.stem) _itemToJson(item)],
      'opts': [
        for (final o in q.opts)
          {
            'correct': o.correct,
            'items': [for (final item in o.items) _itemToJson(item)],
          },
      ],
    },
];

Map<String, Object?> _itemToJson(PdfItem item) => switch (item) {
  PdfTextItem t => {
    'k': 't',
    'p': t.page,
    'top': t.top,
    'bot': t.bottom,
    'x0': t.x0,
    'x1': t.x1,
    'text': t.text,
    'maxx': t.maxx,
    if (t.isOption) 'opt': true,
  },
  PdfImageItem i => {
    'k': 'i',
    'p': i.page,
    'top': i.top,
    'bot': i.bottom,
    'x0': i.x0,
    'x1': i.x1,
  },
};

/// Converts cache JSON back to [PdfQuestion] objects.
///
/// Throws [FormatException] if the payload is not a valid question list.
List<PdfQuestion> questionsFromJson(Object? data) {
  if (data is! List) {
    throw const FormatException('Cache payload is not a list');
  }
  final questions = <PdfQuestion>[];
  for (final entry in data) {
    if (entry is! Map) {
      throw const FormatException('Question entry is not an object');
    }
    if (!entry.containsKey('num') || !entry.containsKey('opts')) {
      throw const FormatException('Question entry lacks num/opts');
    }
    final numValue = entry['num'];
    final stemValue = entry['stem'];
    final optsValue = entry['opts'];
    if (numValue is! num || stemValue is! List || optsValue is! List) {
      throw const FormatException('Question entry has invalid fields');
    }
    questions.add(
      PdfQuestion(
        num: numValue.toInt(),
        stem: [for (final item in stemValue) _itemFromJson(item)],
        opts: [
          for (final option in optsValue)
            if (option is Map)
              PdfOption(
                correct: option['correct'] == true,
                items: [
                  for (final item in (option['items'] as List? ?? const []))
                    _itemFromJson(item),
                ],
              )
            else
              throw const FormatException('Option entry is not an object'),
        ],
      ),
    );
  }
  return questions;
}

PdfItem _itemFromJson(Object? value) {
  if (value is! Map) {
    throw const FormatException('Item entry is not an object');
  }
  double number(String key) {
    final v = value[key];
    if (v is! num) throw FormatException('Item field $key is not numeric');
    return v.toDouble();
  }

  final pageValue = value['p'];
  if (pageValue is! num) throw const FormatException('Item field p is invalid');
  final page = pageValue.toInt();
  final top = number('top');
  final bottom = number('bot');
  final x0 = number('x0');
  final x1 = number('x1');
  switch (value['k']) {
    case 't':
      final text = value['text'];
      if (text is! String) {
        throw const FormatException('Text item field text is invalid');
      }
      return PdfTextItem(
        page: page,
        top: top,
        bottom: bottom,
        x0: x0,
        x1: x1,
        text: text,
        maxx: number('maxx'),
        isOption: value['opt'] == true,
      );
    case 'i':
      return PdfImageItem(page: page, top: top, bottom: bottom, x0: x0, x1: x1);
    default:
      throw const FormatException('Unknown item kind');
  }
}

/// Reads a gzip cache, returning null when it is missing, corrupt or has an
/// invalid shape (the PDF is then parsed again and the cache rewritten).
List<PdfQuestion>? _readCache(String path) {
  try {
    final bytes = File(path).readAsBytesSync();
    final text = utf8.decode(gzip.decode(bytes));
    final data = jsonDecode(text);
    if (data is! List || data.isEmpty) return null;
    for (final entry in data) {
      if (entry is! Map ||
          !entry.containsKey('num') ||
          !entry.containsKey('opts')) {
        return null;
      }
    }
    return questionsFromJson(data);
  } catch (_) {
    return null;
  }
}

/// Writes a gzip cache via a temporary file and rename; failures are ignored.
void _writeCache(String path, List<PdfQuestion> questions) {
  final tmp = File('$path.tmp');
  try {
    final payload = gzip.encode(
      utf8.encode(jsonEncode(questionsToJson(questions))),
    );
    tmp.writeAsBytesSync(payload, flush: true);
    try {
      tmp.renameSync(path);
    } on FileSystemException {
      // Windows does not always replace an existing destination atomically.
      final existing = File(path);
      if (existing.existsSync()) existing.deleteSync();
      tmp.renameSync(path);
    }
  } catch (_) {
    try {
      if (tmp.existsSync()) tmp.deleteSync();
    } catch (_) {
      // Best effort cleanup.
    }
  }
}

/// Parses a PDF (or loads the cached parse of exactly this file content).
///
/// [sha] is the SHA-256 of the file content (see [fileSha256]); [cacheDir] is
/// the parse-cache directory. [progress] receives per-page `(done, total)`
/// calls, or `(1, 1)` on a cache hit. Throwing [CancelledError] from the
/// callback aborts the load.
List<PdfQuestion> loadQuestions(
  String path,
  String sha,
  String cacheDir, {
  void Function(int done, int total)? progress,
  bool useCache = true,
}) {
  final cp = parseCachePath(cacheDir, sha);
  if (useCache) {
    final cached = _readCache(cp);
    if (cached != null) {
      progress?.call(1, 1);
      return cached;
    }
  }

  Uint8List head;
  try {
    final file = File(path).openSync();
    try {
      head = file.readSync(2048);
    } finally {
      file.closeSync();
    }
  } on FileSystemException catch (e) {
    throw PdfLoadError(
      'The file cannot be opened: ${e.osError?.message ?? e.message}',
    );
  }
  if (!_containsPdfHeader(head)) {
    throw const PdfLoadError(notPdfMessage);
  }

  PdfExtraction extraction;
  try {
    extraction = PdfiumEngine.extractFile(path, onPage: progress);
  } on CancelledError {
    rethrow;
  } on PdfOpenException catch (e) {
    throw PdfLoadError(e.message);
  } catch (e) {
    throw PdfLoadError(
      'The PDF could not be read - it may be damaged, encrypted or '
      'unsupported (${e.runtimeType}).',
    );
  }

  final items = collectItems(extraction);
  List<PdfQuestion> questions;
  try {
    questions = parseQuestions(items).questions;
  } on PdfFormatException catch (e) {
    throw PdfLoadError(e.message);
  }
  if (questions.isEmpty) {
    throw const PdfLoadError(noQuestionsMessage);
  }
  _writeCache(cp, questions);
  return questions;
}

bool _containsPdfHeader(Uint8List head) {
  for (var i = 0; i + 4 <= head.length; i++) {
    if (head[i] == 0x25 &&
        head[i + 1] == 0x50 &&
        head[i + 2] == 0x44 &&
        head[i + 3] == 0x46) {
      return true;
    }
  }
  return false;
}
