// Unit tests for the verbatim port of pdf_parser.py.
import 'package:exam_trainer/pdf/pdf_models.dart';
import 'package:exam_trainer/pdf/pdf_parser.dart';
import 'package:flutter_test/flutter_test.dart';

PdfTextItem _t(
  String text, {
  int page = 0,
  double x0 = 12,
  double top = 0,
  double x1 = 100,
  double height = 11,
  double maxx = 200,
  bool opt = false,
}) => PdfTextItem(
  page: page,
  top: top,
  bottom: top + height,
  x0: x0,
  x1: x1,
  text: text,
  maxx: maxx,
  isOption: opt,
);

PdfExtraction _extraction(List<List<PdfTextLine>> pages) => PdfExtraction(
  pages: [
    for (var i = 0; i < pages.length; i++)
      PdfPageContent(
        page: i,
        width: 595,
        height: 842,
        rotation: 0,
        lines: pages[i],
        images: const [],
      ),
  ],
);

PdfTextLine _line(
  String text, {
  double x0 = 12,
  double top = 0,
  double x1 = 100,
  double height = 11,
}) => PdfTextLine(text: text, x0: x0, top: top, x1: x1, bottom: top + height);

void main() {
  group('numeric/text helpers', () {
    test('pyRound uses Python half-to-even rounding', () {
      expect(pyRound(2.5), 2);
      expect(pyRound(3.5), 4);
      expect(pyRound(-2.5), -2);
      expect(pyRound(-3.5), -4);
      expect(pyRound(2.4), 2);
      expect(pyRound(2.6), 3);
    });

    test('pyLower matches Python special cases', () {
      expect(pyLower('\u0130'), 'i\u0307');
      expect(pyLower('BAKÜ \u018F'), 'bakü \u0259');
      expect(pyLower('ΟΣ'), 'ος');
      expect(pyLower('ΟΣΑ'), 'οσα');
    });

    test('parsePyInt accepts Unicode decimal digits', () {
      expect(parsePyInt('123'), 123);
      expect(parsePyInt('\u0661\u0662'), 12); // Arabic-Indic 12
    });

    test('numRe matches dotted numbering including multiline text', () {
      final m = numRe.firstMatch('12. First line\nsecond')!;
      expect(m.group(1), '12');
      expect(m.group(2), 'First line\nsecond');
      expect(numRe.firstMatch('12.Stem')!.group(2), 'Stem');
      expect(numRe.firstMatch('123456. too many'), isNull);
      expect(numRe.firstMatch('\u0661\u0662. Arabic'), isNotNull);
    });
  });

  group('parseRanges', () {
    test('ranges, lists, dashes and spaces', () {
      final r = parseRanges('1, 3-5, 9; 7 – 8', {1, 2, 3, 4, 5, 7, 8, 9});
      expect(r.ids, [1, 3, 4, 5, 7, 8, 9]);
      expect(r.bad, isEmpty);
    });

    test('unknown tokens and reversed ranges', () {
      final r = parseRanges('5-3, 12-14, x, 99', {1, 2, 3, 4, 5, 6});
      expect(r.ids, [3, 4, 5]);
      expect(r.bad, ['12-14', 'x', '99']);
    });

    test('em dash range', () {
      final r = parseRanges('2—4', {1, 2, 3, 4, 5});
      expect(r.ids, [2, 3, 4]);
      expect(r.bad, isEmpty);
    });
  });

  group('collectItems', () {
    test('glues bullet to nearby text on a different baseline', () {
      final items = collectItems(
        _extraction([
          [
            _line('1. Question', top: 10),
            _line('\u2022', x0: 30, top: 27, x1: 36),
            _line('answer', x0: 42, top: 29, x1: 70),
          ],
        ]),
      );
      final texts = items.whereType<PdfTextItem>().map((i) => i.text);
      expect(texts, ['1. Question', '\u2022 answer']);
      final glued = items.whereType<PdfTextItem>().last;
      expect(glued.x1, 70);
    });

    test('sorts items by rounded top then x0 and drops tiny images', () {
      final extraction = PdfExtraction(
        pages: [
          PdfPageContent(
            page: 0,
            width: 595,
            height: 842,
            rotation: 0,
            lines: [
              _line('lower', x0: 50, top: 41.2),
              _line('upper', x0: 80, top: 40.4, x1: 180),
              _line('left', x0: 10, top: 40.45),
            ],
            images: const [
              PdfImageRect(
                x0: 0,
                top: 0,
                x1: 2,
                bottom: 20,
                pixelWidth: 2,
                pixelHeight: 20,
              ),
              PdfImageRect(
                x0: 100,
                top: 100,
                x1: 120,
                bottom: 130,
                pixelWidth: 20,
                pixelHeight: 30,
              ),
            ],
          ),
        ],
      );
      final items = collectItems(extraction);
      expect(items.whereType<PdfTextItem>().map((i) => i.text), [
        'left',
        'upper',
        'lower',
      ]);
      expect(items.whereType<PdfImageItem>(), hasLength(1));
      expect(items.whereType<PdfTextItem>().first.maxx, 180);
    });
  });

  group('groupQuestions', () {
    test('numbered question with correct/wrong variants', () {
      final qs = groupQuestions([
        _t('1. Capital of Azerbaijan?', top: 10),
        _t('\u221a Baku', x0: 30, top: 25, maxx: 60),
        _t('\u2022 Ganja', x0: 30, top: 40, maxx: 60),
        _t('2. 2 + 2 = ?', top: 60),
        _t('\u2022 3', x0: 30, top: 75),
        _t('\u221a 4', x0: 30, top: 90),
      ]);
      expect(qs, hasLength(2));
      expect(qs[0].num, 1);
      expect(qs[0].stem.single, isA<PdfTextItem>());
      expect((qs[0].stem.single as PdfTextItem).text, 'Capital of Azerbaijan?');
      expect(qs[0].opts.map((o) => o.correct), [true, false]);
      expect((qs[0].opts[0].items.first as PdfTextItem).text, 'Baku');
      expect(qs[1].num, 2);
      expect(qs[1].opts.map((o) => o.correct), [false, true]);
    });

    test('option continuation lines stay in the last variant', () {
      final qs = groupQuestions([
        _t('1. Stem', top: 10),
        _t('\u2022 first option line', x0: 30, top: 25),
        _t('continued line', x0: 40, top: 38),
        _t('\u221a second', x0: 30, top: 53),
      ]);
      expect(qs.single.opts, hasLength(2));
      expect(qs.single.opts[0].items, hasLength(2));
      expect(
        (qs.single.opts[0].items[1] as PdfTextItem).text,
        'continued line',
      );
      expect(qs.single.opts[1].items, hasLength(1));
    });

    test('title before first question is ignored', () {
      final qs = groupQuestions([
        _t('Exam title', x0: 50, top: 10),
        _t('subtitle', x0: 50, top: 25),
        _t('1. Question', top: 45),
      ]);
      expect(qs, hasLength(1));
      expect(qs.single.stem.map((i) => (i as PdfTextItem).text), ['Question']);
    });

    test('number-less stem after a gap and detached number', () {
      final qs = groupQuestions([
        _t('1. First', top: 0),
        _t('\u221a a', x0: 30, top: 15),
        _t('2. Second stem', top: 50, x0: 50),
        _t('continues here', top: 64, x0: 50),
        _t('\u2022 b', x0: 30, top: 80),
        _t('3. Third', top: 120, x0: 50),
        _t('\u221a c', x0: 30, top: 135),
      ]);
      // The gap after "a" starts a new question whose stem is "2. Second..."
      // until the detached "3." arrives below? Here the number lines are
      // normal numbered items (x0 >= 20 means they are not numbers), so the
      // gap after option "b" starts a number-less stem.
      expect(qs.map((q) => q.num), [1]);
      expect(qs.single.opts[0].items, isNotEmpty);
    });

    test('detached number after number-less stem start is attached', () {
      final qs = groupQuestions([
        _t('1. First', top: 0, x0: 12),
        _t('\u221a a', x0: 30, top: 15),
        _t('Stem starts without number', top: 40, x0: 12),
        _t('2.', top: 56, x0: 12, x1: 20),
        _t('\u2022 opt', x0: 30, top: 72),
      ]);
      expect(qs, hasLength(2));
      expect(qs[1].num, 2);
      expect(
        (qs[1].stem.single as PdfTextItem).text,
        'Stem starts without number',
      );
      expect(qs[1].opts, hasLength(1));
    });
  });

  group('joinLines', () {
    test('hard break after short line and before list numbers', () {
      final lines = [
        _t('first long line', top: 0, x1: 190, maxx: 200),
        _t('wraps here', top: 15, x1: 60, maxx: 200),
        _t('second short line', top: 30, x1: 60, maxx: 200),
        _t('1) next item', top: 45, x1: 190, maxx: 200),
      ];
      expect(
        joinLines(lines),
        'first long line wraps here\nsecond short line\n1) next item',
      );
    });

    test('full-width lines are joined with a space', () {
      final lines = [
        _t('part one', top: 0, x1: 190, maxx: 200),
        _t('part two', top: 15, x1: 190, maxx: 200),
        _t('part three', top: 30, x1: 190, maxx: 200),
        _t('part four', top: 45, x1: 190, maxx: 200),
      ];
      expect(joinLines(lines), 'part one part two part three part four');
    });
  });

  group('fingerprint', () {
    test('ignores number and which option is correct', () {
      final a = PdfQuestion(
        num: 1,
        stem: [_t('What is 2 + 2?')],
        opts: [
          PdfOption(correct: true, items: [_t('4', x0: 30)]),
          PdfOption(correct: false, items: [_t('5', x0: 30)]),
        ],
      );
      final b = PdfQuestion(
        num: 99,
        stem: [_t('  what is   2 + 2? ')],
        opts: [
          PdfOption(correct: false, items: [_t('4', x0: 30)]),
          PdfOption(correct: true, items: [_t('5', x0: 30)]),
        ],
      );
      expect(fingerprint(a), fingerprint(b));
      expect(fingerprint(a), hasLength(16));
    });

    test('differs when content differs', () {
      final a = PdfQuestion(
        num: 1,
        stem: [_t('Question A')],
        opts: [
          PdfOption(correct: true, items: [_t('yes', x0: 30)]),
        ],
      );
      final b = PdfQuestion(
        num: 1,
        stem: [_t('Question B')],
        opts: [
          PdfOption(correct: true, items: [_t('yes', x0: 30)]),
        ],
      );
      expect(fingerprint(a), isNot(fingerprint(b)));
    });
  });
}
