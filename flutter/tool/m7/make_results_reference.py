"""Generate the M7 Results reference fixture from the unmodified Python application.

Usage (from the repository root):
    python3 flutter/tool/m7/make_results_reference.py

The script imports the real `exam_engine.Session`, `export.numbers_text`/`results_text`/
`_selected` and the real `ui.results_screen.ResultsScreen._selected` method. Pillow is stubbed
because only the text helpers are executed (no PDF is rendered here). The fixture covers a
sequential 6-question exam with correct, wrong, unanswered and marked questions.
"""
import json
import sys
import types
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / 'tests'))


def stub_pil():
    pil = types.ModuleType('PIL')
    image = types.ModuleType('PIL.Image')
    image_draw = types.ModuleType('PIL.ImageDraw')
    image_font = types.ModuleType('PIL.ImageFont')
    image_tk = types.ModuleType('PIL.ImageTk')
    pil.Image = image
    pil.ImageDraw = image_draw
    pil.ImageFont = image_font
    pil.ImageTk = image_tk
    sys.modules.setdefault('PIL', pil)
    sys.modules.setdefault('PIL.Image', image)
    sys.modules.setdefault('PIL.ImageDraw', image_draw)
    sys.modules.setdefault('PIL.ImageFont', image_font)
    sys.modules.setdefault('PIL.ImageTk', image_tk)


stub_pil()
import fake_tk  # noqa: E402

fake_tk.install()

import exam_engine  # noqa: E402
import export  # noqa: E402
from ui.results_screen import ResultsScreen  # noqa: E402

OUT = ROOT / 'flutter' / 'test' / 'fixtures' / 'results' / 'm7_results_reference.json'


class FakeBank:
    name = 'Sample'

    def __init__(self):
        self.q = {
            n: {
                'opts': [{'correct': i == 1} for i in range(4)],
                'stem': [],
                'items': [],
            }
            for n in range(1, 7)
        }

    def fp(self, num):
        return f'fp{num}'


def build_session():
    bank = FakeBank()
    cfg = exam_engine.ExamConfig(pdf_id=1, mode='sequential', pool=[1, 2, 3, 4, 5, 6], count=6)
    s = exam_engine.Session(
        bank,
        cfg,
        ids=[1, 2, 3, 4, 5, 6],
        order=[[0, 1, 2, 3] for _ in range(6)],
        ans=[1, 0, None, 1, 2, 1],
        flags=[2, 4],
        elapsed=12.0,
        started_at='2026-12-24T12:00:00',
    )
    s.finalize()
    return s


class DummyResults:
    def __init__(self, session):
        self.s = session
        self.v_filter = types.SimpleNamespace(value='all')

    def set_filter(self, value):
        self.v_filter = types.SimpleNamespace(get=lambda: value)


def main():
    s = build_session()
    summary = s.summary()
    verdicts = {'correct': '✔ correct', 'wrong': '✘ wrong', 'skipped': '– unanswered'}
    counts = {
        'all': len(s.ids),
        'wrong': sum(s.status(i) == 'wrong' for i in range(len(s.ids))),
        'skipped': s.unanswered(),
        'marked': len(s.flags),
    }
    selected = {}
    dummy = DummyResults(s)
    for flt in ('all', 'wrong', 'skipped', 'marked'):
        dummy.set_filter(flt)
        selected[flt] = ResultsScreen._selected(dummy)
    headers = []
    for i, num in enumerate(s.ids):
        verdict = verdicts[s.status(i)]
        headers.append(f'{i + 1}.   (#{num})   {verdict}' + ('   ⚑ marked' if i in s.flags else ''))

    ring_cases = {}
    for pct in (0, 12.5, 2.5, 35.714285714285715, 49.5, 50, 67.5, 69.9, 70, 100, 121.0):
        col = 'okb' if pct >= 70 else ('warn' if pct >= 50 else 'badb')
        ring_cases[str(pct)] = {'text': f'{pct:.0f}%', 'color': col}

    data = {
        'config': s.config.to_dict(),
        'ids': s.ids,
        'ans': s.ans,
        'flags': sorted(s.flags),
        'summary': summary,
        'statuses': [s.status(i) for i in range(len(s.ids))],
        'verdicts': [verdicts[s.status(i)] for i in range(len(s.ids))],
        'headers': headers,
        'counts': counts,
        'selected': selected,
        'wrong_ids': s.wrong_ids(),
        'numbers_text': export.numbers_text(s.wrong_ids()),
        'results_text': export.results_text(s, 'Sample'),
        'export_selected': {
            'all': export._selected(s, 'all'),
            'wrong': export._selected(s, 'wrong'),
            'marked': export._selected(s, 'marked'),
        },
        'ring_cases': ring_cases,
        'pdf_name': 'Sample',
        'mode_label': exam_engine.mode_label(s.mode),
        'review_subtitle': f'Sample  ·  {exam_engine.mode_label(s.mode)} mode  ·  review',
        'subtitle': f'Sample  ·  {exam_engine.mode_label(s.mode)} mode',
        'title': f'{summary["correct"]} / {summary["n"]} correct',
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(data, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
    print(f'wrote {OUT}')


if __name__ == '__main__':
    main()
