"""Tests for the evidence-based exam format profiles (non-legacy layouts)."""
import json
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

import pdf_parser  # noqa: E402
from pdf_parser import PDFLoadError  # noqa: E402

FIXTURES = ROOT / 'flutter' / 'test' / 'fixtures' / 'pdf'
REFERENCE = ROOT / 'flutter' / 'test' / 'fixtures' / 'reference_format'


def _t(text, top, x0=12.0, page=0, x1=200.0):
    return dict(k='t', p=page, top=top, bot=top + 11, x0=x0, x1=x1,
                text=text, maxx=300.0)


def _load_items(name):
    import pdfplumber
    with pdfplumber.open(str(FIXTURES / name)) as pdf:
        return pdf_parser.collect_items(pdf)


class TestFormatFixtures(unittest.TestCase):
    def check_reference(self, name):
        ref = json.loads((REFERENCE / f'{name}.json').read_text(encoding='utf-8'))
        questions, _profile = pdf_parser.parse_questions(_load_items(f'{name}.pdf'))
        self.assertEqual([q['num'] for q in questions],
                         [q['num'] for q in ref['questions']])
        for q, rq in zip(questions, ref['questions']):
            self.assertEqual([o['correct'] for o in q['opts']],
                             [o['correct'] for o in rq['opts']])
            self.assertEqual(
                [[i['text'] for i in o['items'] if i['k'] == 't'] for o in q['opts']],
                [[i['text'] for i in o['items'] if i['k'] == 't'] for o in rq['opts']],
            )
        self.assertEqual([pdf_parser.fingerprint(q) for q in questions],
                         ref['fingerprints'])

    def test_checkmark_circle_format(self):
        self.check_reference('format_checkmarks')

    def test_filled_circle_format(self):
        self.check_reference('format_filled_circles')

    def test_box_format(self):
        self.check_reference('format_boxes')

    def test_lettered_options_with_marks(self):
        self.check_reference('format_letters')

    def test_two_columns(self):
        self.check_reference('format_two_columns')

    def test_unsupported_lettered_layout_raises_clear_error(self):
        items = _load_items('format_unsupported_letters.pdf')
        with self.assertRaises(PDFLoadError) as ctx:
            pdf_parser.parse_questions(items)
        msg = str(ctx.exception)
        self.assertIn('no correct-answer mark was found', msg)
        self.assertIn('colours or highlighting', msg)

    def test_existing_legacy_fixture_unchanged(self):
        items = _load_items('sample_40.pdf')
        questions, profile = pdf_parser.parse_questions(items)
        self.assertEqual(profile['profile'], 'legacy')
        self.assertEqual(len(questions), 40)

    def test_legacy_fonts_and_spacing_fixture(self):
        self.check_reference('legacy_fonts_spacing')

    def test_legacy_marker_positions_fixture(self):
        self.check_reference('legacy_marker_positions')

    def test_legacy_multipage_fixture(self):
        self.check_reference('legacy_multipage')

    def test_legacy_bullets_without_correct_fixture_has_specific_error(self):
        items = _load_items('legacy_bullets_without_correct.pdf')
        with self.assertRaises(PDFLoadError) as ctx:
            pdf_parser.parse_questions(items)
        msg = str(ctx.exception)
        self.assertIn('legacy bullet', msg)
        self.assertIn('empty answer key', msg)
        self.assertIn('\u221a', msg)

    def test_all_supported_historical_legacy_fixtures_unchanged(self):
        names = [
            'azerbaijani', 'form_xobject', 'images_formulas',
            'layout_quirks', 'mixed_fonts', 'rotated_text', 'rotations',
            'sample_40', 'spacing_kerning', 'two_columns',
            'unusual_numbering',
        ]
        for name in names:
            with self.subTest(fixture=name):
                items = _load_items(f'{name}.pdf')
                expected = pdf_parser.group_questions(items)
                actual, profile = pdf_parser.parse_questions(items)
                self.assertEqual(profile['profile'], 'legacy')
                self.assertEqual(actual, expected)

    def test_legacy_bullets_without_correct_marker_rejected(self):
        items = [
            _t('1. Question', 10),
            _t('• first', 25, x0=30),
            _t('• second', 40, x0=30),
        ]
        with self.assertRaises(PDFLoadError) as ctx:
            pdf_parser.parse_questions(items)
        self.assertIn('legacy bullet', str(ctx.exception))


