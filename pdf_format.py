"""Evidence-based PDF exam-format detection and grouping.

The original parser in :mod:`pdf_parser` is kept verbatim for the established
``12.`` + ``•``/``√`` layout.  This module adds an extensible, evidence-based
format-profile layer for other layouts:

* question numbering: ``1.``, ``1)``, ``(1)`` or ``1:``;
* option markers: check marks (``√ ✓ ✔ ☑ ✅``), cross marks (``× ✗ ✘``),
  filled/empty circles or boxes (``● ■ ◉`` / ``○ □ ☐ ◯``) and neutral bullets;
* option labels: ``A)``, ``a.``, ``(B)`` with an optional prefix/suffix mark;
* one or more clearly separated text columns.

The detector never guesses.  A profile is accepted only when every question has
at least two options, exactly one option is identified as correct, question
numbers increase strictly and the marker meaning is consistent.  Otherwise a
:class:`FormatError` with an actionable message is raised.

No network access, machine-learning service or PDF re-rendering is used.
"""
from __future__ import annotations

import re

SCALE = 2.0

# Marker families.  A symbol is never assigned a meaning from its glyph alone;
# detection checks how it is distributed across questions before assigning a
# role (see ``_assign_roles``).
CHECK_MARKS = frozenset('√✓✔☑✅')
CROSS_MARKS = frozenset('×✗✘✖')
FILLED_MARKS = frozenset('●■◉⬤')
EMPTY_MARKS = frozenset('○□☐◯◦◻▫')
NEUTRAL_MARKS = frozenset('•▪·–-*')
LEGACY_MARKS = frozenset('•√')
ALL_MARKERS = (
    CHECK_MARKS | CROSS_MARKS | FILLED_MARKS | EMPTY_MARKS | NEUTRAL_MARKS
)

QUESTION_STYLES = (
    ('dot', re.compile(r'^(\d{1,5})\.\s*(.*)$', re.S)),
    ('rparen', re.compile(r'^(\d{1,5})\)\s*(.*)$', re.S)),
    ('paren', re.compile(r'^\((\d{1,5})\)\s*(.*)$', re.S)),
    ('colon', re.compile(r'^(\d{1,5}):\s+(.*)$', re.S)),
)

_LETTER_LABEL = re.compile(r'^\(?([A-Ha-h])[\).:]\s*(.*)$', re.S)
_LETTER_ONLY = re.compile(r'^\(([A-Ha-h])\)\s*(.*)$', re.S)
_TRAILING_MARK = re.compile(r'^(.*?)\s*([%s])\s*$' % re.escape(''.join(
    sorted(CHECK_MARKS | CROSS_MARKS | FILLED_MARKS | EMPTY_MARKS | NEUTRAL_MARKS)
)), re.S)


class FormatError(Exception):
    """A layout problem that can be shown to the user as is."""

    def __init__(self, message):
        super().__init__(message)
        self.message = message


def _first(text):
    return text[:1]


def _strip(text):
    return text.strip()


def _is_prefix_marker(text):
    return bool(text) and text[0] in ALL_MARKERS


def _split_option(text):
    """Parse an option line.

    Returns ``(marker, body, kind)`` or ``None``.  ``marker`` is a single symbol
    or ``None`` when a lettered option has no visible correctness mark (such a
    question fails validation later).
    """
    stripped = _strip(text)
    if not stripped:
        return None

    # Symbol first: "✓ Baku", "● A) Baku", "☑ Baku".
    if stripped[0] in ALL_MARKERS:
        marker = stripped[0]
        rest = stripped[1:].lstrip()
        m = _LETTER_LABEL.match(rest) or _LETTER_ONLY.match(rest)
        if m:
            rest = m.group(2).strip()
        return marker, rest, 'prefix-symbol'

    # Letter label first: "A) Baku", "(B) Ganja", "C. Sumqayit".
    m = _LETTER_ONLY.match(stripped) or _LETTER_LABEL.match(stripped)
    if m:
        rest = m.group(2).strip()
        # A lettered option may carry a trailing or leading correctness mark.
        if rest and rest[0] in ALL_MARKERS:
            return rest[0], rest[1:].lstrip(), 'letter-prefix-symbol'
        tail = _TRAILING_MARK.match(rest)
        if tail and tail.group(1).strip():
            return tail.group(2), tail.group(1).strip(), 'letter-suffix-symbol'
        return None, rest, 'letter'

    # Text with only a trailing mark: "Baku ✓" (unusual without a label, but
    # some banks list option text then the mark).
    tail = _TRAILING_MARK.match(stripped)
    if tail and tail.group(1).strip():
        return tail.group(2), tail.group(1).strip(), 'suffix-symbol'
    return None


