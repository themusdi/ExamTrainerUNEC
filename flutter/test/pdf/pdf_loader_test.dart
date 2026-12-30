// Tests for PDF hashing, the gzip parse cache, loader errors and progress.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:exam_trainer/core/config.dart';
import 'package:exam_trainer/core/result.dart';
import 'package:exam_trainer/pdf/pdf_loader.dart';
import 'package:exam_trainer/pdf/pdf_parser.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const String _sampleSha =
    'aeb2cfb925581f5e6f12663c6f83a36fbb9aacc7f8a993798e82109684449183';
const String _realPdfSha =
    'a047616e00fcfc6544d4446c6c3906e20b95535deaf6cffedfd678bfb972a162';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const samplePdf = 'test/fixtures/pdf/sample_40.pdf';
  final sampleRef = jsonDecode(
    File('test/fixtures/reference/sample_40.json').readAsStringSync(),
  ) as Map<String, Object?>;
  final refQuestions = sampleRef['questions']! as List<Object?>;
  final pythonCache = File(
    'test/fixtures/cache/$_sampleSha.v${AppConfig.parserVersion}.json.gz',
  );

  late Directory temp;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('pdf_loader_test');
  });

  tearDown(() {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test('fileSha256 matches Python for sample and real PDF', () {
    expect(fileSha256(samplePdf), _sampleSha);
    final realPdf = File('../example/UNEC__1766473181.pdf');
    if (realPdf.existsSync()) {
      expect(fileSha256(realPdf.path), _realPdfSha);
    }
  });

  test('fileSha256 streams chunks and reports monotonic progress', () {
    final size = File(samplePdf).lengthSync();
    final progress = <(int, int)>[];
    final digest = fileSha256(
      samplePdf,
      chunk: 4096,
      progress: (done, total) => progress.add((done, total)),
    );
    expect(digest, _sampleSha);
    expect(progress, isNotEmpty);
    expect(progress.last, (size, size));
    var previous = 0;
    for (final (done, total) in progress) {
      expect(total, size);
      expect(done, greaterThanOrEqualTo(previous));
      expect(done, lessThanOrEqualTo(size));
      previous = done;
    }
  });

  test('fileSha256 handles an empty file without progress calls', () {
    final empty = File(p.join(temp.path, 'empty.bin'))..writeAsBytesSync([]);
    final progress = <(int, int)>[];
    final digest = fileSha256(
      empty.path,
      progress: (done, total) => progress.add((done, total)),
    );
    expect(digest, sha256.convert(const []).toString());
    expect(progress, isEmpty);
  });

  test('cache path uses sha and parser version', () {
    final sha = List.filled(64, 'a').join();
    final path = parseCachePath('/tmp/cache', sha);
    expect(path, p.join('/tmp/cache', '$sha.v1.json.gz'));
    expect(
      parseCachePath('/tmp/cache', sha, parserVersion: 7),
      p.join('/tmp/cache', '$sha.v7.json.gz'),
    );
  });

  test('cache path rejects non-SHA-256 digests and path traversal', () {
    for (final bad in ['abc', '../evil', 'a' * 63, 'g' * 64, '']) {
      expect(() => parseCachePath('/tmp/cache', bad), throwsArgumentError);
    }
  });

  test('reads the Python-generated gzip cache before touching the PDF', () {
    expect(pythonCache.existsSync(), isTrue);
    final cacheDir = Directory(p.join(temp.path, 'cache'))..createSync();
    File(pythonCache.path).copySync(parseCachePath(cacheDir.path, _sampleSha));
    final progress = <(int, int)>[];
    final questions = loadQuestions(
      p.join(temp.path, 'missing.pdf'),
      _sampleSha,
      cacheDir.path,
      progress: (done, total) => progress.add((done, total)),
    );
    expect(questions, hasLength(40));
    expect(questions.map((q) => q.num).toList(), [
      for (var i = 1; i <= 40; i++) i,
    ]);
    expect(progress, [(1, 1)]);
    expect(questionsToJson(questions), equals(refQuestions));
    expect([
      for (final q in questions) fingerprint(q),
    ], sampleRef['fingerprints']);
  });

  test('parses, writes a Python-compatible cache, and reloads from it', () {
    final cacheDir = Directory(p.join(temp.path, 'cache'))..createSync();
    final progress = <(int, int)>[];
    final questions = loadQuestions(
      samplePdf,
      _sampleSha,
      cacheDir.path,
      progress: (done, total) => progress.add((done, total)),
    );
    expect(questions, hasLength(40));
    expect(progress, [(1, 6), (2, 6), (3, 6), (4, 6), (5, 6), (6, 6)]);

    final cacheFile = File(parseCachePath(cacheDir.path, _sampleSha));
    expect(cacheFile.existsSync(), isTrue);
    final decoded = jsonDecode(
      utf8.decode(gzip.decode(cacheFile.readAsBytesSync())),
    ) as List<Object?>;
    expect(decoded, equals(questionsToJson(questions)));
    final first = decoded.first! as Map<String, Object?>;
    expect(first.keys.toList(), ['num', 'stem', 'opts']);
    final item =
        (first['stem']! as List<Object?>).first! as Map<String, Object?>;
    expect(item.keys.toList(), [
      'k',
      'p',
      'top',
      'bot',
      'x0',
      'x1',
      'text',
      'maxx',
    ]);

    // A cache hit does not require the PDF to exist and reports (1, 1).
    final hitProgress = <(int, int)>[];
    final cached = loadQuestions(
      p.join(temp.path, 'gone.pdf'),
      _sampleSha,
      cacheDir.path,
      progress: (done, total) => hitProgress.add((done, total)),
    );
    expect(questionsToJson(cached), equals(questionsToJson(questions)));
    expect(hitProgress, [(1, 1)]);

    // useCache: false parses the real PDF even with the cache present.
    final freshProgress = <(int, int)>[];
    final fresh = loadQuestions(
      samplePdf,
      _sampleSha,
      cacheDir.path,
      useCache: false,
      progress: (done, total) => freshProgress.add((done, total)),
    );
    expect(fresh, hasLength(40));
    expect(freshProgress.first, (1, 6));
    expect(freshProgress.last, (6, 6));

    // Without the cache and without the PDF, the friendly error is raised.
    cacheFile.deleteSync();
    expect(
      () => loadQuestions(
        p.join(temp.path, 'gone.pdf'),
        _sampleSha,
        cacheDir.path,
      ),
      throwsA(
        isA<PdfLoadError>().having(
          (e) => e.message,
          'message',
          startsWith('The file cannot be opened: '),
        ),
      ),
    );
  });

  test('corrupt or invalid caches are ignored and rebuilt', () {
    final cacheDir = Directory(p.join(temp.path, 'cache'))..createSync();
    final cacheFile = File(parseCachePath(cacheDir.path, _sampleSha));
    final badPayloads = <List<int>>[
      utf8.encode('not gzip data'),
      gzip.encode(utf8.encode('[]')),
      gzip.encode(utf8.encode('{}')),
      gzip.encode(utf8.encode('[{}]')),
      gzip.encode(utf8.encode('[{"num": 1, "opts": []}]')),
      gzip.encode(utf8.encode('[{"num": 1, "stem": "bad", "opts": []}]')),
    ];
    for (var i = 0; i < badPayloads.length; i++) {
      cacheFile.writeAsBytesSync(badPayloads[i]);
      final progress = <(int, int)>[];
      final questions = loadQuestions(
        samplePdf,
        _sampleSha,
        cacheDir.path,
        progress: (done, total) => progress.add((done, total)),
      );
      expect(questions, hasLength(40), reason: 'payload $i');
      expect(progress.first, (1, 6), reason: 'payload $i');
      final decoded = jsonDecode(
        utf8.decode(gzip.decode(cacheFile.readAsBytesSync())),
      );
      expect(
        decoded,
        equals(questionsToJson(questions)),
        reason: 'payload $i rewritten',
      );
    }
  });

  test('friendly errors for non-PDF, missing, damaged and empty PDFs', () {
    final missingProgress = <(int, int)>[];
    expect(
      () => loadQuestions(
        p.join(temp.path, 'nothere.pdf'),
        List.filled(64, '0').join(),
        temp.path,
        progress: (done, total) => missingProgress.add((done, total)),
      ),
      throwsA(
        isA<PdfLoadError>().having(
          (e) => e.message,
          'message',
          contains('The file cannot be opened: '),
        ),
      ),
    );
    expect(missingProgress, isEmpty);

    final notPdf = File(p.join(temp.path, 'x.pdf'))
      ..writeAsStringSync('hello world');
    expect(
      () => loadQuestions(notPdf.path, List.filled(64, '0').join(), temp.path),
      throwsA(
        isA<PdfLoadError>().having((e) => e.message, 'message', notPdfMessage),
      ),
    );

    final broken = File(p.join(temp.path, 'broken.pdf'))
      ..writeAsBytesSync(utf8.encode('%PDF-1.4\n garbage garbage'));
    expect(
      () => loadQuestions(broken.path, List.filled(64, '0').join(), temp.path),
      throwsA(
        isA<PdfLoadError>().having(
          (e) => e.message,
          'message',
          contains(
            'The PDF could not be read - it may be damaged, encrypted or unsupported',
          ),
        ),
      ),
    );

    const noQuestions = 'test/fixtures/pdf/no_questions.pdf';
    final noQuestionsSha = fileSha256(noQuestions);
    final cacheDir = Directory(p.join(temp.path, 'cache'))..createSync();
    expect(
      () => loadQuestions(noQuestions, noQuestionsSha, cacheDir.path),
      throwsA(
        isA<PdfLoadError>().having(
          (e) => e.message,
          'message',
          noQuestionsMessage,
        ),
      ),
    );
    expect(
      File(parseCachePath(cacheDir.path, noQuestionsSha)).existsSync(),
      isFalse,
    );
  });

  test('missing cache directory still returns questions', () {
    final questions = loadQuestions(
      samplePdf,
      _sampleSha,
      p.join(temp.path, 'no_such_dir'),
    );
    expect(questions, hasLength(40));
  });

  test('cancellation from progress aborts and does not write the cache', () {
    final cacheDir = Directory(p.join(temp.path, 'cache'))..createSync();
    final calls = <int>[];
    expect(
      () => loadQuestions(
        samplePdf,
        _sampleSha,
        cacheDir.path,
        progress: (done, total) {
          calls.add(done);
          if (done == 2) throw const CancelledError();
        },
      ),
      throwsA(isA<CancelledError>()),
    );
    expect(calls, [1, 2]);
    expect(
      File(parseCachePath(cacheDir.path, _sampleSha)).existsSync(),
      isFalse,
    );
  });
}
