"""Dumps the Python reference parser output for each parity fixture PDF.

Run with the project virtualenv:

    .venv/bin/python flutter/tool/pdf_parity/dump_reference.py

The reference is the unmodified Python parser (pdf_parser.py, pdfplumber). For each PDF it writes
flutter/test/fixtures/reference/<name>.json with:
  - per-page raw lines (text + x0/top/x1/bottom/maxx)
  - per-page raw images (x0/top/x1/bottom)
  - the collect_items stream (flattened reading order) incl. bullet glue
  - group_questions output and per-question fingerprints
  - collect_items progress pages count
"""
import argparse
import hashlib
import json
import sys
from pathlib import Path

import pdfplumber

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT))
import pdf_parser  # noqa: E402

PDF_DIR = ROOT / 'flutter' / 'test' / 'fixtures' / 'pdf'
REF_DIR = ROOT / 'flutter' / 'test' / 'fixtures' / 'reference'


def dump(path):
    with pdfplumber.open(path) as pdf:
        pages = []
        for pi, page in enumerate(pdf.pages):
            lines = page.extract_text_lines(strip=True)
            maxx = max([l['x1'] for l in lines], default=0)
            images = [
                dict(x0=im['x0'], top=im['top'], x1=im['x1'], bottom=im['bottom'])
                for im in page.images
            ]
            pages.append({
                'page': pi,
                'width': page.width,
                'height': page.height,
                'rotation': page.rotation,
                'maxx': maxx,
                'lines': [
                    dict(text=l['text'], x0=l['x0'], top=l['top'], x1=l['x1'], bottom=l['bottom'])
                    for l in lines
                ],
                'images': images,
            })
        items = pdf_parser.collect_items(pdf)
    questions = pdf_parser.group_questions(items)
    return {
        'file': path.name,
        'sha256': hashlib.sha256(path.read_bytes()).hexdigest(),
        'pages': pages,
        'items': items,
        'questions': questions,
        'fingerprints': [pdf_parser.fingerprint(q) for q in questions],
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', default=str(REF_DIR))
    ap.add_argument('files', nargs='*')
    args = ap.parse_args()
    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    files = [Path(f) for f in args.files] if args.files else sorted(PDF_DIR.glob('*.pdf'))
    if not files:
        raise SystemExit('No fixtures in %s - run make_fixtures.py first' % PDF_DIR)
    for path in files:
        data = dump(path)
        out = out_dir / (path.stem + '.json')
        out.write_text(json.dumps(data, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
        print('%-24s pages=%d lines=%d images=%d questions=%d' % (
            path.name, len(data['pages']),
            sum(len(p['lines']) for p in data['pages']),
            sum(len(p['images']) for p in data['pages']),
            len(data['questions'])))


if __name__ == '__main__':
    main()
