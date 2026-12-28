"""Compares the Dart/PDFium parity output with the Python reference output.

Usage:
    .venv/bin/python flutter/tool/pdf_parity/compare.py [--coord-tol 0.75] [names...]

Reference JSON: flutter/test/fixtures/reference/<name>.json (dump_reference.py)
Dart JSON:      flutter/test/fixtures/dart/<name>.json      (dump_dart.dart)

Text, question structure and fingerprints must match exactly. Coordinates
may differ by at most --coord-tol points (PDFium's glyph advance widths are
rounded slightly differently from pdfminer's font metrics).
"""
import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
REF_DIR = ROOT / 'flutter' / 'test' / 'fixtures' / 'reference'
DART_DIR = ROOT / 'flutter' / 'test' / 'fixtures' / 'dart'


def close(a, b, tol):
    return abs(a - b) <= tol


def compare_coords(ref, got, keys, tol, path, errs, stats):
    for k in keys:
        if k not in ref or k not in got:
            errs.append('%s: missing coordinate %r (ref=%r got=%r)' % (path, k, ref.get(k), got.get(k)))
            continue
        d = abs(ref[k] - got[k])
        if d > stats['max']:
            stats['max'] = d
            stats['max_at'] = (path, k, ref[k], got[k])
        if not close(ref[k], got[k], tol):
            errs.append('%s: %s ref=%.3f got=%.3f diff=%.3f' % (path, k, ref[k], got[k], ref[k] - got[k]))


def item_key(it):
    return (it['k'], it.get('text'))


def compare_item_stream(ref_items, got_items, tol, path, errs, stats, check_opt=True):
    if len(ref_items) != len(got_items):
        errs.append('%s: item count ref=%d got=%d' % (path, len(ref_items), len(got_items)))
    for i, (r, g) in enumerate(zip(ref_items, got_items)):
        p = '%s[%d]' % (path, i)
        if r['k'] != g['k']:
            errs.append('%s: kind ref=%s got=%s (ref=%r got=%r)' % (p, r['k'], g['k'], r.get('text'), g.get('text')))
            continue
        if r['k'] == 't':
            if r.get('text') != g.get('text'):
                errs.append('%s: text ref=%r got=%r' % (p, r.get('text'), g.get('text')))
            compare_coords(r, g, ['x0', 'x1', 'top', 'bot', 'maxx'], tol, p, errs, stats)
            if r.get('p') != g.get('p'):
                errs.append('%s: page ref=%r got=%r' % (p, r.get('p'), g.get('p')))
            if check_opt and bool(r.get('opt')) != bool(g.get('opt')):
                errs.append('%s: opt ref=%r got=%r' % (p, r.get('opt'), g.get('opt')))
        else:
            compare_coords(r, g, ['x0', 'x1', 'top', 'bot'], tol, p, errs, stats)
            if r.get('p') != g.get('p'):
                errs.append('%s: page ref=%r got=%r' % (p, r.get('p'), g.get('p')))


def compare_question(qr, qg, idx, tol, path, errs, stats):
    p = '%s[%d]' % (path, idx)
    if qr['num'] != qg['num']:
        errs.append('%s: num ref=%r got=%r' % (p, qr.get('num'), qg.get('num')))
    compare_item_stream(qr['stem'], qg['stem'], tol, p + '.stem', errs, stats)
    if len(qr['opts']) != len(qg['opts']):
        errs.append('%s: option count ref=%d got=%d' % (p, len(qr['opts']), len(qg['opts'])))
    for j, (or_, og) in enumerate(zip(qr['opts'], qg['opts'])):
        if or_['correct'] != og['correct']:
            errs.append('%s.opts[%d]: correct ref=%r got=%r' % (p, j, or_['correct'], og['correct']))
        compare_item_stream(or_['items'], og['items'], tol, '%s.opts[%d].items' % (p, j), errs, stats)