def _glue_markers(items):
    """Glue a marker drawn on a slightly different baseline to its label."""
    out = [dict(it) for it in items]
    markers = [
        i for i, it in enumerate(out)
        if it['k'] == 't' and _strip(it['text']) in ALL_MARKERS
    ]
    removed = set()
    for idx in markers:
        if idx in removed:
            continue
        m = out[idx]
        cy = (m['top'] + m['bot']) / 2
        best = None
        best_d = None
        for j, d in enumerate(out):
            if j == idx or j in removed or d['k'] != 't':
                continue
            if not (d['x0'] > m['x0'] and d['x0'] < m['x0'] + 60):
                continue
            if _is_prefix_marker(_strip(d['text'])):
                continue
            dist = abs((d['top'] + d['bot']) / 2 - cy)
            if dist < 9 and (best_d is None or dist < best_d):
                best, best_d = j, dist
        if best is not None:
            label = out[best]
            m['text'] = '%s %s' % (m['text'].strip(), label['text'])
            m['x1'] = max(m['x1'], label['x1'])
            removed.add(best)
    return [it for i, it in enumerate(out) if i not in removed]


def _question_candidates(items, style_re):
    """All lines that start with the given numbering style, with their numbers."""
    out = []
    for idx, it in enumerate(items):
        if it['k'] != 't':
            continue
        text = _strip(it['text'])
        m = style_re.match(text)
        if not m:
            continue
        out.append((idx, it, int(m.group(1)), m.group(2)))
    return out


def _accepted_starts(items, style_re, min_x_by_page):
    """Question starts that sit on a consistent left margin or column."""
    cands = _question_candidates(items, style_re)
    if not cands:
        return [], []
    # Cluster candidate x positions (tolerance 14 pt).
    clusters = []
    for cand in sorted(cands, key=lambda c: c[1]['x0']):
        x = cand[1]['x0']
        if clusters and x - clusters[-1]['x'] <= 14:
            clusters[-1]['members'].append(cand)
        else:
            clusters.append({'x': x, 'members': [cand]})
    accepted = []
    columns = []
    for cluster in clusters:
        members = cluster['members']
        # A candidate near the page's own left margin is always plausible.
        margin_ok = any(
            m[1]['x0'] <= min_x_by_page.get(m[1]['p'], 0) + 30
            for m in members
        )
        if len(members) >= 2 or margin_ok:
            # Keep all candidates; monotonic numbering is validated later with
            # an actionable error instead of silently dropping real questions.
            accepted.extend(members)
            columns.append(cluster['x'])
    columns = sorted(set(round(c, 1) for c in columns))
    return accepted, columns


def _column_bands(columns):
    bands = []
    for i, x in enumerate(columns):
        lo = x - 20
        hi = columns[i + 1] - 10 if i + 1 < len(columns) else float('inf')
        bands.append((lo, hi))
    return bands


def _order_items(items, columns):
    """Reading order: page by page, left column to right column, top to bottom."""
    if not columns:
        return sorted(items, key=lambda d: (d['p'], round(d['top']), d['x0']))
    bands = _column_bands(columns)
    by_page = {}
    for it in items:
        by_page.setdefault(it['p'], []).append(it)
    ordered = []
    for page in sorted(by_page):
        page_items = by_page[page]
        placed = set()
        for lo, hi in bands:
            band_items = [
                (i, it) for i, it in enumerate(page_items)
                if lo <= it['x0'] < hi and i not in placed
            ]
            band_items.sort(key=lambda pair: (round(pair[1]['top']), pair[1]['x0']))
            for i, it in band_items:
                placed.add(i)
                ordered.append(it)
        # Items before the first column margin (titles at x=0) belong to the
        # first column and were already included in band 0 (lo is x-20).
        leftovers = [
            it for i, it in enumerate(page_items) if i not in placed
        ]
        if leftovers:
            leftovers.sort(key=lambda d: (round(d['top']), d['x0']))
            ordered.extend(leftovers)
    return ordered


