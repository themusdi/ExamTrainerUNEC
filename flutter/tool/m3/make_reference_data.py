"""Generates the M3 compatibility fixtures from the unmodified Python reference.

Run with the project virtualenv from the repository root:

    .venv/bin/python flutter/tool/m3/make_reference_data.py

Outputs:
  flutter/test/fixtures/db/legacy_v1.db          populated v1 database (Python)
  flutter/test/fixtures/db/legacy_v1_expected.json
  flutter/test/fixtures/db/legacy_unversioned.db  same data, user_version=0
  flutter/test/fixtures/settings/legacy_v1.json  legacy v1 settings file
  flutter/test/fixtures/export/history.csv       Python CSV reference
  flutter/test/fixtures/export/stats.csv         Python CSV reference (fixed day)
  flutter/test/fixtures/export/stats_expected.json
  flutter/test/fixtures/export/bank.json         Python JSON bank reference (fixed time)
  flutter/test/fixtures/export/session_results.json / results_text.txt
"""
import json
import os
import shutil
import sqlite3
import sys
import tempfile
from datetime import date as real_date, datetime as real_datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / 'tests'))

import database as database_module  # noqa: E402
import exam_engine  # noqa: E402
import exam_stats  # noqa: E402
import export  # noqa: E402
import pdf_parser  # noqa: E402
from database import Database  # noqa: E402
from exam_engine import ExamConfig, Session  # noqa: E402
from question_bank import Bank  # noqa: E402

FIXTURES = ROOT / 'flutter' / 'test' / 'fixtures'
DB_DIR = FIXTURES / 'db'
EXPORT_DIR = FIXTURES / 'export'
SETTINGS_DIR = FIXTURES / 'settings'
SAMPLE_PDF = FIXTURES / 'pdf' / 'sample_40.pdf'
FIXED_DAY = real_date(2026, 12, 24)
FIXED_NOW = real_datetime(2026, 12, 24, 12, 0, 0)


class FakeDate(real_date):
    @classmethod
    def today(cls):
        return cls(FIXED_DAY.year, FIXED_DAY.month, FIXED_DAY.day)


class FakeDateTime(real_datetime):
    @classmethod
    def now(cls, tz=None):
        return cls(FIXED_NOW.year, FIXED_NOW.month, FIXED_NOW.day,
                   FIXED_NOW.hour, FIXED_NOW.minute, FIXED_NOW.second)


def dump_database(path):
    conn = sqlite3.connect(str(path))
    conn.row_factory = sqlite3.Row
    schema = [dict(r) for r in conn.execute(
        "SELECT type, name, tbl_name, sql FROM sqlite_master "
        "WHERE sql IS NOT NULL ORDER BY type, name")]
    tables = {}
    queries = {
        'settings': 'SELECT * FROM settings ORDER BY key',
        'categories': 'SELECT * FROM categories ORDER BY id',
        'pdfs': 'SELECT * FROM pdfs ORDER BY id',
        'qstate': 'SELECT * FROM qstate ORDER BY id',
        'exams': 'SELECT * FROM exams ORDER BY id',
        'exam_answers': 'SELECT * FROM exam_answers ORDER BY exam_id, pos',
        'session_state': 'SELECT * FROM session_state ORDER BY id',
    }
    for name, sql in queries.items():
        tables[name] = [dict(r) for r in conn.execute(sql)]
    data = {
        'user_version': conn.execute('PRAGMA user_version').fetchone()[0],
        'schema': schema,
        'tables': tables,
    }
    conn.close()
    return data


