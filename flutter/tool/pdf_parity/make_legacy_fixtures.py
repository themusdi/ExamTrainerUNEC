"""Builds regression fixtures for the original ``12.`` + ``•``/``√`` layout.

These PDFs exercise only behaviour that the original parser already handled:
different fonts, spacing, numbering, marker positions and multi-page order.
They are generated with the bundled Noto fonts and PDF base fonts, so no
system font package is required.

Run with a Python environment that has reportlab, Pillow and pdfplumber:

    python flutter/tool/pdf_parity/make_legacy_fixtures.py

Outputs PDFs to ``flutter/test/fixtures/pdf`` and Python reference JSON to
``flutter/test/fixtures/reference_format``.
"""
from __future__ import annotations

import sys
from pathlib import Path

from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / 'flutter' / 'test' / 'fixtures' / 'pdf'
REF_OUT = ROOT / 'flutter' / 'test' / 'fixtures' / 'reference_format'
FONT_DIR = ROOT / 'flutter' / 'assets' / 'fonts'


def register_fonts():
    pdfmetrics.registerFont(TTFont('Noto', str(FONT_DIR / 'NotoSans-Regular.ttf')))
    pdfmetrics.registerFont(TTFont('NotoB', str(FONT_DIR / 'NotoSans-Bold.ttf')))
    pdfmetrics.registerFont(
        TTFont('Sym', str(FONT_DIR / 'NotoSansSymbols2-Regular.ttf'))
    )
    pdfmetrics.registerFont(
        TTFont('Math', str(FONT_DIR / 'NotoSansMath-Regular.ttf'))
    )


class Page:
    def __init__(self, name, pagesize=(595, 842)):
        OUT.mkdir(parents=True, exist_ok=True)
        self.path = OUT / name
        self.c = canvas.Canvas(str(self.path), pagesize=pagesize, invariant=1)
        self.height = pagesize[1]
        self.y = self.height - 50

    def raw(self, text, x, y, font='Noto', size=11):
        self.c.setFont(font, size)
        self.c.drawString(x, y, text)

    def line(self, text, x, font='Noto', size=11, dy=15):
        y = self.y
        self.raw(text, x, y, font, size)
        self.y -= dy
        return y

    def option(self, mark, label, y, mark_x=30, label_x=42, label_y=None,
               font='Noto', size=11):
        self.raw(mark, mark_x, y, 'Math' if mark == '√' else 'Sym', 11)
        self.raw(label, label_x, y if label_y is None else label_y, font, size)

    def new_page(self):
        self.c.showPage()
        self.y = self.height - 50

    def save(self):
        self.c.save()
        return self.path


def make_legacy_fonts_spacing():
    p = Page('legacy_fonts_spacing.pdf')
    p.line('LEGACY LAYOUT: FONTS AND SPACING', 12, 'NotoB', 14, dy=28)
    y = p.line('1. Mixed fonts: Times stem with Helvetica, Courier and bold options', 12,
               'Times-Roman', 11.5, dy=18)
    p.option('•', 'Helvetica regular', y - 16, font='Helvetica', size=10.5)
    p.option('•', 'Helvetica oblique', y - 31, font='Helvetica-Oblique', size=10.5)
    p.option('√', 'Helvetica bold', y - 46, font='Helvetica-Bold', size=10.5)
    p.option('•', 'Courier', y - 61, font='Courier', size=10)
    p.y = y - 78

    y = p.line('2. Courier stem: 2 + 2 = ?', 12, 'Courier', 10, dy=18)
    p.option('√', '4', y - 16, font='Times-Bold', size=12)
    p.option('•', '3', y - 31, font='Times-Italic', size=11)
    p.option('•', '5', y - 46, font='Noto', size=11)
    p.y = y - 64

    y = p.line('3. Noto stem: Bakı, Gəncə, Sumqayıt, Şəki.', 12, 'Noto', 11, dy=18)
    p.option('•', 'Bakı', y - 16, font='Noto', size=11)
    p.option('√', 'Gəncə', y - 31, font='Noto', size=11)
    p.option('•', 'Şəki', y - 46, font='Noto', size=11)
    p.y = y - 64

    # Marker and label in one text run, and marker with several spaces.
    y = p.line('4. Spacing: tight marker and wide gap', 12, 'Noto', 11, dy=18)
    p.raw('√', 30, y - 16, 'Math', 11)
    p.raw('tight-correct', 42, y - 16, 'Noto', 11)
    p.raw('•    spaced wrong', 30, y - 31, 'Noto', 11)
    p.raw('•', 30, y - 46, 'Sym', 11)
    p.raw('wrong-too', 42, y - 46, 'Noto', 11)
    p.y = y - 64

    y = p.line('5. Azerbaijani in Noto Bold', 12, 'NotoB', 11, dy=18)
    p.option('√', 'İşıq doğrudur', y - 16, font='Noto', size=11)
    p.option('•', 'Şüşə yanlışdır', y - 31, font='Noto', size=11)
    return p.save()