def compare_file(name, tol, ref_dir=REF_DIR, dart_dir=DART_DIR):
    ref = json.loads((ref_dir / (name + '.json')).read_text(encoding='utf-8'))
    got = json.loads((dart_dir / (name + '.json')).read_text(encoding='utf-8'))
    errs = []
    stats = {'max': 0.0, 'max_at': None}
    nlines = nimages = nq = 0
    if len(ref['pages']) != len(got['pages']):
        errs.append('pages: ref=%d got=%d' % (len(ref['pages']), len(got['pages'])))
    for pi, (pr, pg) in enumerate(zip(ref['pages'], got['pages'])):
        p = 'page[%d]' % pi
        if pr['rotation'] != pg['rotation']:
            errs.append('%s: rotation ref=%r got=%r' % (p, pr['rotation'], pg['rotation']))
        compare_coords(pr, pg, ['width', 'height', 'maxx'], tol, p, errs, stats)
        nlines += len(pr['lines'])
        if len(pr['lines']) != len(pg['lines']):
            errs.append('%s: line count ref=%d got=%d' % (p, len(pr['lines']), len(pg['lines'])))
        for li, (lr, lg) in enumerate(zip(pr['lines'], pg['lines'])):
            lp = '%s.lines[%d]' % (p, li)
            if lr['text'] != lg['text']:
                errs.append('%s: text ref=%r got=%r' % (lp, lr['text'], lg['text']))
            compare_coords(lr, lg, ['x0', 'x1', 'top', 'bottom'], tol, lp, errs, stats)
        nimages += len(pr['images'])
        if len(pr['images']) != len(pg['images']):
            errs.append('%s: image count ref=%d got=%d' % (p, len(pr['images']), len(pg['images'])))
        for ii, (ir, ig) in enumerate(zip(pr['images'], pg['images'])):
            ip = '%s.images[%d]' % (p, ii)
            compare_coords(ir, ig, ['x0', 'x1', 'top', 'bottom'], tol, ip, errs, stats)
    compare_item_stream(ref['items'], got['items'], tol, 'items', errs, stats)
    nq = len(ref['questions'])
    if len(ref['questions']) != len(got['questions']):
        errs.append('questions: count ref=%d got=%d' % (len(ref['questions']), len(got['questions'])))
    for qi, (qr, qg) in enumerate(zip(ref['questions'], got['questions'])):
        compare_question(qr, qg, qi, tol, 'questions', errs, stats)
    if ref['fingerprints'] != got['fingerprints']:
        errs.append('fingerprints differ: ref=%r got=%r' % (ref['fingerprints'], got['fingerprints']))
    return {
        'name': name, 'errors': errs, 'max_coord_diff': stats['max'],
        'max_at': stats['max_at'], 'lines': nlines, 'images': nimages, 'questions': nq,
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--coord-tol', type=float, default=0.75)
    ap.add_argument('--verbose', action='store_true')
    ap.add_argument('--ref-dir', default=str(REF_DIR))
    ap.add_argument('--dart-dir', default=str(DART_DIR))
    ap.add_argument('--max-errors', type=int, default=8)
    ap.add_argument('names', nargs='*')
    args = ap.parse_args()
    ref_dir = Path(args.ref_dir)
    dart_dir = Path(args.dart_dir)
    names = args.names or sorted(p.stem for p in ref_dir.glob('*.json'))
    failed = 0
    for name in names:
        if not (ref_dir / (name + '.json')).exists():
            print('%-24s SKIP (no reference)' % name)
            continue
        if not (dart_dir / (name + '.json')).exists():
            print('%-24s SKIP (no dart output)' % name)
            continue
        r = compare_file(name, args.coord_tol, ref_dir, dart_dir)
        status = 'OK  ' if not r['errors'] else 'FAIL'
        maxs = ''
        if r['max_at']:
            p, k, a, b = r['max_at']
            maxs = ' maxΔ=%.3fpt @%s.%s (ref %.3f / got %.3f)' % (b - a if b > a else a - b, p, k, a, b)
        print('%-24s %s lines=%-4d images=%-2d questions=%-3d%s' % (
            name, status, r['lines'], r['images'], r['questions'], maxs))
        if r['errors']:
            failed += 1
            limit = len(r['errors']) if args.verbose else args.max_errors
            for e in r['errors'][:limit]:
                print('    ' + e)
            if len(r['errors']) > limit:
                print('    ... and %d more' % (len(r['errors']) - limit))
    sys.exit(1 if failed else 0)


if __name__ == '__main__':
    main()
