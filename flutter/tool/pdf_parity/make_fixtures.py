"""Builds the PDF parity fixture corpus for M1/M2.

Run with the project virtualenv (needs reportlab, Pillow):

    .venv/bin/python flutter/tool/pdf_parity/make_fixtures.py

Outputs PDFs into flutter/test/fixtures/pdf/. Fixtures are deterministic (invariant=1).
The fixtures cover the parser features and the edge cases named in the migration plan:
text, positions, images, reading order, Azerbaijani characters, multiple columns,
mixed fonts, rotated pages, unusual numbering and spacing.
"""
from pathlib import Path
import sys

from reportlab.lib.utils import ImageReader
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / 'flutter' / 'test' / 'fixtures' / 'pdf'
sys.path.insert(0, str(ROOT / 'tests'))
import make_sample_pdf  # noqa: E402

DEJAVU = ROOT / '.venv' / 'lib' / 'python3.12' / 'site-packages'  # placeholder, replaced below
CANDIDATE_DEJAVU = [
    Path.home() / '.local/share/fonts/DejaVuSans.ttf',
    Path('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'),
    Path('/usr/share/fonts/TTF/DejaVuSans.ttf'),
]
NOTO = ROOT / 'flutter' / 'assets' / 'fonts' / 'NotoSans-Regular.ttf'
NOTO_BOLD = ROOT / 'flutter' / 'assets' / 'fonts' / 'NotoSans-Bold.ttf'


def dejavu_path():
    for p in CANDIDATE_DEJAVU:
        if p.exists():
            return p
    raise SystemExit('DejaVuSans.ttf not found (needed for bullet / check-mark glyphs)')


def register_fonts():
    pdfmetrics.registerFont(TTFont('DV', str(dejavu_path())))
    pdfmetrics.registerFont(TTFont('Noto', str(NOTO)))
    pdfmetrics.registerFont(TTFont('NotoB', str(NOTO_BOLD)))