def _assign_roles(questions, ordered):
    """Decide the meaning of every marker from how it is used.

    Returns ``(markers_by_question, roles, evidence)`` where ``roles`` maps a
    marker symbol to ``'correct'`` or ``'wrong'``.
    """
    marker_counts = []
    all_symbols = set()
    for q in questions:
        counts = {}
        for opt in q['_raw_opts']:
            mk = opt['_marker']
            if mk is not None:
                counts[mk] = counts.get(mk, 0) + 1
                all_symbols.add(mk)
        marker_counts.append(counts)

    if not all_symbols:
        raise FormatError(
            'Question %d has answer options but no correct-answer mark was '
            'found.\n\nExam Trainer can recognise check marks (\u221a \u2713 '
            '\u2714 \u2611), filled circles/boxes (\u25cf \u25a0), cross '
            'marks (\u00d7 \u2717) and lettered options with a mark. If this '
            'PDF only uses colours or highlighting, it cannot be read '
            'reliably.' % questions[0]['num']
        )

    roles = {}
    if all_symbols & CHECK_MARKS:
        for sym in all_symbols:
            roles[sym] = 'correct' if sym in CHECK_MARKS else 'wrong'
        evidence = 'check mark(s) identify the correct answer'
    elif all_symbols & CROSS_MARKS:
        raise FormatError(
            'The PDF uses cross marks (\u00d7 / \u2717) to identify wrong '
            'answers, but no correct-answer marker was found.\n\nUse a check '
            'mark (\u221a / \u2713) or a filled circle/box for the correct '
            'answer, or add an explicit answer key.'
        )
    elif all_symbols & FILLED_MARKS:
        for sym in all_symbols:
            roles[sym] = 'correct' if sym in FILLED_MARKS else 'wrong'
        evidence = 'one filled circle/box per question marks the selected answer'
    elif all_symbols & EMPTY_MARKS:
        raise FormatError(
            'The PDF uses only empty circles/boxes for its options, so the '
            'correct answer cannot be identified.\n\nMark the correct option '
            'with a check mark (\u221a / \u2713) or a filled circle/box.'
        )
    else:
        raise FormatError(
            'The options use the same bullet symbol without a clear '
            'correct-answer marker.\n\nMark the correct option with a check '
            'mark (\u221a / \u2713) or a filled circle/box.'
        )

    # Validate the marker pattern on every question.  Exactly one correct
    # option is required; this is what prevents a silent wrong answer key.
    for q, counts in zip(questions, marker_counts):
        correct = sum(
            n for sym, n in counts.items() if roles.get(sym) == 'correct'
        )
        total = len(q['_raw_opts'])
        if total < 2:
            raise FormatError(
                'Question %d has %d recognised answer option(s); at least 2 '
                'are required.' % (q['num'], total)
            )
        if correct == 0:
            raise FormatError(
                'Question %d has no option marked as the correct answer.\n\n'
                'Supported correct-answer marks: \u221a \u2713 \u2714 \u2611 '
                '\u25cf \u25a0 \u25c9.' % q['num']
            )
        if correct > 1:
            raise FormatError(
                'Question %d has %d options marked as correct. The correct '
                'answers cannot be determined reliably.\n\nUse exactly one '
                'correct-answer mark per question.' % (q['num'], correct)
            )
    return roles, evidence