def make_legacy_marker_positions():
    p = Page('legacy_marker_positions.pdf')
    p.line('LEGACY LAYOUT: MARKER AND NUMBER POSITIONS', 12, 'NotoB', 14, dy=28)
    # Number at the far left, marker at x=0 and label at x=10.
    y = p.line('01. Number and marker at the left edge', 0.5, 'Noto', 11, dy=18)
    p.option('•', 'wrong at 10', y - 16, mark_x=0.5, label_x=10)
    p.option('√', 'right at 10', y - 31, mark_x=0.5, label_x=10)
    p.y = y - 50

    # Marker just below the x=45 boundary and number just below x=20.
    y = p.line('2. Marker at x=44.5', 19.5, 'Noto', 11, dy=18)
    p.option('•', 'wrong at 44.5', y - 16, mark_x=44.5, label_x=58)
    p.option('√', 'right at 44.5', y - 31, mark_x=44.5, label_x=58)
    p.y = y - 50

    # Glued marker: the symbol is 5 pt below/above the label baseline.
    y = p.line('3. Marker glued on a lower baseline', 12, 'Noto', 11, dy=18)
    p.option('√', 'glued correct label', y - 16, mark_x=30, label_x=42,
             label_y=y - 21)
    p.option('•', 'glued wrong label', y - 34, mark_x=30, label_x=42,
             label_y=y - 29)
    p.y = y - 56

    # Leading-zero numbering and an option label at x=79 (still inside glue range).
    y = p.line('00004. Leading-zero numbering', 12, 'Noto', 11, dy=18)
    p.option('√', 'label at 79', y - 16, mark_x=44, label_x=79)
    p.option('•', 'label at 52', y - 31, mark_x=44, label_x=52)
    p.y = y - 52

    # Five-digit numbering (the maximum supported by the legacy regex).
    y = p.line('12345. Five-digit numbering', 12, 'Noto', 11, dy=18)
    p.option('•', 'wrong', y - 16)
    p.option('√', 'correct', y - 31)
    p.y = y - 50

    # Option label split on a second line; continuation stays with the option.
    y = p.line('6. Wrapped option text', 12, 'Noto', 11, dy=18)
    p.option('•', 'first line of a wrapped option', y - 16)
    p.raw('continuation at x=44', 44, y - 31)
    p.option('√', 'correct option', y - 46)
    p.raw('its continuation too', 44, y - 61)
    p.option('•', 'last option', y - 76)
    p.y = y - 94

    # A second page keeps the same parsing rules.
    p.new_page()
    y = p.line('7. Page two question', 12, 'Noto', 11, dy=18)
    p.option('•', 'wrong on page two', y - 16)
    p.option('√', 'right on page two', y - 31)
    p.y = y - 50
    y = p.line('8. Page two last question', 12, 'Noto', 11, dy=18)
    p.option('√', 'right again', y - 16)
    p.option('•', 'wrong again', y - 31)
    return p.save()