def picture(w, h, label):
    im = Image.new('RGB', (w, h), (230, 240, 255))
    d = ImageDraw.Draw(im)
    d.rectangle([2, 2, w - 3, h - 3], outline=(47, 111, 237), width=3)
    d.text((10, max(0, h // 2 - 6)), label, fill=(0, 0, 0))
    return ImageReader(im)


class Page:
    """Small helper around a reportlab canvas with a top-based cursor in PDF points."""

    def __init__(self, path, pagesize=(595, 842), rotation=0):
        self.c = canvas.Canvas(str(path), pagesize=pagesize, invariant=1)
        self.width, self.height = pagesize
        self.rotation = rotation
        if rotation:
            self.c.setPageRotation(rotation)
        self.y = self.height - 42

    def text(self, s, x, font='DV', size=11, dy=14, y=None):
        if y is None:
            y = self.y
            self.y -= dy
        self.c.setFont(font, size)
        self.c.drawString(x, y, s)
        return y

    def raw(self, s, x, font, size, y):
        self.c.setFont(font, size)
        self.c.drawString(x, y, s)

    def image(self, x, y, w, h, label='img'):
        self.c.drawImage(picture(max(8, int(w)), max(8, int(h)), label), x, y, width=w, height=h)

    def new_page(self):
        self.c.showPage()
        if self.rotation:
            self.c.setPageRotation(self.rotation)
        self.y = self.height - 42

    def save(self):
        self.c.save()


def make_basic_40():
    make_sample_pdf.make(OUT / 'sample_40.pdf', n_questions=40)


def make_no_questions():
    p = Page(OUT / 'no_questions.pdf')
    p.text('This page has text but no numbered questions.', 12, 'DV', 12)
    p.save()


def make_sample_1500():
    # Kept out of git (large, generated on demand); the parity runner can use it.
    make_sample_pdf.make(OUT.parent.parent / 'pdf_large' / 'sample_1500.pdf', n_questions=1500)


def make_azerbaijani():
    p = Page(OUT / 'azerbaijani.pdf')
    p.text('AZƏRBAYCAN DİLİ VƏ ƏLİFBA — TEST', 12, 'NotoB', 14, dy=30)
    qs = [
        ('"Ələddin" sözünün ilk hərfi hansıdır?', ['Ə', 'Ğ', 'İ', 'Ş'], 2, 'Noto'),
        ('Aşağıdakılardan hansı sözün tərkibində "ı" hərfi var?', ['İşıq', 'qış', 'günəş', 'bulud'], 1, 'Noto'),
        ('Çiçək, ördək, üzüm, şüşə — hansı sözdə "ö" hərfi yoxdur?', ['Çiçək', 'ördək', 'üzüm', 'şüşə'], 2, 'Noto'),
        ('Böyük hərflər: Ə, Ğ, İ, I, Ö, Ş, Ü, Ç. Hansı cüt doğrudur?', ['İ — I', 'Ə — E', 'Ş — S', 'Ü — U'], 2, 'Noto'),
    ]
    for n, (stem, opts, correct, font) in enumerate(qs, 1):
        p.text(f'{n}. {stem}', 12, font)
        for i, o in enumerate(opts):
            if i == correct:
                p.raw('√', 30, 'DV', 11, p.y)
                p.text(' ' + o, 42, font, dy=15)
            else:
                p.raw('•', 30, 'DV', 11, p.y)
                p.text(' ' + o, 42, font, dy=15)
        p.y -= 12
    p.save()


def make_mixed_fonts():
    p = Page(OUT / 'mixed_fonts.pdf')
    p.text('1. Times stem: What is the capital of Azerbaijan?', 12, 'Times-Roman', 11.5)
    for mark, txt, font in [('•', 'Ganja', 'Helvetica'), ('•', 'Sumqayit', 'Helvetica-Oblique'),
                            ('√', 'Baku', 'Helvetica-Bold'), ('•', 'Shaki', 'Courier')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, font, 10.5, dy=15)
    p.y -= 10
    p.text('2. Courier stem: 2 + 2 = ?', 12, 'Courier', 10)
    for mark, txt, font in [('√', '4', 'Times-Bold'), ('•', '3', 'Times-Italic'), ('•', '5', 'Noto')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, font, 12, dy=15)
    p.y -= 10
    p.text('3. Qarışıq şriftlər: Bakı, Gəncə, Sumqayıt, Şəki.', 12, 'DV', 11)
    for mark, txt in [('•', 'Bakı'), ('√', 'Gəncə'), ('•', 'Sumqayıt'), ('•', 'Şəki')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, 'Noto', 11, dy=15)
    p.save()


def make_two_columns():
    p = Page(OUT / 'two_columns.pdf')
    y0 = p.height - 42
    # Left column: marker at x=12 (<20) so its questions are recognised.
    p.y = y0
    p.text('1. LEFT column question one: 5 + 5 = ?', 12)
    for mark, txt in [('•', '9'), ('√', '10'), ('•', '11')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, 'DV', 11, dy=15)
    p.y -= 12
    p.text('2. LEFT column question two: capital?', 12)
    for mark, txt in [('•', 'Ganja'), ('√', 'Baku')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, 'DV', 11, dy=15)
    # Right column: number at x=310 (>=20) and markers at x=328 (>=45).
    p.y = y0
    p.text('3. RIGHT column question three: 2 * 3 = ?', 310)
    for mark, txt in [('•', '5'), ('√', '6')]:
        p.raw(mark, 328, 'DV', 11, p.y)
        p.text(' ' + txt, 340, 'DV', 11, dy=15)
    p.y -= 12
    p.text('4. RIGHT column question four: 7 - 1 = ?', 310)
    for mark, txt in [('•', '6'), ('•', '5')]:
        p.raw(mark, 328, 'DV', 11, p.y)
        p.text(' ' + txt, 340, 'DV', 11, dy=15)
    # Left column again, below both right-column questions.
    p.y = y0 - 140
    p.text('5. LEFT column question five after right column.', 12)
    for mark, txt in [('√', 'yes'), ('•', 'no')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, 'DV', 11, dy=15)
    p.save()


def make_rotated():
    # Content is drawn unrotated in page space; the page itself carries /Rotate 90.
    p = Page(OUT / 'rotated.pdf', rotation=90)
    p.text('1. Rotated page question: 3 + 4 = ?', 12, 'Noto', 11)
    for mark, txt in [('•', '6'), ('√', '7'), ('•', '8')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, 'DV', 11, dy=15)
    p.y -= 12
    p.text('2. İkinci sual: Şəki, Gəncə, Bakı.', 12, 'Noto', 11)
    for mark, txt in [('√', 'Bakı'), ('•', 'Şəki')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, 'DV', 11, dy=15)
    p.save()


def make_unusual_numbering():
    p = Page(OUT / 'unusual_numbering.pdf')
    p.text('UNEC SINAQ İMTAHANI — VARYANT 7', 12, 'DV', 14, dy=28)
    p.text('12. Birinci sual: 1 + 1 = ?', 12)
    for mark, txt in [('•', '1'), ('√', '2'), ('•', '3')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, 'DV', 11, dy=15)
    p.y -= 16
    # Detached number: the stem text comes BEFORE the number line.
    p.text('Bu sualın nömrəsi aşağıdakı sətirdədir.', 12)
    p.text('13.', 12)
    for mark, txt in [('√', 'doğru'), ('•', 'yanlış')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, 'DV', 11, dy=15)
    p.y -= 16
    # Number-less stem start after a >10pt gap following an option.
    p.text('Nömrəsiz sualın mətni buradadır.', 12)
    for mark, txt in [('•', 'A'), ('√', 'B')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, 'DV', 11, dy=15)
    p.y -= 16
    p.text('14. Leading zeros question', 12)
    for mark, txt in [('√', 'ok'), ('•', 'no')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, 'DV', 11, dy=15)
    p.y -= 16
    # Bullet on a slightly different baseline than its label -> collect_items glue.
    p.raw('•', 30, 'DV', 11, p.y)
    p.text('glued label at 52', 52, 'DV', 11, dy=0, y=p.y - 5)
    p.y -= 16
    p.raw('√', 30, 'DV', 11, p.y)
    p.text('glued correct label', 52, 'DV', 11, dy=0, y=p.y - 5)
    p.y -= 18
    p.text('15. Spacing: tight', 12)
    p.raw('AB', 120, 'DV', 11, p.y + 14)
    p.raw('CD', 120 + pdfmetrics.stringWidth('AB', 'DV', 11) + 1.0, 'DV', 11, p.y + 14)
    p.text('gap', 200)
    p.raw('EF', 240, 'DV', 11, p.y + 14)
    p.raw('GH', 240 + pdfmetrics.stringWidth('EF', 'DV', 11) + 6.0, 'DV', 11, p.y + 14)
    for mark, txt in [('•', 'variant with wide   gaps'), ('√', 'variant   correct')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, 'DV', 11, dy=15)
    p.y -= 16
    # 6 digits: not a question number.
    p.text('100000. Too many digits for a question number', 12)
    p.text('not part of any option above', 12)
    p.y -= 16
    # number at x=19.5 (detected) and x=20.5 (not detected)
    p.text('16. Number near the left margin boundary', 19.5)
    for mark, txt in [('√', 'inside'), ('•', 'outside')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, 'DV', 11, dy=15)
    p.y -= 16
    p.text('17. Number at x=19.5 is detected', 19.5)
    for mark, txt in [('√', 'yes'), ('•', 'no')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, 'DV', 11, dy=15)
    p.y -= 16
    p.text('18. This number sits at x=20.5 and is NOT detected', 20.5)
    for mark, txt in [('√', 'a'), ('•', 'b')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, 'DV', 11, dy=15)
    p.save()


def make_images_formulas():
    p = Page(OUT / 'images_formulas.pdf')
    p.text('1. Look at the figure: 2 + 2 = ?', 12, 'Noto')
    p.y -= 6
    p.image(44, p.y - 44, 70, 40, 'fig 1')
    p.y -= 56
    p.text('• 3', 30, 'DV', dy=15)
    p.text('√ 4', 30, 'DV', dy=15)
    p.text('• 5', 30, 'DV', dy=18)
    p.y -= 14
    # Inline formula image to the right of the stem on the same visual line.
    y = p.y
    p.text('2. Inline formula:', 12, 'Noto', dy=0, y=y)
    p.image(150, y - 4, 48, 18, 'f(x)')
    p.y -= 26
    # Tiny images that must be skipped by collect_items (< 3pt in a dimension).
    p.image(44, p.y - 10, 2, 20, 'thin')
    p.image(60, p.y - 4, 30, 2, 'flat')
    p.y -= 18
    p.text('• wrong', 30, 'DV', dy=15)
    p.text('√ right', 30, 'DV', dy=18)
    p.y -= 16
    p.text('3. Option with a picture below it:', 12, 'Noto')
    p.text('• first option', 30, 'DV', dy=6)
    p.image(44, p.y - 30, 40, 24, 'opt img')
    p.y -= 38
    p.text('√ second option', 30, 'DV', dy=15)
    p.text('• third option', 30, 'DV', dy=18)
    p.y -= 16
    # Junk placeholder text next to a picture, like the PDFs that leave ". . ." behind.
    p.text('4. Picture with placeholder text nearby:', 12, 'Noto')
    y = p.y
    p.image(44, y - 40, 90, 42, 'photo')
    p.text('. . .', 150, 'DV', 9, dy=0, y=y - 22)
    p.text(', , ,', 150, 'DV', 9, dy=0, y=y - 34)
    p.y -= 54
    p.text('√ correct', 30, 'DV', dy=15)
    p.text('• incorrect', 30, 'DV', dy=15)
    p.save()


def make_layout_quirks():
    p = Page(OUT / 'layout_quirks.pdf')
    p.text('PREAMBLE LINE ONE', 12, 'DV', 12, dy=16)
    p.text('Preamble line two that is not a question.', 12, 'DV', 11, dy=24)
    p.text('1. A question with no options at all', 12)
    p.y -= 18
    # A marker before any question number: ignored, but moves `prev`.
    p.text('• stray marker before first option question?', 30, 'DV')
    p.y -= 24
    p.text('2. Question with long wrapped option text:', 12)
    p.text('• This option is long and wraps onto the next line which starts', 30)
    p.text('at x=44 continuation of the first option', 44)
    p.text('√ Correct option that also wraps onto a second line which is', 30)
    p.text('short', 44)
    p.text('• Final option', 30)
    p.y -= 20
    p.text('3. Bullet glue and trailing space boundary:', 12)
    p.y -= 6
    p.text('. . .', 100)
    p.raw('•', 44.5, 'DV', 11, p.y)  # x0 < 45 -> marker, also within glue range
    p.text('label at x=52 with baseline 4pt lower', 52, 'DV', 11, dy=0, y=p.y - 4)
    p.y -= 16
    p.raw('•', 45.5, 'DV', 11, p.y)  # x0 >= 45 -> not a marker
    p.text('label after x=45 marker boundary', 58, 'DV', 11, dy=0, y=p.y - 4)
    p.y -= 18
    p.text('4. Final question: 10 - 3 = ?', 12)
    p.text('√ 7', 30, 'DV', dy=15)
    p.text('• 8', 30, 'DV', dy=15)
    p.save()



def make_spacing_kerning():
    p = Page(OUT / 'spacing_kerning.pdf')
    # Question 1 uses a TJ array with kerning adjustments.
    t = p.c.beginText(12, p.y)
    t.setFont('DV', 11)
    t._code.append('[(1.) -250 (Ker) 120 (ned) -80 ( words)] TJ')
    p.c.drawText(t)
    p.y -= 15
    for mark, txt in [('•', 'wrong'), ('√', 'right')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, 'DV', 11, dy=15)
    p.y -= 16
    # Question 2 uses character spacing (Tc) and word spacing (Tw).
    t = p.c.beginText(12, p.y)
    t.setFont('DV', 11)
    t.setCharSpace(0.7)
    t.setWordSpace(2.0)
    t.textOut('2. Spaced text with Tc and Tw')
    p.c.drawText(t)
    p.y -= 15
    for mark, txt in [('√', 'spaced right'), ('•', 'spaced wrong')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, 'DV', 11, dy=15)
    p.y -= 16
    # Question 3 contains explicit ligature characters (U+FB01, U+FB02, U+FB00).
    p.text('3. Ligature: \ufb01le \ufb02ow \ufb01nal e\ufb00ect', 12, 'DV')
    for mark, txt in [('•', '\ufb02ag'), ('√', '\ufb01ne')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, 'DV', 11, dy=15)
    p.y -= 16
    # Question 4 mixes a bold font run inline with the regular font.
    y = p.y
    p.raw('4. Mixed ', 12, 'DV', 11, y)
    x = 12 + pdfmetrics.stringWidth('4. Mixed ', 'DV', 11)
    p.raw('bold', x, 'DV', 11, y)  # same face, separate text object
    x += pdfmetrics.stringWidth('bold', 'DV', 11)
    p.raw(' run inline', x, 'DV', 11, y)
    p.y -= 15
    for mark, txt in [('√', 'yes'), ('•', 'no')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, 'DV', 11, dy=15)
    p.save()


def make_form_xobject():
    p = Page(OUT / 'form_xobject.pdf')
    c = p.c
    c.beginForm('question_form', 0, 0, 520, 150)
    c.setFont('DV', 11)
    c.drawString(12, 120, '1. Question inside a form XObject: 2 + 2 = ?')
    c.drawString(30, 104, '\u2022 3')
    c.drawString(30, 89, '\u221a 4')
    c.drawString(30, 74, '\u2022 5')
    c.drawImage(picture(70, 36, 'form img'), 44, 20, width=70, height=36)
    c.endForm()
    c.doForm('question_form')
    p.y = 640
    p.text('2. Question outside the form XObject', 12, 'DV')
    for mark, txt in [('\u2022', 'wrong'), ('\u221a', 'right')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, 'DV', 11, dy=15)
    p.save()


def make_rotations():
    c = canvas.Canvas(str(OUT / 'rotations.pdf'), pagesize=(595, 842), invariant=1)
    for rot in (0, 90, 180, 270):
        c.setPageRotation(rot)
        c.setFont('DV', 11)
        c.drawString(12, 800, f'1. Rotation {rot} question: 3 + 4 = ?')
        c.drawString(30.3, 784, '\u2022 6')
        c.drawString(30.3, 769, '\u221a 7')
        c.drawString(30.3, 754, '\u2022 8')
        c.drawImage(picture(70, 40, f'rot {rot}'), 44, 690, width=70, height=40)
        c.drawString(12, 660, f'2. Second rotation {rot} question')
        c.drawString(30.3, 644, '\u221a yes')
        c.drawString(30.3, 629, '\u2022 no')
        c.showPage()
    c.save()


def make_rotated_text():
    p = Page(OUT / 'rotated_text.pdf')
    p.text('1. Upright question before rotated text', 12, 'DV')
    for mark, txt in [('\u2022', 'wrong'), ('\u221a', 'right')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, 'DV', 11, dy=15)
    p.y -= 30
    # A question block rotated 90 degrees counter-clockwise in page space.
    c = p.c
    c.saveState()
    c.translate(12, 200)
    c.rotate(90)
    c.setFont('DV', 11)
    c.drawString(0, 0, '13. Rotated ninety degrees: 2 + 2 = ?')
    c.drawString(0, -15, '\u221a 4')
    c.drawString(0, -30, '\u2022 5')
    c.restoreState()
    # A short rotated watermark further right.
    c.saveState()
    c.translate(300, 200)
    c.rotate(90)
    c.setFont('DV', 9)
    c.drawString(0, 0, 'UNEC rotated watermark 2026')
    c.restoreState()
    p.y -= 40
    p.text('2. Upright question after rotated text', 12, 'DV')
    for mark, txt in [('\u221a', 'ok'), ('\u2022', 'no')]:
        p.raw(mark, 30, 'DV', 11, p.y)
        p.text(' ' + txt, 42, 'DV', 11, dy=15)
    p.save()


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    register_fonts()
    make_basic_40()
    make_no_questions()
    make_azerbaijani()
    make_mixed_fonts()
    make_two_columns()
    make_rotated()
    make_unusual_numbering()
    make_images_formulas()
    make_layout_quirks()
    make_spacing_kerning()
    make_form_xobject()
    make_rotations()
    make_rotated_text()
    if '--large' in sys.argv:
        (OUT.parent.parent / 'pdf_large').mkdir(parents=True, exist_ok=True)
        make_sample_1500()
    for f in sorted(OUT.glob('*.pdf')):
        print(f.name, f.stat().st_size)


if __name__ == '__main__':
    main()