class TestSyntheticLayouts(unittest.TestCase):
    def test_filled_circle_requires_exactly_one_selected(self):
        items = [
            _t('1) Question', 10),
            _t('● a', 25, x0=30),
            _t('● b', 40, x0=30),
            _t('○ c', 55, x0=30),
        ]
        with self.assertRaises(PDFLoadError) as ctx:
            pdf_parser.parse_questions(items)
        self.assertIn('2 options marked as correct', str(ctx.exception))

    def test_cross_marks_without_correct_marker_rejected(self):
        items = [
            _t('1. Question', 10),
            _t('× a', 25, x0=30),
            _t('× b', 40, x0=30),
        ]
        with self.assertRaises(PDFLoadError) as ctx:
            pdf_parser.parse_questions(items)
        self.assertIn('cross marks', str(ctx.exception))

    def test_empty_circles_only_rejected(self):
        items = [
            _t('1. Question', 10),
            _t('○ a', 25, x0=30),
            _t('○ b', 40, x0=30),
        ]
        with self.assertRaises(PDFLoadError) as ctx:
            pdf_parser.parse_questions(items)
        self.assertIn('empty circles', str(ctx.exception))

    def test_check_and_box_marks_are_both_correct_and_rejected_together(self):
        items = [
            _t('1. Question', 10),
            _t('✓ a', 25, x0=30),
            _t('☑ b', 40, x0=30),
        ]
        with self.assertRaises(PDFLoadError) as ctx:
            pdf_parser.parse_questions(items)
        self.assertIn('2 options marked as correct', str(ctx.exception))

    def test_lettered_options_with_suffix_marks(self):
        items = [
            _t('1. Question', 10),
            _t('A) first ✓', 25, x0=30),
            _t('B) second', 40, x0=30),
            _t('2. Next', 60),
            _t('(A) one', 75, x0=30),
            _t('(B) two ✓', 90, x0=30),
        ]
        questions, _ = pdf_parser.parse_questions(items)
        self.assertEqual([q['num'] for q in questions], [1, 2])
        self.assertEqual([[o['correct'] for o in q['opts']] for q in questions],
                         [[True, False], [False, True]])
        self.assertEqual(questions[0]['opts'][0]['items'][0]['text'], 'first')

    def test_non_increasing_question_numbers_rejected(self):
        items = [
            _t('1. One', 10),
            _t('○ a', 25, x0=30),
            _t('✓ b', 40, x0=30),
            _t('1. Again', 60),
            _t('✓ a', 75, x0=30),
            _t('○ b', 90, x0=30),
        ]
        with self.assertRaises(PDFLoadError) as ctx:
            pdf_parser.parse_questions(items)
        self.assertIn('do not increase', str(ctx.exception))

    def test_paren_numbering_and_colon_numbering(self):
        for start, expect in (('(3) Question', 3), ('4: Question', 4)):
            items = [
                _t(start, 10),
                _t('● a', 25, x0=30),
                _t('○ b', 40, x0=30),
            ]
            questions, _ = pdf_parser.parse_questions(items)
            self.assertEqual(questions[0]['num'], expect)
            self.assertEqual([o['correct'] for o in questions[0]['opts']],
                             [True, False])

    def test_question_with_one_option_rejected(self):
        items = [
            _t('1. Question', 10),
            _t('✓ only one', 25, x0=30),
        ]
        with self.assertRaises(PDFLoadError) as ctx:
            pdf_parser.parse_questions(items)
        self.assertIn('at least 2', str(ctx.exception))

    def test_marker_glued_to_label_on_different_baseline(self):
        items = [
            _t('1. Question', 10),
            _t('✓', 25, x0=30),
            _t('first', 28, x0=40),
            _t('○', 43, x0=30),
            _t('second', 46, x0=40),
        ]
        questions, _ = pdf_parser.parse_questions(items)
        self.assertEqual([o['items'][0]['text'] for o in questions[0]['opts']],
                         ['first', 'second'])
        self.assertEqual([o['correct'] for o in questions[0]['opts']],
                         [True, False])


if __name__ == '__main__':
    unittest.main()