def make_legacy_multipage():
    """Four legacy questions across two pages (legacy reading order)."""
    p = Page('legacy_multipage.pdf')
    p.line('LEGACY LAYOUT: MULTIPAGE', 12, 'NotoB', 14, dy=28)
    y = p.line('1. Page one question one', 12, 'Noto', 11, dy=18)
    p.option('•', 'page one wrong one', y - 16)
    p.option('√', 'page one right one', y - 31)
    p.y = y - 50
    y = p.line('2. Page one question two', 12, 'Noto', 11, dy=18)
    p.option('√', 'page one right two', y - 16)
    p.option('•', 'page one wrong two', y - 31)
    p.new_page()
    y = p.line('3. Page two question three', 12, 'Noto', 11, dy=18)
    p.option('•', 'page two wrong three', y - 16)
    p.option('√', 'page two right three', y - 31)
    p.y = y - 50
    y = p.line('4. Page two question four', 12, 'Noto', 11, dy=18)
    p.option('√', 'page two right four', y - 16)
    p.option('•', 'page two wrong four', y - 31)
    return p.save()


def make_legacy_bullets_without_correct():
    """Legacy markers with no √ anywhere: must fail with a specific error."""
    p = Page('legacy_bullets_without_correct.pdf')
    p.line('LEGACY BULLETS WITH NO CORRECT MARKER', 12, 'NotoB', 14, dy=28)
    y = p.line('1. First question', 12, 'Noto', 11, dy=18)
    p.option('•', 'first option', y - 16)
    p.option('•', 'second option', y - 31)
    p.y = y - 50
    y = p.line('2. Second question', 12, 'Noto', 11, dy=18)
    p.option('•', 'third option', y - 16)
    p.option('•', 'fourth option', y - 31)
    return p.save()


def dump_reference(pdf_path):
    import hashlib
    import json

    sys.path.insert(0, str(ROOT))
    import pdfplumber

    import pdf_parser

    with pdfplumber.open(pdf_path) as pdf:
        pages = []
        for pi, page in enumerate(pdf.pages):
            lines = page.extract_text_lines(strip=True)
            maxx = max([l['x1'] for l in lines], default=0)
            images = [
                dict(x0=im['x0'], top=im['top'], x1=im['x1'], bottom=im['bottom'])
                for im in page.images
            ]
            pages.append(
                {
                    'page': pi,
                    'width': page.width,
                    'height': page.height,
                    'rotation': page.rotation,
                    'maxx': maxx,
                    'lines': [
                        dict(
                            text=l['text'],
                            x0=l['x0'],
                            top=l['top'],
                            x1=l['x1'],
                            bottom=l['bottom'],
                        )
                        for l in lines
                    ],
                    'images': images,
                }
            )
        items = pdf_parser.collect_items(pdf)
    questions, profile = pdf_parser.parse_questions(items)
    return {
        'file': pdf_path.name,
        'sha256': hashlib.sha256(pdf_path.read_bytes()).hexdigest(),
        'profile': profile,
        'pages': pages,
        'items': items,
        'questions': questions,
        'fingerprints': [pdf_parser.fingerprint(q) for q in questions],
    }


def main():
    register_fonts()
    files = [
        make_legacy_fonts_spacing(),
        make_legacy_marker_positions(),
        make_legacy_multipage(),
        make_legacy_bullets_without_correct(),
    ]
    for f in files:
        print(f.name, f.stat().st_size)
    if '--references' in sys.argv:
        import json

        REF_OUT.mkdir(parents=True, exist_ok=True)
        for f in files:
            if f.name == 'legacy_bullets_without_correct.pdf':
                continue
            data = dump_reference(f)
            (REF_OUT / (f.stem + '.json')).write_text(
                json.dumps(data, ensure_ascii=False, indent=1) + '\n',
                encoding='utf-8',
            )
            print('reference', f.stem, 'questions', len(data['questions']))


if __name__ == '__main__':
    main()
