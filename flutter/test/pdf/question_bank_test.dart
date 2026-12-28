// Tests for QuestionBank text helpers, rendering/cropping, caches and close.
import 'dart:convert';
import 'dart:io';

import 'package:exam_trainer/pdf/pdf_loader.dart';
import 'package:exam_trainer/pdf/pdf_models.dart';
import 'package:exam_trainer/pdf/question_bank.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const String _sampleSha =
    'aeb2cfb925581f5e6f12663c6f83a36fbb9aacc7f8a993798e82109684449183';

PdfTextItem _text(
  int num,
  String text, {
  int page = 0,
  double x0 = 12,
  double x1 = 150,
  double top = 100,
  double bottom = 110,
  double? maxx,
  bool option = false,
}) => PdfTextItem(
  page: page,
  top: top,
  bottom: bottom,
  x0: x0,
  x1: x1,
  text: text,
  maxx: maxx ?? x1,
  isOption: option,
);

PdfImageItem _image({
  int page = 0,
  double x0 = 100,
  double x1 = 120,
  double top = 100,
  double bottom = 110,
}) => PdfImageItem(page: page, top: top, bottom: bottom, x0: x0, x1: x1);

PdfQuestion _question(
  int num, {
  required List<PdfItem> stem,
  List<PdfOption>? opts,
}) => PdfQuestion(num: num, stem: stem, opts: opts ?? const []);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late List<PdfQuestion> sampleQuestions;

  setUpAll(() {
    temp = Directory.systemTemp.createTempSync('question_bank_test');
    sampleQuestions = loadQuestions(
      'test/fixtures/pdf/sample_40.pdf',
      _sampleSha,
      p.join(temp.path, 'cache'),
    );
  });

  tearDownAll(() {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test('first question number wins; numbers are sorted', () {
    final first = _question(2, stem: [_text(2, 'first')]);
    final second = _question(2, stem: [_text(2, 'second')]);
    final one = _question(1, stem: [_text(1, 'one')]);
    final bank = QuestionBank(
      path: 'missing.pdf',
      questions: [first, one, second],
    );
    expect(bank.numbers, [1, 2]);
    expect(bank.plain(2)['text'], 'first');
    expect(
      bank.fp(2),
      isNot(QuestionBank(path: 'x', questions: [second]).fp(2)),
    );
  });

  test('preview matches Python formatting, whitespace and limits', () {
    final bank = QuestionBank(
      path: 'missing.pdf',
      questions: [
        _question(
          1,
          stem: [_text(1, '  Hello   world\n'), _text(1, 'again  '), _image()],
        ),
        _question(2, stem: [_image()]),
        _question(3, stem: [_text(3, 'abcdefghi')]),
        _question(4, stem: [_text(4, 'abc   def')]),
        _question(5, stem: [_text(5, 'a\u{1F600}bcd')]),
      ],
    );
    expect(bank.preview(1), 'Hello world again');
    expect(bank.preview(2), '[question with pictures]');
    expect(bank.preview(999), '');
    expect(bank.preview(3, limit: 6), 'abcde\u2026');
    expect(bank.preview(3, limit: 9), 'abcdefghi');
    expect(bank.preview(4, limit: 5), 'abc\u2026');
    expect(bank.preview(4, limit: 7), 'abc def');
    expect(bank.preview(5, limit: 4), 'a\u{1F600}b\u2026');
  });

  test('sample preview/plain/fingerprint match Python reference', () {
    final bank = QuestionBank(
      path: 'test/fixtures/pdf/sample_40.pdf',
      questions: sampleQuestions,
    );
    expect(bank.preview(1), 'What is 1 + 1? Choose the right result.');
    expect(bank.preview(40), 'What is 40 + 40? Choose the right result.');
    expect(bank.preview(0), '');
    expect(bank.plain(1), {
      'number': 1,
      'text': 'What is 1 + 1? Choose the right result.',
      'options': [
        {'text': '3', 'correct': false, 'has_image': false},
        {'text': '2', 'correct': true, 'has_image': false},
        {'text': '1', 'correct': false, 'has_image': false},
        {'text': '101', 'correct': false, 'has_image': false},
      ],
      'images': 0,
    });
    expect(bank.plain(7)['images'], 1);
    expect(bank.fp(1), 'df5b4617c978bb7c');
    expect(bank.numForFp('df5b4617c978bb7c'), 1);
    expect(bank.numForFp('ffffffffffffffff'), isNull);
    expect(bank.fingerprints(), hasLength(40));
    expect(() => bank.fp(999), throwsStateError);
    expect(() => bank.plain(999), throwsStateError);
  });

  test('plain joins wrapped lines and detects option pictures', () {
    final bank = QuestionBank(
      path: 'missing.pdf',
      questions: [
        _question(
          1,
          stem: [
            _text(1, 'A long stem', x0: 12, x1: 140, maxx: 150),
            _text(1, 'continues here', top: 114, x0: 12, x1: 80, maxx: 150),
            _image(),
          ],
          opts: [
            PdfOption(
              correct: true,
              items: [_text(1, 'option text', option: true), _image()],
            ),
          ],
        ),
      ],
    );
    final plain = bank.plain(1);
    expect(plain['text'], 'A long stem continues here');
    expect(plain['images'], 1);
    expect(plain['options'], [
      {'text': 'option text', 'correct': true, 'has_image': true},
    ]);
  });

  test('numForFp returns the lowest question number for duplicate content', () {
    final q2 = _question(
      2,
      stem: [_text(2, 'same', x1: 80)],
      opts: [
        PdfOption(correct: true, items: [_text(2, 'yes', option: true)]),
      ],
    );
    final q5 = _question(
      5,
      stem: [_text(5, 'same', x1: 80)],
      opts: [
        PdfOption(correct: true, items: [_text(5, 'yes', option: true)]),
      ],
    );
    final bank = QuestionBank(path: 'missing.pdf', questions: [q5, q2]);
    expect(bank.fp(2), bank.fp(5));
    expect(bank.numForFp(bank.fp(2)), 2);
  });

  test('blocks and crop pixels match Python QuestionBank reference', () {
    final refDir = Directory('test/fixtures/bank_reference');
    final ref = jsonDecode(
      File('${refDir.path}/bank_reference.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final pdfs = ref['pdfs'] as Map<String, dynamic>;
    var imageCount = 0;
    for (final entry in pdfs.entries) {
      final data = entry.value as Map<String, dynamic>;
      final pdfPath = 'test/fixtures/pdf/${data['file']}';
      final questions = loadQuestions(
        pdfPath,
        data['sha256'] as String,
        p.join(temp.path, 'cache_${entry.key}'),
        useCache: false,
      );
      final bank = QuestionBank(path: pdfPath, questions: questions);
      final refQuestions = data['questions'] as Map<String, dynamic>;
      for (final qEntry in refQuestions.entries) {
        final num = int.parse(qEntry.key);
        final q = qEntry.value as Map<String, dynamic>;
        expect(bank.preview(num), q['preview'], reason: '${entry.key} q$num');
        expect(
          bank.plain(num),
          equals(q['plain']),
          reason: '${entry.key} q$num',
        );
        expect(bank.fp(num), q['fp'], reason: '${entry.key} q$num');

        final loaded = bank.load(num);
        final sides = <String, List<BankBlock>>{'stem': loaded.stem};
        final refSides = <String, List<dynamic>>{
          'stem': q['stem'] as List<dynamic>,
        };
        final refOpts = q['opts'] as List<dynamic>;
        expect(loaded.opts, hasLength(refOpts.length));
        for (var i = 0; i < refOpts.length; i++) {
          final o = refOpts[i] as Map<String, dynamic>;
          expect(
            loaded.opts[i].correct,
            o['correct'],
            reason: '${entry.key} q$num opt$i correct',
          );
          sides['opt$i'] = loaded.opts[i].blocks;
          refSides['opt$i'] = o['blocks'] as List<dynamic>;
        }

        for (final side in sides.keys) {
          final blocks = sides[side]!;
          final rblocks = refSides[side]!;
          expect(
            blocks,
            hasLength(rblocks.length),
            reason: '${entry.key} q$num $side block count',
          );
          for (var i = 0; i < blocks.length; i++) {
            final block = blocks[i];
            final rb = rblocks[i] as Map<String, dynamic>;
            final label = '${entry.key} q$num $side[$i]';
            if (rb['k'] == 't') {
              expect(block, isA<BankTextBlock>(), reason: label);
              expect((block as BankTextBlock).text, rb['text'], reason: label);
            } else {
              expect(block, isA<BankImageBlock>(), reason: label);
              final image = (block as BankImageBlock).image;
              expect(image.width, rb['width'], reason: '$label width');
              expect(image.height, rb['height'], reason: '$label height');
              final refRgb = File('${refDir.path}/${rb['rgb']}')
                  .readAsBytesSync();
              expect(refRgb, hasLength(image.width * image.height * 3));
              var different = 0;
              for (var px = 0; px < image.width * image.height; px++) {
                if (image.rgba[px * 4] != refRgb[px * 3] ||
                    image.rgba[px * 4 + 1] != refRgb[px * 3 + 1] ||
                    image.rgba[px * 4 + 2] != refRgb[px * 3 + 2]) {
                  different++;
                }
              }
              expect(different, 0, reason: '$label pixel differences');
              imageCount++;
            }
          }
        }
      }
      bank.close();
    }
    expect(imageCount, 13);
  });

  test('missing file after close gives placeholder; text stays usable', () {
    final bank = QuestionBank(
      path: 'test/fixtures/pdf/sample_40.pdf',
      questions: sampleQuestions,
    );
    final before = bank.load(7);
    expect(before.stem.whereType<BankImageBlock>(), hasLength(1));
    bank.close();
    expect(bank.debugRenderedPageCacheSize, 0);
    expect(bank.debugLoadedQuestionCacheSize, 0);
    bank.path = p.join(temp.path, 'gone.pdf');
    final loaded = bank.load(14);
    expect(loaded.stem.first, isA<BankTextBlock>());
    expect(
      loaded.stem.whereType<BankTextBlock>().any(
        (b) => b.text.contains(missingImageText),
      ),
      isTrue,
    );
    expect(bank.preview(14), 'What is 14 + 14? Choose the right result.');
    expect(bank.plain(14)['images'], 1);
    expect(bank.fp(14), isNotEmpty);
  });

  test('rendered page and loaded question caches stay bounded', () {
    final bank = QuestionBank(
      path: 'test/fixtures/pdf/sample_40.pdf',
      questions: sampleQuestions,
    );
    for (final num in [7, 14, 21, 28, 35]) {
      final loaded = bank.load(num);
      expect(loaded.stem.whereType<BankImageBlock>(), hasLength(1));
    }
    expect(bank.debugRenderedPageCacheSize, 4);
    bank.close();
    expect(bank.debugRenderedPageCacheSize, 0);

    final smallPageBank = QuestionBank(
      path: 'test/fixtures/pdf/sample_40.pdf',
      questions: sampleQuestions,
      maxRenderedPages: 2,
    );
    for (final num in [7, 14, 21, 28, 35]) {
      smallPageBank.load(num);
    }
    expect(smallPageBank.debugRenderedPageCacheSize, 2);
    smallPageBank.close();

    final many = [
      for (var num = 1; num <= 160; num++)
        _question(num, stem: [_text(num, 'Question $num')]),
    ];
    final blockBank = QuestionBank(
      path: p.join(temp.path, 'gone.pdf'),
      questions: many,
    );
    for (final q in many) {
      expect(blockBank.load(q.num).stem.single, isA<BankTextBlock>());
    }
    expect(blockBank.debugLoadedQuestionCacheSize, 150);
    expect(blockBank.load(1).stem.single, isA<BankTextBlock>());
    blockBank.close();
    expect(blockBank.debugLoadedQuestionCacheSize, 0);

    final custom = QuestionBank(
      path: p.join(temp.path, 'gone.pdf'),
      questions: many.take(7).toList(),
      maxCachedQuestions: 5,
    );
    for (var num = 1; num <= 6; num++) {
      custom.load(num);
    }
    expect(custom.debugLoadedQuestionCacheSize, 5);
    custom.load(1); // touch 1, then 7 should evict the least recently used.
    custom.load(7);
    expect(custom.debugLoadedQuestionCacheSize, 5);
    expect(custom.load(7).stem.single, isA<BankTextBlock>());
  });

  test(
    'crop boxes clamp to the rendered page and out-of-page is placeholder',
    () {
      final bank = QuestionBank(
        path: 'test/fixtures/pdf/sample_40.pdf',
        questions: [
          _question(
            1,
            stem: [
              _image(page: 0, x0: -20, top: -20, x1: 99999, bottom: 99999),
            ],
          ),
          _question(
            2,
            stem: [_image(page: 0, x0: 1000, top: 10, x1: 1100, bottom: 20)],
          ),
        ],
      );
      final full = bank.load(1).stem.single as BankImageBlock;
      expect(full.image.width, 1190);
      expect(full.image.height, 1684);
      final outside = bank.load(2).stem.single;
      expect(outside, isA<BankTextBlock>());
      expect((outside as BankTextBlock).text, missingImageText);
      bank.close();
    },
  );

  test('inline formula overlap threshold and option crop left edge', () {
    final bank = QuestionBank(
      path: 'test/fixtures/pdf/sample_40.pdf',
      questions: [
        _question(
          1,
          stem: [
            _text(1, 'not inside', x0: 50, x1: 150, top: 100, bottom: 110),
            _image(x0: 100, x1: 120, top: 100, bottom: 105),
          ],
        ),
        _question(
          2,
          stem: [
            _text(2, 'inside', x0: 50, x1: 150, top: 100, bottom: 110),
            _image(x0: 100, x1: 120, top: 99.5, bottom: 105.5),
          ],
        ),
        _question(
          3,
          stem: [_text(3, 'option question')],
          opts: [
            PdfOption(
              correct: true,
              items: [
                _image(x0: 100, x1: 120, top: 100, bottom: 110),
                _text(
                  3,
                  'option formula',
                  x0: 50,
                  x1: 150,
                  top: 100,
                  bottom: 110,
                  option: true,
                ),
              ],
            ),
            PdfOption(
              correct: false,
              items: [
                _image(x0: 100, x1: 120, top: 200, bottom: 210),
                _text(
                  3,
                  'plain formula',
                  x0: 50,
                  x1: 150,
                  top: 200,
                  bottom: 210,
                ),
              ],
            ),
          ],
        ),
      ],
    );

    // Overlap of 5.0 on height 10 is not > 0.5*h: separate text and image.
    final notHit = bank.load(1).stem;
    expect(notHit, hasLength(2));
    expect(notHit[0], isA<BankTextBlock>());
    expect(notHit[1], isA<BankImageBlock>());

    // Overlap 5.5 > 5.0: text becomes a formula picture. The following image
    // item also yields its own picture block, like the Python reference.
    final hit = bank.load(2).stem;
    expect(hit, hasLength(2));
    expect(hit.every((b) => b is BankImageBlock), isTrue);

    // Option formula uses left=44pt; normal text uses x0-1=49pt.
    final option = bank.load(3);
    final optionImages = option.opts[0].blocks
        .whereType<BankImageBlock>()
        .toList();
    expect(
      optionImages.any((b) => b.image.width == 217 && b.image.height == 25),
      isTrue,
    );
    final plainImages = option.opts[1].blocks
        .whereType<BankImageBlock>()
        .toList();
    expect(
      plainImages.any((b) => b.image.width == 207 && b.image.height == 25),
      isTrue,
    );
    bank.close();
  });

  test('junk placeholder text is removed only when a picture is present', () {
    final withImage = QuestionBank(
      path: 'test/fixtures/pdf/sample_40.pdf',
      questions: [
        _question(
          1,
          stem: [
            _text(1, 'Keep me', top: 100, bottom: 110),
            _image(x0: 100, x1: 120, top: 300, bottom: 320),
            _text(1, '...', top: 150, bottom: 160),
          ],
        ),
      ],
    );
    final blocks = withImage.load(1).stem;
    expect(blocks, hasLength(2));
    expect((blocks[0] as BankTextBlock).text, 'Keep me');
    expect(blocks[1], isA<BankImageBlock>());
    withImage.close();

    final textOnly = QuestionBank(
      path: 'missing.pdf',
      questions: [
        _question(1, stem: [_text(1, '...', top: 150, bottom: 160)]),
      ],
    );
    expect((textOnly.load(1).stem.single as BankTextBlock).text, '...');
  });
}
