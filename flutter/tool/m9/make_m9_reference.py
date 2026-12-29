"""Generate the M9 Statistics / Settings / Help reference fixture.

Usage (from the repository root):
    python3 flutter/tool/m9/make_m9_reference.py

The script imports the unmodified Python constants and helpers. Pillow and Tk are stubbed because
only text constants, formatting helpers and config values are read.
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
    for name, mod in (
        ('PIL', pil),
        ('PIL.Image', image),
        ('PIL.ImageDraw', image_draw),
        ('PIL.ImageFont', image_font),
        ('PIL.ImageTk', image_tk),
    ):
        sys.modules.setdefault(name, mod)


stub_pil()
import fake_tk  # noqa: E402

fake_tk.install()

import config  # noqa: E402
import exam_engine  # noqa: E402
import exam_stats  # noqa: E402
from ui.help_window import KEYS, STEPS, TIPS  # noqa: E402

OUT = ROOT / 'flutter' / 'test' / 'fixtures' / 'm9' / 'm9_reference.json'


def main():
    data = {
        'help': {
            'title': 'How to use Exam Trainer',
            'tabs': ['Getting started', 'Keyboard & mouse', 'Tips'],
            'close_button': 'Got it',
            'steps': [[title, text] for title, text in STEPS],
            'key_sections': [
                [section, [[list(keys), what] for keys, what in rows]]
                for section, rows in KEYS
            ],
            'tips': list(TIPS),
        },
        'settings': {
            'title': 'Settings',
            'subtitle': f'{config.APP_NAME} {config.APP_VERSION}',
            'defaults': dict(config.DEFAULT_SETTINGS),
            'font_range': list(config.FONT_SIZE_RANGE),
            'modes': [
                [key, exam_engine.MODES[key]['label']]
                for key in exam_engine.MODE_ORDER
            ],
        },
        'stats': {
            'title': 'Statistics',
            'subtitle': 'Calculated from your saved exams.',
            'duration_cases': {
                str(v): exam_stats.fmt_duration(v)
                for v in [0, 7, 63, 185, 3600, 3900, 7325]
            },
            'clock_cases': {
                str(v): exam_stats.fmt_clock(v)
                for v in [0, 7, 63, 185, 3600, 3900, 7325]
            },
            'pct_cases': {
                'none': exam_stats.fmt_pct(None),
                'zero': exam_stats.fmt_pct(0),
                'exact': exam_stats.fmt_pct(69.23076923076923),
                'half': exam_stats.fmt_pct(12.5),
                'avg': exam_stats.fmt_pct(63.332499999999996),
            },
        },
    }
    OUT.write_text(json.dumps(data, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
    print('wrote', OUT)


if __name__ == '__main__':
    main()