def main():
    DB_DIR.mkdir(parents=True, exist_ok=True)
    EXPORT_DIR.mkdir(parents=True, exist_ok=True)
    SETTINGS_DIR.mkdir(parents=True, exist_ok=True)
    tmp = Path(tempfile.mkdtemp())
    db_path = tmp / 'legacy.db'
    backups = tmp / 'backups'

    # The fixture generator intentionally writes deterministic timestamps for
    # rows created through the Database API.
    import contextlib

    @contextlib.contextmanager
    def frozen_now(ts):
        old = database_module.now
        database_module.now = lambda: ts
        try:
            yield
        finally:
            database_module.now = old

    db = Database(db_path, backups)
    try:
        with frozen_now('2026-12-01T09:00:00'):
            db.set_setting('theme', 'dark')
            db.set_setting('font_size', 14)
            db.set_setting('fullscreen_exams', True)
            db.set_setting('confirm_finish', False)
            db.set_setting('default_mode', 'practice')
            db.set_setting('default_count', 25)
            db.set_setting('default_shuffle', True)
            db.set_setting('autosave_sessions', False)
            db.set_setting('seen_help', True)
            db.set_setting('last_pdf_id', 1)
            db.set_setting('last_range', '1,5-10')
            db.set_setting('legacy_imported', False)
            db.set_setting('custom_flag', {'keep': [1, 2], 'unicode': 'café'})
            # An invalid JSON value written by an older/broken version: the
            # Python reader ignores it but leaves the row intact.
            db.execute("INSERT INTO settings(key,value) VALUES('broken', 'not json')")

            math_id = db.add_category('Math')
            physics_id = db.add_category('Physics')
            db.add_category('math')  # case-insensitive duplicate -> same id

            sha = pdf_parser.file_sha256(str(SAMPLE_PDF))
            size = os.path.getsize(SAMPLE_PDF)
            mtime = os.path.getmtime(SAMPLE_PDF)
            pdf1 = db.add_pdf('/home/user/exams/algebra.pdf', 'Algebra', sha, size,
                              mtime, 40, math_id)
            pdf2 = db.add_pdf('/home/user/exams/old.pdf', 'Old Physics', 'b' * 64,
                              1000, 1700000000.0, 12, physics_id)
            pdf3 = db.add_pdf('/home/user/exams/notes.pdf', 'Geometry notes', 'c' * 64,
                              2000, 1700000100.0, 8, None)
            assert (pdf1, pdf2, pdf3) == (1, 2, 3)
            db.update_pdf(pdf1, last_opened='2026-12-20T18:30:00')
            db.update_pdf(pdf3, last_opened='2026-12-23T08:00:00')
            db.remove_pdf(pdf2)

            questions = pdf_parser.load_questions(str(SAMPLE_PDF), sha, str(tmp))
            fps = {}
            for q in questions:
                fps.setdefault(q['num'], pdf_parser.fingerprint(q))

            results = [
                dict(num=1, fp=fps[1], status='correct', flagged=True),
                dict(num=2, fp=fps[2], status='wrong', flagged=False),
                dict(num=3, fp=fps[3], status='skipped', flagged=True),
                dict(num=4, fp=fps[4], status='correct', flagged=False),
                dict(num=5, fp=fps[5], status='wrong', flagged=False),
            ]
            db.record_results(pdf1, False, results)
            db.set_q_field(pdf1, fps[1], 1, 'favorite', True)
            db.set_q_field(pdf1, fps[1], 1, 'note', '  first note  ')
            db.set_q_field(pdf1, fps[2], 2, 'difficult', True)
            db.set_q_field(pdf1, fps[3], 3, 'note', 'with picture?')
            db.set_q_field(pdf1, fps[4], 4, 'marked', True)
            # A stale row: disappear from the current bank, data kept hidden.
            db.set_q_field(pdf1, 'deadbeefdeadbeef', 99, 'note', 'old question')
            db.reconcile_questions(pdf1, {n: fps[n] for n in fps})

        exam1 = dict(pdf_id=pdf1, pdf_name='Algebra', mode='timed', kind='exam',
                     source='pool', started_at='2026-12-20T18:00:00',
                     finished_at='2026-12-20T18:12:34', n_questions=10, correct=7,
                     wrong=2, unanswered=1, score=70.0, duration=754.4,
                     config=json.dumps({'pdf_id': pdf1, 'mode': 'timed', 'count': 10,
                                        'shuffle_options': False, 'time_limit_min': 20,
                                        'lives': 1, 'revision': False, 'source': 'pool',
                                        'source_label': ''}))
        answers1 = [
            dict(pos=i, qnum=i + 1, fp=fps[i + 1], chosen=i % 4,
                 correct=(i < 7), flagged=(i == 1), opt_order=[0, 1, 2, 3])
            for i in range(10)
        ]
        db.save_exam(exam1, answers1)
        exam2 = dict(pdf_id=pdf1, pdf_name='Algebra', mode='practice', kind='revision',
                     source='mistakes', started_at='2026-12-23T10:00:00',
                     finished_at='2026-12-23T10:02:03', n_questions=6, correct=5,
                     wrong=1, unanswered=0, score=83.33, duration=123.4,
                     config=json.dumps({'pdf_id': pdf1, 'mode': 'practice', 'count': 6,
                                        'shuffle_options': True, 'time_limit_min': None,
                                        'lives': 1, 'revision': True, 'source': 'mistakes',
                                        'source_label': 'Active mistakes'}))
        db.save_exam(exam2, [
            dict(pos=i, qnum=i + 1, fp=fps[i + 1], chosen=(i + 1) % 4,
                 correct=(i != 4), flagged=False, opt_order=[2, 0, 3, 1])
            for i in range(6)
        ])
        exam3 = dict(pdf_id=pdf3, pdf_name='Geometry notes', mode='sequential',
                     kind='exam', source='pool', started_at='2026-11-20T09:00:00',
                     finished_at='2026-11-20T09:05:00', n_questions=8, correct=4,
                     wrong=3, unanswered=1, score=50.0, duration=300.0,
                     config=json.dumps({'pdf_id': pdf3, 'mode': 'sequential', 'count': 8}))
        db.save_exam(exam3, [
            dict(pos=i, qnum=i + 1, fp='c%015d' % i, chosen=None, correct=(i < 4),
                 flagged=False, opt_order=[0, 1, 2, 3])
            for i in range(8)
        ])
        exam4 = dict(pdf_id=pdf2, pdf_name='Old Physics', mode='standard',
                     kind='exam', source='pool', started_at='2026-12-24T11:00:00',
                     finished_at='2026-12-24T11:10:00', n_questions=4, correct=2,
                     wrong=2, unanswered=0, score=50.0, duration=600.0,
                     config=json.dumps({'pdf_id': pdf2, 'mode': 'standard', 'count': 4}))
        db.save_exam(exam4, [
            dict(pos=i, qnum=i + 1, fp='b%015d' % i, chosen=i % 2,
                 correct=(i % 2 == 0), flagged=(i == 3), opt_order=[1, 0, 3, 2])
            for i in range(4)
        ])
        # One side table value that is unknown to the current code must survive.
        db.execute("INSERT INTO categories(name) VALUES('Legacy category')")
        with frozen_now('2026-12-23T22:00:00'):
            db.save_state({
                'pdf_id': pdf1,
                'config': {'pdf_id': pdf1, 'mode': 'standard', 'pool': [1, 2, 3],
                           'count': 3, 'shuffle_options': False,
                           'time_limit_min': None, 'lives': 1, 'revision': False,
                           'source': 'pool', 'source_label': ''},
                'ids': [1, 2, 3], 'order': [[0, 1, 2, 3]] * 3,
                'ans': [1, None, 0], 'flags': [0], 'remaining': [],
                'elapsed': 42.5, 'started_at': '2026-12-23T21:58:00', 'cur': 2,
            })

        backup_file = db.backup('fixture')
    finally:
        db.close()

    v1_path = DB_DIR / 'legacy_v1.db'
    shutil.copy(backup_file, v1_path)
    expected = dump_database(v1_path)
    (DB_DIR / 'legacy_v1_expected.json').write_text(
        json.dumps(expected, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')

    unversioned_path = DB_DIR / 'legacy_unversioned.db'
    conn = sqlite3.connect(str(unversioned_path))
    src = sqlite3.connect(str(v1_path))
    src.backup(conn)
    src.close()
    conn.execute('PRAGMA user_version=0')
    conn.commit()
    conn.close()

    # Legacy v1 settings file (~/.exam_trainer.json).
    (SETTINGS_DIR / 'legacy_v1.json').write_text(json.dumps({
        'dark': True, 'count': 25, 'shuffle': True, 'range': '1,5-10',
        'seen_help': False, 'practice': True, 'file': '/tmp/Legacy exam.pdf',
        'unknown_key': {'kept': True},
    }, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')

    # Exports from the same legacy database and the unmodified Python code.
    db = Database(v1_path, tmp / 'export_backups')
    try:
        rows = db.list_exams()
        export.export_history_csv(str(EXPORT_DIR / 'history.csv'), rows)

        old_date, old_export_dt = exam_stats.date, export.datetime
        exam_stats.date = FakeDate
        export.datetime = FakeDateTime
        try:
            overall = exam_stats.overview(db)
            last7 = exam_stats.overview(db, days=7)
            last30 = exam_stats.overview(db, days=30)
            per_pdf = exam_stats.per_pdf(db)
            daily = exam_stats.daily(db, 30)
            export.export_stats_csv(str(EXPORT_DIR / 'stats.csv'), overall, last7,
                                    last30, per_pdf, daily)
            (EXPORT_DIR / 'stats_expected.json').write_text(json.dumps({
                'today': FIXED_DAY.isoformat(),
                'overview': overall, 'last7': last7, 'last30': last30,
                'per_pdf': per_pdf, 'daily': daily,
                'recent': [dict(r) for r in exam_stats.recent_exams(db, limit=20)],
                'history': [dict(r) for r in rows],
            }, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')

            sha = pdf_parser.file_sha256(str(SAMPLE_PDF))
            questions = pdf_parser.load_questions(str(SAMPLE_PDF), sha, str(tmp))
            bank = Bank(str(SAMPLE_PDF), questions, pdf_id=1, name='Algebra')
            try:
                export.export_bank_json(str(EXPORT_DIR / 'bank.json'), bank,
                                        'Sample', db.qstates(1))
            finally:
                bank.close()
        finally:
            exam_stats.date = old_date
            export.datetime = old_export_dt

        # Sequential session reference (deterministic; no shuffle).
        questions = pdf_parser.load_questions(
            str(SAMPLE_PDF), pdf_parser.file_sha256(str(SAMPLE_PDF)), str(tmp))
        bank = Bank(str(SAMPLE_PDF), questions, pdf_id=1, name='Algebra')
        try:
            cfg = ExamConfig(pdf_id=1, mode='sequential', pool=list(range(1, 15)),
                             count=14)
            s = Session.create(bank, cfg)
            for i in range(14):
                s.answer(i, i % 3)
            s.flags.add(3)
            s.finalize()
            old_engine_dt = exam_engine.datetime
            exam_engine.datetime = FakeDateTime
            try:
                record = s.exam_record('Algebra')
            finally:
                exam_engine.datetime = old_engine_dt
            session_data = {
                'config': cfg.to_dict(),
                'ids': s.ids, 'order': s.order, 'ans': s.ans,
                'flags': sorted(s.flags), 'summary': s.summary(),
                'results': s.results(), 'answer_records': s.answer_records(),
                'exam_record': record,
                'results_text': export.results_text(s, 'Sample'),
                'numbers_text': export.numbers_text([5, 2, 9]),
                'wrong_ids': s.wrong_ids(),
            }
            (EXPORT_DIR / 'session_results.json').write_text(
                json.dumps(session_data, ensure_ascii=False, indent=1) + '\n',
                encoding='utf-8')
            (EXPORT_DIR / 'results_text.txt').write_text(
                session_data['results_text'], encoding='utf-8')
        finally:
            bank.close()
    finally:
        db.close()

    print('legacy_v1.db', v1_path.stat().st_size)
    print('legacy_unversioned.db', unversioned_path.stat().st_size)
    print('expected tables', {k: len(v) for k, v in expected['tables'].items()})
    for name in ('history.csv', 'stats.csv', 'bank.json', 'session_results.json'):
        print(name, (EXPORT_DIR / name).stat().st_size)


if __name__ == '__main__':
    main()