def detect_and_group(items):
    """Try to recognise a non-legacy exam layout.

    Returns ``(questions, profile_info)`` when a reliable format is found, or
    ``None`` when no question numbering style is present.  Raises
    :class:`FormatError` when a layout is recognised but cannot be interpreted
    with confidence.
    """
    if not items:
        return None
    text_items = [it for it in items if it['k'] == 't']
    if not text_items:
        return None

    # Page left margins (used to tell real question starts from body text).
    min_x_by_page = {}
    for it in text_items:
        p = it['p']
        if p not in min_x_by_page or it['x0'] < min_x_by_page[p]:
            min_x_by_page[p] = it['x0']

    glued = _glue_markers(items)

    best = None
    for style_name, style_re in QUESTION_STYLES:
        accepted, columns = _accepted_starts(glued, style_re, min_x_by_page)
        if not accepted:
            continue
        score = len(accepted)
        if best is None or score > best[0]:
            best = (score, style_name, style_re, accepted, columns)
    if best is None:
        return None

    _, style_name, style_re, accepted, columns = best
    # Map (page, original x0, rounded top, number) -> (num, rest) for starts.
    starts = {}
    for idx, it, num, rest in accepted:
        starts[(it['p'], round(it['top'], 2), round(it['x0'], 2), num)] = (num, rest)

    ordered = _order_items(glued, columns)
    questions = []
    cur = None
    state = None
    for it in ordered:
        key = None
        match = None
        if it['k'] == 't':
            key = (it['p'], round(it['top'], 2), round(it['x0'], 2), None)
            text = _strip(it['text'])
            match = style_re.match(text)
        is_start = False
        qnum = None
        qrest = None
        if match is not None:
            qnum = int(match.group(1))
            qrest = match.group(2)
            for k, v in starts.items():
                if (k[0], k[1], k[2], k[3]) == (
                    it['p'], round(it['top'], 2), round(it['x0'], 2), qnum
                ):
                    is_start = True
                    break
        if is_start:
            cur = {'num': qnum, 'stem': [], 'opts': [], '_raw_opts': []}
            questions.append(cur)
            state = 'stem'
            if qrest.strip():
                rest_item = dict(it, text=qrest.strip())
                cur['stem'].append(rest_item)
            continue
        if cur is None:
            continue
        if it['k'] == 't':
            opt = _split_option(it['text'])
        else:
            opt = None
        if opt is not None:
            marker, body, kind = opt
            body_item = dict(it, text=body, opt=True) if it['k'] == 't' else it
            state = 'options'
            cur['opts'].append({'correct': False, 'items': [body_item]})
            cur['_raw_opts'].append(
                {'_marker': marker, '_kind': kind, '_body_item': body_item}
            )
        elif state == 'options' and cur['opts']:
            cur['opts'][-1]['items'].append(it)
        else:
            cur['stem'].append(it)

    if not questions:
        return None
    nums = [q['num'] for q in questions]
    if any(b <= a for a, b in zip(nums, nums[1:])):
        raise FormatError(
            'Question numbers do not increase consistently (%s). The exam '
            'layout cannot be read reliably.' % ', '.join(map(str, nums))
        )

    roles, evidence = _assign_roles(questions, ordered)
    for q in questions:
        raw = q.pop('_raw_opts')
        for opt, raw_opt in zip(q['opts'], raw):
            marker = raw_opt['_marker']
            opt['correct'] = roles.get(marker) == 'correct'
    info = {
        'profile': 'symbol-or-letter',
        'numbering': style_name,
        'columns': len(columns),
        'evidence': evidence,
    }
    return questions, info


SUPPORT_HINT = (
    'Supported layouts: numbered questions ("12.", "12)", "(12)" or "12:") '
    'and answer options with a clear marker (\u221a/\u2713 = correct, '
    '\u25cf/\u25a0 = filled/selected, \u25cb/\u25a1/\u2022 = not selected), '
    'or lettered options (A), B), ...) that carry a correctness mark.'
)


def legacy_no_correct_error():
    return FormatError(
        'This PDF uses the legacy bullet (\u2022) options but has no check '
        'mark (\u221a) for the correct answer.\n\nExam Trainer will not import '
        'it with an empty answer key. Add a \u221a marker to the correct option, '
        'or use a supported marker layout.'
    )


def recognition_error():
    return FormatError(
        'No questions were found in a recognised layout.\n\n' + SUPPORT_HINT +
        '\n\nIf the PDF uses coloured highlights, images or drawn shapes for '
        'its answers, it cannot be read reliably. Convert the PDF to text '
        'markers and try again.'
    )
