"""Generate the M8 Library / Revision / Bookmarks / History reference fixture.

Usage (from the repository root):
    python3 flutter/tool/m8/make_m8_reference.py

The script uses the unmodified Python services and UI class constants with a temporary
database. Pillow and Tk are stubbed because only text/SQL helpers are executed.
"""
import json
import sys
import tempfile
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

import exam_engine  # noqa: E402
import export  # noqa: E402
import revision  # noqa: E402
from database import Database  # noqa: E402
from ui.history_screen import HistoryScreen  # noqa: E402
from ui.library_screen import _size_text  # noqa: E402
from ui.revision_screen import (  # noqa: E402
    BookmarksScreen,
    QuestionListScreen,
    RevisionScreen,
)

OUT = ROOT / 'flutter' / 'test' / 'fixtures' / 'm8' / 'm8_reference.json'


def flags(r):
    return (
        ('★' if r['favorite'] else '')
        + ('🔥' if r['difficult'] else '')
        + ('⚑' if r['marked'] else '')
        + ('✘' if r['in_mistakes'] else '')
        + ('?' if r['in_skipped'] else '')
    )


def note_preview(r):
    return (r['note'] or '').replace('\n', ' ')[:60]


def main():
    tmp = Path(tempfile.mkdtemp())
    db = Database(tmp / 't.db', tmp / 'backups')

    alpha = db.add_pdf(str(tmp / 'alpha.pdf'), 'Alpha', 'shaA', 1572864, 1.0, 40)
    cid = db.add_category('Maths')
    beta = db.add_pdf(
        str(tmp / 'beta.pdf'), 'Beta', 'shaB', 2048, 1.0, 12, category_id=cid
    )
    gamma = db.add_pdf(str(tmp / 'gamma.pdf'), 'Gamma', 'shaC', 500, 1.0, 5)
    db.remove_pdf(gamma)

    # qstate for Alpha and Beta
    db.set_q_field(alpha, 'fp1', 1, 'in_mistakes', True)
    db.set_q_field(alpha, 'fp1', 1, 'favorite', True)
    db.set_q_field(alpha, 'fp1', 1, 'note', 'First note\nwith two lines and a very long tail that gets cut at sixty characters')
    db.set_q_field(alpha, 'fp2', 2, 'in_skipped', True)
    db.set_q_field(alpha, 'fp2', 2, 'marked', True)
    db.set_q_field(alpha, 'fp2', 2, 'difficult', True)
    db.set_q_field(alpha, 'fp3', 3, 'in_mistakes', True)
    db.set_q_field(alpha, 'fp3', 3, 'favorite', True)
    db.set_q_field(beta, 'fp9', 9, 'favorite', True)
    db.set_q_field(beta, 'fp9', 9, 'note', 'beta note')
    with db.lock, db.conn:
        db.conn.execute(
            "UPDATE qstate SET times_wrong=4, times_correct=1 WHERE pdf_id=? AND fp='fp3'",
            (alpha,),
        )
        db.conn.execute(
            "UPDATE qstate SET times_wrong=1, times_correct=2 WHERE pdf_id=? AND fp='fp1'",
            (alpha,),
        )
        db.conn.execute(
            "UPDATE qstate SET times_wrong=1, times_correct=0 WHERE pdf_id=? AND fp='fp2'",
            (alpha,),
        )

    rev_where = ' OR '.join(
        revision.SOURCES[s]['where'] for s in ['mistakes', 'skipped']
    )
    rev_rows = db.list_q(
        alpha,
        rev_where,
        order='q.times_wrong DESC, p.name COLLATE NOCASE, q.qnum',
    )
    rev_rows_plain = db.list_q(alpha, rev_where, order='p.name COLLATE NOCASE, q.qnum')
    all_rev_where = ' OR '.join(
        revision.SOURCES[s]['where'] for s in RevisionScreen.SOURCES
    )
    all_rev_rows = db.list_q(None, all_rev_where, order='p.name COLLATE NOCASE, q.qnum')
    bk_where = ' OR '.join(
        revision.SOURCES[s]['where'] for s in BookmarksScreen.SOURCES
    )
    bk_rows = db.list_q(alpha, bk_where, order='p.name COLLATE NOCASE, q.qnum')
    bk_all_rows = db.list_q(None, bk_where, order='p.name COLLATE NOCASE, q.qnum')

    def row_data(rows):
        return [
            {
                'pdf_name': r['pdf_name'],
                'qnum': r['qnum'],
                'flags': flags(r),
                'times_wrong': r['times_wrong'],
                'times_correct': r['times_correct'],
                'note_preview': note_preview(r),
            }
            for r in rows
        ]

    counts = revision.counts_by_pdf(db)
    pdf_texts = {
        p['name']: QuestionListScreen._pdf_text(p, counts.get(p['id']))
        for p in db.list_pdfs()
    }

    # History records: fixed timestamps, one revision record, one second PDF.
    exams = [
        dict(
            pdf_id=alpha,
            pdf_name='Alpha',
            mode='standard',
            kind='exam',
            source='pool',
            started_at='2026-12-24T10:00:00',
            finished_at='2026-12-24T10:02:05',
            n_questions=10,
            correct=8,
            wrong=1,
            unanswered=1,
            score=80.0,
            duration=125.0,
            config='{}',
        ),
        dict(
            pdf_id=beta,
            pdf_name='Beta',
            mode='survival',
            kind='revision',
            source='mistakes',
            started_at='2026-12-23T09:00:00',
            finished_at='2026-12-23T09:04:30',
            n_questions=4,
            correct=3,
            wrong=1,
            unanswered=0,
            score=75.4,
            duration=270.0,
            config='{}',
        ),
    ]
    for e in exams:
        db.save_exam(e, [])
    exam_rows = db.list_exams()
    history_rows = [
        [
            str(e['finished_at']).replace('T', ' ')[:16],
            e['pdf_name'],
            exam_engine.mode_label(e['mode'])
            + (' ↻' if e['kind'] == 'revision' else ''),
            e['n_questions'],
            e['correct'],
            e['wrong'],
            e['unanswered'],
            f'{e["score"]:.0f}%',
            export.fmt_clock(e['duration'] or 0),
        ]
        for e in exam_rows
    ]
    csv_path = tmp / 'history.csv'
    export.export_history_csv(csv_path, exam_rows)
    csv_text = csv_path.read_bytes().decode('utf-8-sig')

    data = {
        'revision': {
            'title': RevisionScreen.TITLE,
            'sub': RevisionScreen.SUB,
            'sources': RevisionScreen.SOURCES,
            'defaults': RevisionScreen.DEFAULT,
            'revision': RevisionScreen.REVISION,
            'empty': list(RevisionScreen.EMPTY),
            'labels': {
                k: revision.SOURCES[k]['label'] for k in RevisionScreen.SOURCES
            },
            'rows_most_missed': row_data(rev_rows),
            'rows_plain': row_data(rev_rows_plain),
            'rows_all_pdfs': row_data(all_rev_rows),
            'clear_button': 'Remove selected from mistake lists',
            'clear_confirm': (
                'Take 2 question(s) off the mistake and unanswered lists?\n'
                'Their statistics stay.'
            ),
            'select_first': 'Select one or more questions first.',
            'choose_pdf': (
                'Please choose one PDF first - an exam uses the questions of a '
                'single PDF.'
            ),
        },
        'bookmarks': {
            'title': BookmarksScreen.TITLE,
            'sub': BookmarksScreen.SUB,
            'sources': BookmarksScreen.SOURCES,
            'defaults': BookmarksScreen.DEFAULT,
            'revision': BookmarksScreen.REVISION,
            'empty': list(BookmarksScreen.EMPTY),
            'labels': {
                k: revision.SOURCES[k]['label'] for k in BookmarksScreen.SOURCES
            },
            'rows_alpha': row_data(bk_rows),
            'rows_all_pdfs': row_data(bk_all_rows),
            'unbookmark_button': 'Remove bookmarks of selected',
            'unbookmark_confirm': (
                'Remove the favourite / difficult flags of 2 question(s)?\n'
                'Notes are kept.'
            ),
        },
        'pdf_texts': pdf_texts,
        'counts_by_pdf': {
            db.get_pdf(pid)['name']: {
                k: counts.get(pid, {}).get(k, 0)
                for k in RevisionScreen.SOURCES
            }
            for pid in (alpha, beta)
        },
        'library': {
            'title': 'PDF Library',
            'subtitle': (
                'Your question files. Removing a PDF here never deletes the '
                'file itself.'
            ),
            'all_categories': 'All categories',
            'uncategorised': 'Uncategorised',
            'empty_title': 'Your library is empty',
            'empty_message': 'Add one or more PDF files with exam questions.',
            'empty_add': '＋  Add PDF(s)…',
            'nothing_title': 'Nothing matches',
            'nothing_message': 'Try another category or search text.',
            'recent_title': 'Recently opened',
            'status': {
                'ok': '✔ file OK',
                'missing': '✘ file not found',
                'modified': '⚠ changed on disk - re-checked when opened',
            },
            'size_cases': {
                '0': _size_text(0),
                '500': _size_text(500),
                '1024': _size_text(1024),
                '2047': _size_text(2047),
                '2048': _size_text(2048),
                '1572864': _size_text(1572864),
            },
            'remove_title': 'Remove from library',
            'remove_message': (
                'Remove "Alpha" from the library?\n\n'
                'The PDF file is NOT deleted. Your history, notes and '
                'statistics are kept and come back if you add the file again.'
            ),
            'reread_done': 'Done - 40 questions found.',
            'locate_found': 'The file was found again.',
            'export_write': 'The file could not be written:\n',
            'exported_questions': 'Exported 40 questions to bank.json',
            'list_rows': [
                {
                    'name': p['name'],
                    'category': p['category'],
                    'q_count': p['q_count'],
                    'size_text': _size_text(p['size']),
                }
                for p in db.list_pdfs()
            ],
        },
        'history': {
            'title': 'Exam history',
            'sub': 'Every finished exam. Open one to review your answers.',
            'empty_title': 'No exams yet',
            'empty_message': 'Finished exams are saved here automatically.',
            'empty_action': 'Start an exam',
            'headers': [
                'Date',
                'PDF',
                'Mode',
                'Questions',
                'Correct',
                'Wrong',
                'Unanswered',
                'Score',
                'Time',
            ],
            'rows': history_rows,
            'rows_alpha_only': [
                r for r in history_rows if r[1] == 'Alpha'
            ],
            'pdf_names_including_removed': [
                p['name'] for p in db.list_pdfs(include_removed=True)
            ],
            'select_first': 'Select an exam first.',
            'pdf_gone': (
                'The PDF of this exam is not in the library any more, so its '
                'questions cannot be shown. Add the file again to review it.'
            ),
            'questions_gone': (
                'None of the questions of this exam exist in the PDF any more.'
            ),
            'delete_title': 'Delete exam',
            'delete_message': (
                'Delete this exam from the history?\n\nStatistics are calculated '
                'from the history, so they will change. Mistake lists and notes '
                'are not affected.'
            ),
            'export_title': 'Export exam history',
            'export_type': 'CSV (Excel)',
            'exported': 'Exported 2 exams to history.csv',
            'csv': csv_text,
        },
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(data, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
    db.close()
    print(f'wrote {OUT}')


if __name__ == '__main__':
    main()
