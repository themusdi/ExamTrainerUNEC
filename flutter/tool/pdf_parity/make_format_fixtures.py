"""Builds PDF fixtures for the non-legacy exam format profiles.

Run with a Python environment that has reportlab, Pillow and pdfplumber:

    python flutter/tool/pdf_parity/make_format_fixtures.py

Uses the bundled Noto fonts, so no system fonts are required. Outputs PDFs to
``flutter/test/fixtures/pdf`` and (with ``--references``) Python reference JSON
to ``flutter/test/fixtures/reference_format``.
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


class Page:
    def __init__(self, name, pagesize=(595, 842)):
        OUT.mkdir(parents=True, exist_ok=True)
        self.path = OUT / name
        self.c = canvas.Canvas(str(self.path), pagesize=pagesize, invariant=1)
        self.width, self.height = pagesize
        self.y = self.height - 42

    def text(self, s, x, font='Noto', size=11, dy=15, y=None):
        if y is None:
            y = self.y
            self.y -= dy
        self.c.setFont(font, size)
        self.c.drawString(x, y, s)
        return y

    def option(self, mark, label, x, mark_x=None):
        """Draw a symbol with the symbol font and the label with the text font."""
        mark_x = (x + 18) if mark_x is None else mark_x
        self.c.setFont('Sym', 11)
        self.c.drawString(mark_x, self.y, mark)
        self.c.setFont('Noto', 11)
        self.c.drawString(mark_x + 18, self.y, label)
        self.y -= 15

    def save(self):
        self.c.save()
        return self.path


def make_format_checkmarks():
    p = Page('format_checkmarks.pdf')
    p.text('CHECKMARK FORMAT TEST', 12, 'NotoB', 14, dy=28)
    items = [
        ('What is 2 + 2?', ['3', '4', '5'], 1),
        ('Capital of Azerbaijan?', ['Ganja', 'Baku', 'Shaki'], 1),
        ('3 * 3 = ?', ['9', '8', '6'], 0),
    ]
    for n, (stem, options, correct) in enumerate(items, 1):
        p.text(f'{n}. {stem}', 12)
        for i, opt in enumerate(options):
            p.option('✓' if i == correct else '○', opt, 12)
        p.y -= 12
    return p.save()


def make_format_filled_circles():
    p = Page('format_filled_circles.pdf')
    p.text('FILLED CIRCLE FORMAT', 12, 'NotoB', 14, dy=28)
    for n, stem, options, correct in [
        (1, 'Select the even number', ['3', '4', '5'], 1),
        (2, 'Select the city', ['Gəncə', 'Bakı', 'Şəki'], 1),
    ]:
        p.text(f'{n}) {stem}', 12)
        for i, opt in enumerate(options):
            p.option('●' if i == correct else '○', opt, 12)
        p.y -= 14
    return p.save()


def make_format_boxes():
    p = Page('format_boxes.pdf')
    p.text('BOX FORMAT', 12, 'NotoB', 14, dy=28)
    p.text('(13) First box question', 12)
    p.option('☐', 'wrong', 12)
    p.option('☑', 'right', 12)
    p.option('☐', 'wrong too', 12)
    p.y -= 14
    p.text('(14) Second box question', 12)
    p.option('☑', 'yes', 12)
    p.option('☐', 'no', 12)
    return p.save()


def make_format_letters():
    p = Page('format_letters.pdf')
    p.text('LETTERED OPTIONS WITH MARKS', 12, 'NotoB', 14, dy=28)
    p.text('1. Capital of Azerbaijan?', 12)
    p.option('✓', 'A) Bakı', 12)
    p.option('○', 'B) Gəncə', 12)
    p.option('○', 'C) Şəki', 12)
    p.y -= 14
    p.text('2. 2 + 2 = ?', 12)
    p.option('○', 'A) 3', 12)
    p.option('✓', 'B) 4', 12)
    return p.save()


def make_format_two_columns():
    p = Page('format_two_columns.pdf')
    y0 = p.height - 42
    p.y = y0
    p.text('1. Left column one: 5 + 5 = ?', 12)
    p.option('○', '9', 12)
    p.option('✓', '10', 12)
    p.y -= 14
    p.text('2. Left column two: capital?', 12)
    p.option('✓', 'Baku', 12)
    p.option('○', 'Ganja', 12)
    p.y = y0 - 7
    p.text('3. Right column three: 2 * 3 = ?', 310)
    p.option('○', '5', 310)
    p.option('✓', '6', 310)
    p.y -= 14
    p.text('4. Right column four: 7 - 1 = ?', 310)
    p.option('✓', '6', 310)
    p.option('○', '5', 310)
    return p.save()


def make_format_unsupported():
    """Lettered options without any correctness marker: must be rejected."""
    p = Page('format_unsupported_letters.pdf')
    p.text('1. Options have no correctness mark', 12)
    p.text('A) first option', 30)
    p.text('B) second option', 30)
    p.text('C) third option', 30)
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
        make_format_checkmarks(),
        make_format_filled_circles(),
        make_format_boxes(),
        make_format_letters(),
        make_format_two_columns(),
        make_format_unsupported(),
    ]
    for f in files:
        print(f.name, f.stat().st_size)
    if '--references' in sys.argv:
        import json

        REF_OUT.mkdir(parents=True, exist_ok=True)
        for f in files:
            if f.name == 'format_unsupported_letters.pdf':
                continue
            data = dump_reference(f)
            (REF_OUT / (f.stem + '.json')).write_text(
                json.dumps(data, ensure_ascii=False, indent=1) + '\n',
                encoding='utf-8',
            )
            print('reference', f.stem, 'questions', len(data['questions']))


if __name__ == '__main__':
    main()
