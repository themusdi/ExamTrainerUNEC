// Unit tests for the evidence-based format profiles (Dart port of
// `pdf_format.py`). PDF fixture parity lives in `pdf_format_parity_test.dart`.
import 'package:exam_trainer/pdf/pdf_format.dart';
import 'package:exam_trainer/pdf/pdf_models.dart';
import 'package:exam_trainer/pdf/pdf_parser.dart';
import 'package:flutter_test/flutter_test.dart';

PdfTextItem _t(String text, double top, {double x0 = 12, int page = 0}) =>
    PdfTextItem(
      page: page,
      top: top,
      bottom: top + 11,
      x0: x0,
      x1: 200,
      text: text,
      maxx: 300,
    );

void main() {
  group('splitOption', () {
    test('recognises prefix symbols and invalidates strip letter labels', () {
      final a = splitOption('✓ A) Baku')!;
      expect(a.marker, '✓');
      expect(a.body, 'Baku');
      final b = splitOption('○ B) Gəncə')!;
      expect(b.marker, '○');
      expect(b.body, 'Gəncə');
      final c = splitOption('(B) two ✓')!;
      expect(c.marker, '✓');
      expect(c.body, 'two');
      final d = splitOption('● 4')!;
      expect(d.marker, '●');
      expect(d.body, '4');
      expect(splitOption('ordinary stem text'), isNull);
    });
  });

  group('detectAndGroup', () {
    test('checkmarks and circles with dotted numbering', () {
      final items = [
        _t('1. What is 2 + 2?', 10),
        _t('○ 3', 25, x0: 30),
        _t('✓ 4', 40, x0: 30),
        _t('2. Capital?', 60),
        _t('✓ Baku', 75, x0: 30),
        _t('○ Ganja', 90, x0: 30),
      ];
      final result = detectAndGroup(items)!;
      expect(result.profile['profile'], 'symbol-or-letter');
      expect(result.profile['numbering'], 'dot');
      expect(result.questions.map((q) => q.num), [1, 2]);
      expect(result.questions[0].opts.map((o) => o.correct), [false, true]);
      expect(
        (result.questions[0].opts[1].items.first as PdfTextItem).text,
        '4',
      );
    });

    test('filled circle with right-parenthesis numbering', () {
      final items = [
        _t('1) Even number', 10),
        _t('● 4', 25, x0: 30),
        _t('○ 3', 40, x0: 30),
      ];
      final result = detectAndGroup(items)!;
      expect(result.profile['numbering'], 'rparen');
      expect(result.questions.single.opts.map((o) => o.correct), [true, false]);
    });

    test('boxes with parenthesised numbering', () {
      final items = [
        _t('(13) Box question', 10),
        _t('☐ wrong', 25, x0: 30),
        _t('☑ right', 40, x0: 30),
      ];
      final result = detectAndGroup(items)!;
      expect(result.profile['numbering'], 'paren');
      expect(result.questions.single.num, 13);
      expect(result.questions.single.opts.map((o) => o.correct), [false, true]);
    });

    test('lettered suffix marks', () {
      final items = [
        _t('1. Question', 10),
        _t('A) first ✓', 25, x0: 30),
        _t('B) second', 40, x0: 30),
        _t('2. Next', 60),
        _t('(A) one', 75, x0: 30),
        _t('(B) two ✓', 90, x0: 30),
      ];
      final result = detectAndGroup(items)!;
      expect(result.questions.map((q) => q.opts.map((o) => o.correct)), [
        [true, false],
        [false, true],
      ]);
      expect(
        (result.questions[0].opts[0].items.first as PdfTextItem).text,
        'first',
      );
    });

    test('colon numbering', () {
      final items = [
        _t('4: Question', 10),
        _t('● a', 25, x0: 30),
        _t('○ b', 40, x0: 30),
      ];
      final result = detectAndGroup(items)!;
      expect(result.questions.single.num, 4);
    });

    test('two staggered columns are ordered left then right', () {
      final items = [
        _t('1. Left one', 10, x0: 12),
        _t('✓ a', 25, x0: 30),
        _t('○ b', 40, x0: 30),
        _t('3. Right three', 17, x0: 310),
        _t('○ x', 32, x0: 328),
        _t('✓ y', 47, x0: 328),
        _t('2. Left two', 60, x0: 12),
        _t('○ c', 75, x0: 30),
        _t('✓ d', 90, x0: 30),
        _t('4. Right four', 67, x0: 310),
        _t('✓ z', 82, x0: 328),
        _t('○ w', 97, x0: 328),
      ];
      final result = detectAndGroup(items)!;
      expect(result.profile['columns'], 2);
      expect(result.questions.map((q) => q.num), [1, 2, 3, 4]);
      expect(result.questions[2].opts.map((o) => o.correct), [false, true]);
    });

    test('glues a marker drawn on a different baseline to its label', () {
      final items = [
        _t('1. Question', 10),
        _t('✓', 25, x0: 30),
        _t('first', 28, x0: 40),
        _t('○', 43, x0: 30),
        _t('second', 46, x0: 40),
      ];
      final result = detectAndGroup(items)!;
      expect(
        result.questions.single.opts.map(
          (o) => (o.items.first as PdfTextItem).text,
        ),
        ['first', 'second'],
      );
      expect(result.questions.single.opts.map((o) => o.correct), [true, false]);
    });
  });

  group('rejections', () {
    test('two correct markers in one question', () {
      final items = [
        _t('1. Question', 10),
        _t('✓ a', 25, x0: 30),
        _t('☑ b', 40, x0: 30),
      ];
      expect(
        () => detectAndGroup(items),
        throwsA(
          isA<PdfFormatException>().having(
            (e) => e.message,
            'message',
            contains('2 options marked as correct'),
          ),
        ),
      );
    });

    test('cross marks without a correct marker', () {
      final items = [
        _t('1. Question', 10),
        _t('× a', 25, x0: 30),
        _t('× b', 40, x0: 30),
      ];
      expect(
        () => detectAndGroup(items),
        throwsA(
          isA<PdfFormatException>().having(
            (e) => e.message,
            'message',
            contains('cross marks'),
          ),
        ),
      );
    });

    test('empty circles only', () {
      final items = [
        _t('1. Question', 10),
        _t('○ a', 25, x0: 30),
        _t('○ b', 40, x0: 30),
      ];
      expect(
        () => detectAndGroup(items),
        throwsA(
          isA<PdfFormatException>().having(
            (e) => e.message,
            'message',
            contains('empty circles'),
          ),
        ),
      );
    });

    test('lettered options without marks', () {
      final items = [
        _t('1. Question', 10),
        _t('A) first', 25, x0: 30),
        _t('B) second', 35, x0: 30),
      ];
      expect(
        () => detectAndGroup(items),
        throwsA(
          isA<PdfFormatException>().having(
            (e) => e.message,
            'message',
            contains('no correct-answer mark was found'),
          ),
        ),
      );
    });

    test('non-increasing question numbers', () {
      final items = [
        _t('1. One', 10),
        _t('○ a', 25, x0: 30),
        _t('✓ b', 40, x0: 30),
        _t('1. Again', 60),
        _t('✓ a', 75, x0: 30),
        _t('○ b', 90, x0: 30),
      ];
      expect(
        () => detectAndGroup(items),
        throwsA(
          isA<PdfFormatException>().having(
            (e) => e.message,
            'message',
            contains('do not increase'),
          ),
        ),
      );
    });

    test('single option question', () {
      final items = [_t('1. Question', 10), _t('✓ only one', 25, x0: 30)];
      expect(
        () => detectAndGroup(items),
        throwsA(
          isA<PdfFormatException>().having(
            (e) => e.message,
            'message',
            contains('at least 2'),
          ),
        ),
      );
    });
  });

  group('parseQuestions', () {
    test('keeps legacy layout unchanged', () {
      final qs = parseQuestions([
        _t('1. Capital?', 10),
        _t('√ Baku', 25, x0: 30),
        _t('• Ganja', 40, x0: 30),
      ]).questions;
      expect(qs.single.opts.map((o) => o.correct), [true, false]);
    });

    test('legacy bullets without a correct marker are rejected', () {
      expect(
        () => parseQuestions([
          _t('1. Question', 10),
          _t('• a', 25, x0: 30),
          _t('• b', 40, x0: 30),
        ]),
        throwsA(
          isA<PdfFormatException>().having(
            (e) => e.message,
            'message',
            allOf(contains('legacy bullet'), contains('empty answer key')),
          ),
        ),
      );
    });
  });
}
