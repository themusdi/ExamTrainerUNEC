// Unit tests for the pdfplumber-compatible line/word builder.
import 'package:exam_trainer/pdf/pdf_models.dart';
import 'package:exam_trainer/pdf/pdf_text_layout.dart';
import 'package:flutter_test/flutter_test.dart';

int _order = 0;

PdfChar _c(
  String text,
  double x0,
  double top, {
  double width = 6,
  double height = 10,
  bool upright = true,
}) => PdfChar(
  text: text,
  x0: x0,
  x1: x0 + width,
  top: top,
  bottom: top + height,
  upright: upright,
  order: _order++,
);

void main() {
  setUp(() => _order = 0);

  test('joins contiguous chars and splits words on real spaces', () {
    final chars = [
      _c('H', 10, 20),
      _c('i', 16, 20),
      _c(' ', 22, 20, width: 3),
      _c('a', 25, 20),
      _c('b', 31, 20),
    ];
    final lines = buildTextLines(chars);
    expect(lines, hasLength(1));
    expect(lines.single.text, 'Hi ab');
    expect(lines.single.x0, 10);
    expect(lines.single.x1, 37);
    expect(lines.single.top, 20);
    expect(lines.single.bottom, 30);
  });

  test('splits words on gaps larger than 3 pt, merges gaps up to 3 pt', () {
    final merged = buildTextLines([_c('a', 10, 20), _c('b', 19, 20)]);
    expect(merged.single.text, 'ab');
    final split = buildTextLines([_c('a', 10, 20), _c('b', 19.2, 20)]);
    expect(split.single.text, 'a b');
    final negativeGap = buildTextLines([_c('a', 10, 20), _c('b', 14, 20)]);
    expect(negativeGap.single.text, 'ab');
  });

  test('expands ligature code points without splitting the word', () {
    final lines = buildTextLines([
      _c('\uFB01', 10, 20, width: 8),
      _c('l', 18, 20, width: 3),
      _c('e', 21, 20, width: 5),
    ]);
    expect(lines.single.text, 'file');
  });

  test('PDFium decomposed ligature merged by engine text is kept', () {
    final lines = buildTextLines([
      _c('fi', 10, 20, width: 8),
      _c('l', 18, 20, width: 3),
      _c('e', 21, 20, width: 5),
    ]);
    expect(lines.single.text, 'file');
  });

  test('separate lines are clustered by top within 3 pt', () {
    final chars = [
      _c('a', 10, 20),
      _c('b', 16, 20),
      _c('c', 10, 24),
      _c('d', 16, 24),
      _c('e', 10, 34),
    ];
    final lines = buildTextLines(chars);
    expect(lines.map((l) => l.text), ['ab', 'cd', 'e']);
  });

  test('non-upright chars group vertically by x0 in top-to-bottom order', () {
    final chars = [
      _c('B', 5, 20, height: 10, upright: false),
      _c('A', 5, 10, height: 10, upright: false),
      _c('C', 20, 40, height: 10, upright: false),
    ];
    final lines = buildTextLines(chars);
    expect(lines.map((l) => l.text), ['AB', 'C']);
    expect(lines[0].x0, 5);
    expect(lines[0].top, 10);
    expect(lines[0].bottom, 30);
  });

  test('isPyWhitespace follows Python str.isspace closely', () {
    expect(isPyWhitespace(' '), isTrue);
    expect(isPyWhitespace('\u00A0'), isTrue);
    expect(isPyWhitespace('\n'), isTrue);
    expect(isPyWhitespace('a'), isFalse);
    expect(isPyWhitespace('\u200B'), isFalse);
  });
}
