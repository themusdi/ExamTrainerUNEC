import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:exam_trainer/core/python_json.dart';
import 'package:exam_trainer/core/result.dart';
import 'package:exam_trainer/data/database.dart';
import 'package:exam_trainer/data/models/db_models.dart';
import 'package:exam_trainer/data/models/exam_models.dart';
import 'package:exam_trainer/data/repositories.dart';
import 'package:exam_trainer/pdf/pdf_loader.dart';
import 'package:exam_trainer/pdf/question_bank.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite;

import '../m3_test_utils.dart';

Future<List<Map<String, Object?>>> dumpTables(AppDatabase db) async {
  final queries = {
    'settings': 'SELECT * FROM settings ORDER BY key',
    'categories': 'SELECT * FROM categories ORDER BY id',
    'pdfs': 'SELECT * FROM pdfs ORDER BY id',
    'qstate': 'SELECT * FROM qstate ORDER BY id',
    'exams': 'SELECT * FROM exams ORDER BY id',
    'exam_answers': 'SELECT * FROM exam_answers ORDER BY exam_id, pos',
    'session_state': 'SELECT * FROM session_state ORDER BY id',
  };
  final out = <String, Object?>{};
  for (final entry in queries.entries) {
    out[entry.key] = await db.query(entry.value);
  }
  return [out];
}

void main() {
  late M3Env env;
  setUp(() => env = M3Env.create('m3_db_'));
  tearDown(() => env.dispose());

  group('schema and Python compatibility', () {
    test('fresh database schema is identical to the Python fixture', () async {
      final expected = readJson('test/fixtures/db/legacy_v1_expected.json');
      final db = await env.openFresh();
      addTearDown(db.close);
      final schema = await db.query(
        'SELECT type, name, tbl_name, sql FROM sqlite_master '
        'WHERE sql IS NOT NULL ORDER BY type, name',
      );
      expect(schema, expected['schema']);
      expect(await db.userVersion(), 1);
      expect(db.schemaVersion, latestSchemaVersion);
    });

    test(
      'opening the legacy v1 fixture preserves every row and schema row',
      () async {
        final expected = readJson('test/fixtures/db/legacy_v1_expected.json');
        final db = await env.openFixture('legacy_v1.db');
        addTearDown(db.close);
        expect(await db.userVersion(), 1);
        final schema = await db.query(
          'SELECT type, name, tbl_name, sql FROM sqlite_master '
          'WHERE sql IS NOT NULL ORDER BY type, name',
        );
        expect(schema, expected['schema']);
        final tables = (await dumpTables(db)).first;
        expect(tables.keys.toSet(), (expected['tables']! as Map).keys.toSet());
        for (final entry in (expected['tables']! as Map).entries) {
          expect(tables[entry.key], entry.value, reason: 'Table ${entry.key}');
        }
        // Unknown and broken legacy settings rows are not deleted.
        final raw = await db.query(
          "SELECT key, value FROM settings WHERE key IN ('custom_flag', 'broken') "
          'ORDER BY key',
        );
        expect(raw, [
          {'key': 'broken', 'value': 'not json'},
          {
            'key': 'custom_flag',
            'value': '{"keep": [1, 2], "unicode": "caf\\u00e9"}',
          },
        ]);
      },
    );

    test(
      'reading all legacy rows through the DAOs gives the expected values',
      () async {
        final db = await env.openFixture('legacy_v1.db');
        addTearDown(db.close);
        final pdfs = await db.pdfDao.listPdfs();
        expect(pdfs.map((e) => e.name).toList(), ['Algebra', 'Geometry notes']);
        expect(pdfs.first.category, 'Math');
        expect((await db.pdfDao.listPdfs(includeRemoved: true)).length, 3);
        expect((await db.pdfDao.recentPdfs()).map((e) => e.id), [3, 1]);
        expect((await db.pdfDao.listPdfs(search: 'geo')).single.id, 3);
        expect((await db.pdfDao.listPdfs(categoryId: 0)).single.id, 3);
        expect((await db.categoriesDao.listCategories()).map((e) => e.name), [
          'Legacy category',
          'Math',
          'Physics',
        ]);
        expect((await db.categoriesDao.listCategories()).first.count, 0);
        final categories = await db.categoriesDao.listCategories();
        expect(categories[1].count, 1); // Math -> Algebra

        final all = await db.settingsDao.allSettings();
        expect(all['theme'], 'dark');
        expect(all['custom_flag'], {
          'keep': [1, 2],
          'unicode': 'café',
        });
        expect(all.containsKey('broken'), isFalse);
        expect(await db.settingsDao.getSetting('broken', defaultValue: 7), 7);

        final qstates = await db.qStateDao.qstates(1);
        expect(qstates.keys.toList(), [1, 2, 3, 4, 5]);
        expect(qstates[1]!.favorite, 1);
        expect(qstates[1]!.note, 'first note');
        expect(qstates[2]!.inMistakes, 1);
        expect(qstates[3]!.inSkipped, 1);
        expect(qstates[3]!.marked, 1);
        expect(
          await db.qStateDao.getQ(1, 'deadbeefdeadbeef'),
          isA<QStateRow>(),
        );
        expect((await db.qStateDao.getQ(1, 'deadbeefdeadbeef'))!.stale, 1);
        final listed = await db.qStateDao.listQ(pdfId: 1);
        expect(listed.length, 5);
        expect(listed.every((r) => r.pdfName == 'Algebra'), isTrue);

        final exams = await db.examsDao.listExams();
        expect(exams.map((e) => e.id).toList(), [4, 2, 1, 3]);
        expect(
          await db.examsDao.listExams(limit: 2).then((l) => l.map((e) => e.id)),
          [4, 2],
        );
        expect(
          await db.examsDao
              .listExams(since: '2026-12-21')
              .then((l) => l.length),
          2,
        );
        expect(await db.examsDao.getExam(2).then((e) => e!.kind), 'revision');
        expect(await db.examsDao.getExam(99), isNull);
        final answers = await db.examsDao.examAnswers(1);
        expect(answers.length, 10);
        expect(answers[1].chosen, 1);
        expect(answers[1].flagged, 1);
        expect(answers[1].optOrder, '[0, 1, 2, 3]');

        final state = await db.snapshotDao.loadState();
        expect(state, isA<Map<Object?, Object?>>());
        final map = state! as Map<Object?, Object?>;
        expect(map['cur'], 2);
        expect(map['ids'], [1, 2, 3]);
      },
    );

    test(
      'unversioned legacy database opens without data loss and is versioned',
      () async {
        final expected = readJson('test/fixtures/db/legacy_v1_expected.json');
        final db = await env.openFixture('legacy_unversioned.db');
        addTearDown(db.close);
        expect(await db.userVersion(), 1);
        final tables = (await dumpTables(db)).first;
        for (final entry in (expected['tables']! as Map).entries) {
          expect(tables[entry.key], entry.value, reason: 'Table ${entry.key}');
        }
      },
    );

    test(
      'a newer database is rejected with the exact Python message',
      () async {
        final file = env.copyDbFixture('legacy_v1.db', targetName: 'newer.db');
        final raw = sqlite.sqlite3.open(file.path);
        raw.execute('PRAGMA user_version = 2');
        raw.close();
        await expectLater(
          AppDatabase.open(
            file,
            Directory(env.backupsDir),
            cutoverBackup: false,
          ),
          throwsA(
            isA<DatabaseError>().having(
              (e) => e.message,
              'message',
              'This data was written by a newer version of Exam Trainer. '
                  'Please update the program.',
            ),
          ),
        );
        // The file stays at version 2.
        final check = sqlite.sqlite3.open(file.path);
        expect(check.select('PRAGMA user_version').first.values.first, 2);
        check.close();
      },
    );

    test(
      'Dart opens, modifies and writes a database that Python can read',
      () async {
        final db = await env.openFixture('legacy_v1.db');
        await db.settingsDao.setSetting('dart_written', {
          'ok': true,
          'u': 'café',
        });
        await db.categoriesDao.addCategory('DartCat');
        await db.pdfDao.addPdf(
          path: '/tmp/dart.pdf',
          name: 'Dart PDF',
          sha256: 'd' * 64,
          size: 42,
          mtime: 123.5,
          qCount: 3,
          categoryId: 1,
        );
        final backup = await db.backup(tag: 'dartcheck');
        await db.close();

        final python = pythonPath();
        if (python == null) {
          markTestSkipped('Python virtualenv not available');
          return;
        }
        const script = r'''
import json, sqlite3, sys
db = sqlite3.connect(sys.argv[1])
db.row_factory = sqlite3.Row
raw = db.execute("SELECT value FROM settings WHERE key='dart_written'").fetchone()[0]
assert raw == '{"ok": true, "u": "caf\\u00e9"}', raw
assert json.loads(raw)["u"] == "caf\u00e9"
assert db.execute("SELECT name FROM categories WHERE name='DartCat'").fetchone()[0] == 'DartCat'
assert db.execute("PRAGMA user_version").fetchone()[0] == 1
assert db.execute("SELECT COUNT(*) FROM pdfs").fetchone()[0] == 4
db.close()
# The Dart-written backup can be opened by the Python Database class.
sys.path.insert(0, sys.argv[2])
from database import Database
pydb = Database(sys.argv[1], sys.argv[3])
try:
    assert pydb.get_setting('dart_written')["u"] == "caf\u00e9"
    assert pydb.pdf_by_path('/tmp/dart.pdf')['name'] == 'Dart PDF'
finally:
    pydb.close()
print('ok')
''';
        final result = Process.runSync(python, [
          '-c',
          script,
          backup,
          p.normalize(p.join(Directory.current.path, '..')),
          p.join(env.tempDir.path, 'py_backups'),
        ], workingDirectory: p.normalize(p.join(Directory.current.path, '..')));
        expect(
          result.exitCode,
          0,
          reason: '${result.stdout}\n${result.stderr}',
        );
        expect(result.stdout.toString().trim(), 'ok');
      },
    );

    test('Python appends to the fixture and Dart reads the change', () async {
      final python = pythonPath();
      if (python == null) {
        markTestSkipped('Python virtualenv not available');
        return;
      }
      final file = env.copyDbFixture('legacy_v1.db', targetName: 'py_write.db');
      const script = r'''
import sys
sys.path.insert(0, sys.argv[2])
from database import Database
db = Database(sys.argv[1], sys.argv[3])
try:
    db.set_setting('py_written', [1, 'two', True])
    db.set_q_field(1, 'df5b4617c978bb7c', 1, 'note', 'changed by python')
finally:
    db.close()
''';
      final result = Process.runSync(python, [
        '-c',
        script,
        file.path,
        p.normalize(p.join(Directory.current.path, '..')),
        p.join(env.tempDir.path, 'py_backups2'),
      ]);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      final db = await AppDatabase.open(
        file,
        Directory(env.backupsDir),
        cutoverBackup: false,
      );
      addTearDown(db.close);
      expect(await db.settingsDao.getSetting('py_written'), [1, 'two', true]);
      expect(
        (await db.qStateDao.getQ(1, 'df5b4617c978bb7c'))!.note,
        'changed by python',
      );
    });
  });

  group('settings and categories', () {
    test('settings use Python JSON bytes and keep unknown keys', () async {
      final db = await env.openFresh();
      addTearDown(db.close);
      await db.settingsDao.setSetting('text', 'café');
      await db.settingsDao.setSetting('list', [1, 'x', null, true]);
      await db.settingsDao.setSetting('num', 12.5);
      final raw = await db.query(
        'SELECT key, value FROM settings ORDER BY key',
      );
      expect(raw, [
        {'key': 'list', 'value': '[1, "x", null, true]'},
        {'key': 'num', 'value': '12.5'},
        {'key': 'text', 'value': '"caf\\u00e9"'},
      ]);
      expect(pythonJsonEncode({'a': 1, 'b': 'é'}), '{"a": 1, "b": "\\u00e9"}');
      expect(
        pythonJsonEncodePretty({
          'a': [1, 2],
        }),
        '{\n  "a": [\n    1,\n    2\n  ]\n}',
      );
    });

    test('categories are case-insensitive, rename checked, delete nulls pdf category', () async {
      final db = await env.openFresh();
      addTearDown(db.close);
      final math = await db.categoriesDao.addCategory('  Math  ');
      expect(await db.categoriesDao.addCategory('math'), math);
      final physics = await db.categoriesDao.addCategory('Physics');
      await expectLater(
        db.categoriesDao.addCategory('   '),
        throwsA(isA<ValueError>()),
      );
      await expectLater(
        db.categoriesDao.addCategory('x' * 61),
        throwsA(isA<ValueError>()),
      );
      final pid = await db.pdfDao.addPdf(
        path: '/tmp/a.pdf',
        name: 'A',
        sha256: null,
        size: null,
        mtime: null,
        qCount: 0,
        categoryId: physics,
      );
      await expectLater(
        db.categoriesDao.renameCategory(physics, 'MATH'),
        throwsA(isA<ValueError>()),
      );
      await db.categoriesDao.renameCategory(physics, '  Natural  ');
      expect((await db.categoriesDao.listCategories()).map((e) => e.name), [
        'Math',
        'Natural',
      ]);
      await db.categoriesDao.deleteCategory(physics);
      expect((await db.pdfDao.getPdf(pid))!.categoryId, isNull);
    });
  });

  group('pdfs and qstate', () {
    test('pdf add/update/list/remove and path key handling', () async {
      final db = await env.openFresh();
      addTearDown(db.close);
      final id = await db.pdfDao.addPdf(
        path: '/tmp/dir/../exam.pdf',
        name: 'Exam',
        sha256: 'a' * 64,
        size: 10,
        mtime: 5.5,
        qCount: 2,
        categoryId: null,
      );
      final row = await db.pdfDao.getPdf(id);
      expect(row!.path, p.normalize(p.absolute('/tmp/exam.pdf')));
      expect(row.name, 'Exam');
      expect(await db.pdfDao.pdfByPath('/tmp/exam.pdf').then((r) => r!.id), id);
      // Same path_key updates the existing row and restores removed=0.
      await db.pdfDao.removePdf(id);
      expect((await db.pdfDao.getPdf(id))!.removed, 1);
      final again = await db.pdfDao.addPdf(
        path: '/tmp/exam.pdf',
        name: 'Ignored',
        sha256: 'b' * 64,
        size: 20,
        mtime: 6.0,
        qCount: 4,
        categoryId: null,
      );
      expect(again, id);
      final updated = await db.pdfDao.getPdf(id);
      expect(updated!.name, 'Exam');
      expect(updated.sha256, 'b' * 64);
      expect(updated.removed, 0);
      await db.pdfDao.updatePdf(
        id,
        name: 'Renamed',
        lastOpened: '2026-01-01T00:00:00',
      );
      expect((await db.pdfDao.getPdf(id))!.name, 'Renamed');
      await expectLater(
        db.pdfDao.updatePdf(id, categoryId: 5),
        throwsA(isA<Object>()), // FOREIGN KEY constraint, as in Python
      );
      await db.pdfDao.updatePdf(id, categoryId: null);
      expect((await db.pdfDao.getPdf(id))!.categoryId, isNull);
      await db.pdfDao.updatePdf(id); // no-op
    });

    test('reconcile moves, stales and restores question state', () async {
      final db = await env.openFresh();
      addTearDown(db.close);
      final pid = await db.pdfDao.addPdf(
        path: '/tmp/r.pdf',
        name: 'R',
        sha256: null,
        size: null,
        mtime: null,
        qCount: 3,
      );
      await db.qStateDao.setQField(pid, 'f1', 1, 'favorite', 1);
      await db.qStateDao.setQField(pid, 'f2', 2, 'note', 'hello');
      await db.qStateDao.setQField(pid, 'f3', 3, 'marked', true);
      var counts = await db.qStateDao.reconcileQuestions(pid, {
        10: 'f2',
        20: 'f1',
        30: 'f4',
      });
      expect(counts.toMap(), {'moved': 2, 'stale': 1, 'restored': 0});
      expect((await db.qStateDao.getQ(pid, 'f1'))!.qnum, 20);
      expect((await db.qStateDao.getQ(pid, 'f2'))!.qnum, 10);
      expect((await db.qStateDao.getQ(pid, 'f3'))!.stale, 1);
      expect((await db.qStateDao.getQ(pid, 'f3'))!.lastQnum, 3);
      expect((await db.qStateDao.getQ(pid, 'f3'))!.qnum, isNull);
      // Unchanged rows do not count as moved.
      counts = await db.qStateDao.reconcileQuestions(pid, {10: 'f2', 20: 'f1'});
      expect(counts.toMap(), {'moved': 0, 'stale': 0, 'restored': 0});
      // Restoring a stale question keeps data.
      counts = await db.qStateDao.reconcileQuestions(pid, {
        10: 'f2',
        20: 'f1',
        3: 'f3',
      });
      expect(counts.toMap(), {'moved': 0, 'stale': 0, 'restored': 1});
      expect((await db.qStateDao.getQ(pid, 'f3'))!.marked, 1);
      expect((await db.qStateDao.getQ(pid, 'f3'))!.stale, 0);
      // Duplicate fingerprint: first question number wins.
      await db.qStateDao.setQField(pid, 'dup', 4, 'note', 'd');
      counts = await db.qStateDao.reconcileQuestions(pid, {5: 'dup', 6: 'dup'});
      expect((await db.qStateDao.getQ(pid, 'dup'))!.qnum, 5);
    });

    test(
      'setQField validates and trims; recordResults updates lists',
      () async {
        final db = await env.openFresh();
        addTearDown(db.close);
        final pid = await db.pdfDao.addPdf(
          path: '/tmp/q.pdf',
          name: 'Q',
          sha256: null,
          size: null,
          mtime: null,
          qCount: 1,
        );
        await expectLater(
          db.qStateDao.setQField(pid, 'f', 1, 'times_wrong', 1),
          throwsA(isA<ValueError>()),
        );
        await db.qStateDao.setQField(pid, 'f', 1, 'note', '  hi  ');
        expect((await db.qStateDao.getQ(pid, 'f'))!.note, 'hi');
        await db.qStateDao.setQField(pid, 'f', 1, 'note', 'x' * 5005);
        expect((await db.qStateDao.getQ(pid, 'f'))!.note.length, 5000);

        await db.qStateDao.recordResults(pid, false, const [
          ExamResultRecord(num: 1, fp: 'a', status: 'wrong', flagged: true),
          ExamResultRecord(num: 2, fp: 'b', status: 'skipped', flagged: false),
        ]);
        var a = await db.qStateDao.getQ(pid, 'a');
        expect(a!.timesWrong, 1);
        expect(a.inMistakes, 1);
        expect(a.inSkipped, 0);
        expect(a.marked, 1);
        expect(a.lastResult, 'wrong');
        expect(a.lastWrong, isNotNull);
        var b = await db.qStateDao.getQ(pid, 'b');
        expect(b!.timesSkipped, 1);
        expect(b.inSkipped, 1);
        // Correct in a normal exam does not clear active mistakes.
        await db.qStateDao.recordResults(pid, false, const [
          ExamResultRecord(num: 1, fp: 'a', status: 'correct'),
        ]);
        a = await db.qStateDao.getQ(pid, 'a');
        expect(a!.inMistakes, 1);
        expect(a.inSkipped, 0);
        expect(a.marked, 0);
        // Correct in a revision exam removes the mistake and skipped flags.
        await db.qStateDao.recordResults(pid, true, const [
          ExamResultRecord(num: 1, fp: 'a', status: 'correct'),
          ExamResultRecord(num: 2, fp: 'b', status: 'correct'),
        ]);
        a = await db.qStateDao.getQ(pid, 'a');
        expect(a!.inMistakes, 0);
        expect(a.timesCorrect, 2);
        b = await db.qStateDao.getQ(pid, 'b');
        expect(b!.inSkipped, 0);
        // Unknown status behaves like skipped (Python else branch).
        await db.qStateDao.recordResults(pid, false, const [
          ExamResultRecord(num: 3, fp: 'c', status: 'weird'),
        ]);
        expect((await db.qStateDao.getQ(pid, 'c'))!.inSkipped, 1);
      },
    );
  });

  group('exams, snapshot, backups and transactions', () {
    test('saveExam/delete/clearHistory keep referential integrity', () async {
      final db = await env.openFixture('legacy_v1.db');
      addTearDown(db.close);
      final eid = await db.examsDao.saveExam(
        {
          'pdf_id': 1,
          'pdf_name': 'Algebra',
          'mode': 'standard',
          'kind': 'exam',
          'source': 'pool',
          'started_at': '2026-12-24T10:00:00',
          'finished_at': '2026-12-24T10:01:00',
          'n_questions': 1,
          'correct': 1,
          'wrong': 0,
          'unanswered': 0,
          'score': 100.0,
          'duration': 60.0,
          'config': '{"mode": "standard", "note": "café"}',
        },
        [
          {
            'pos': 0,
            'qnum': 1,
            'fp': 'f',
            'chosen': 1,
            'correct': true,
            'flagged': false,
            'opt_order': [1, 0],
          },
        ],
      );
      expect(eid, 5);
      final answers = await db.examsDao.examAnswers(eid);
      expect(answers.single.correct, 1);
      expect(answers.single.optOrder, '[1, 0]');
      await db.examsDao.deleteExam(eid);
      expect(await db.examsDao.getExam(eid), isNull);
      expect(await db.examsDao.examAnswers(eid), isEmpty);

      final before = Directory(env.backupsDir).listSync().length;
      await db.examsDao.clearHistory();
      expect(await db.examsDao.listExams(), isEmpty);
      expect(await db.examsDao.examAnswers(1), isEmpty);
      expect((await db.qStateDao.qstates(1)).length, 5);
      expect((await db.settingsDao.allSettings())['theme'], 'dark');
      final backups = Directory(env.backupsDir)
          .listSync()
          .map((e) => p.basename(e.path))
          .toList();
      expect(backups.length, before + 1);
      expect(
        backups.any((n) => n.endsWith('-before-clear-history.db')),
        isTrue,
      );
    });

    test(
      'saveExam is transactional: a bad answer rolls back the exam',
      () async {
        final db = await env.openFresh();
        addTearDown(db.close);
        final countBefore = (await db.examsDao.listExams()).length;
        await expectLater(
          db.examsDao.saveExam(
            {
              'pdf_id': null,
              'pdf_name': 'X',
              'mode': 'standard',
              'kind': 'exam',
              'source': 'pool',
              'started_at': null,
              'finished_at': '2026-12-24T10:00:00',
              'n_questions': 1,
              'correct': 0,
              'wrong': 0,
              'unanswered': 1,
              'score': 0.0,
              'duration': 0.0,
              'config': null,
            },
            [
              {
                'pos': 0,
                'qnum': null,
                'fp': null,
                'chosen': null,
                'correct': false,
                'flagged': false,
                'opt_order': null,
              },
            ],
          ),
          throwsA(isA<Object>()),
        );
        expect(await db.examsDao.listExams(), hasLength(countBefore));
        final answerCount = await db.queryOne(
          'SELECT COUNT(*) AS n FROM exam_answers',
        );
        expect((answerCount!['n']! as num).toInt(), 0);
      },
    );

    test('session_state save/load/clear and corrupt data handling', () async {
      final db = await env.openFresh(clock: fixedClock);
      addTearDown(db.close);
      expect(await db.snapshotDao.loadState(), isNull);
      await db.snapshotDao.saveState({
        'a': 1,
        'u': 'café',
        'list': [true, null],
      });
      final raw = await db.queryOne(
        'SELECT data, updated_at FROM session_state WHERE id=1',
      );
      expect(raw!['data'], '{"a": 1, "u": "caf\\u00e9", "list": [true, null]}');
      expect(raw['updated_at'], '2026-12-24T12:00:00');
      expect(await db.snapshotDao.loadState(), {
        'a': 1,
        'u': 'café',
        'list': [true, null],
      });
      await db.snapshotDao.saveState(null);
      expect(await db.snapshotDao.loadState(), isNull);
      await db.execute("UPDATE session_state SET data='not json' WHERE id=1");
      expect(await db.snapshotDao.loadState(), isNull);
      await db.snapshotDao.clearState();
      expect(await db.query('SELECT * FROM session_state'), isEmpty);
    });

    test(
      'one-time before-flutter backup is written for a populated legacy DB',
      () async {
        final db = await env.openFixture('legacy_v1.db', cutoverBackup: true);
        final names = Directory(env.backupsDir)
            .listSync()
            .map((e) => p.basename(e.path))
            .where((n) => n.endsWith('-before-flutter.db'))
            .toList();
        expect(names, hasLength(1));
        expect(
          names.single,
          matches(RegExp(r'^exam_trainer-\d{8}-\d{6}-before-flutter\.db$')),
        );
        await db.close();
        // Opening again does not add a second one.
        final again = await AppDatabase.open(
          File(p.join(env.tempDir.path, 'copy_legacy_v1.db')),
          Directory(env.backupsDir),
          clock: fixedClock,
          cutoverBackup: true,
        );
        await again.close();
        expect(
          Directory(env.backupsDir)
              .listSync()
              .where((e) => e.path.endsWith('-before-flutter.db')),
          hasLength(1),
        );
        // The backup preserves user_version and data.
        final backupFile = File(p.join(env.backupsDir, names.single));
        final backupDb = await AppDatabase.open(
          backupFile,
          Directory(p.join(env.tempDir.path, 'backup_check')),
          cutoverBackup: false,
        );
        addTearDown(backupDb.close);
        expect(await backupDb.userVersion(), 1);
        expect((await backupDb.settingsDao.allSettings())['theme'], 'dark');
        expect(await backupDb.examsDao.listExams(), hasLength(4));
      },
    );

    test(
      'empty database does not get a before-flutter or auto backup',
      () async {
        final db = await env.openFresh(clock: fixedClock);
        addTearDown(db.close);
        expect(await db.maybeBackupBeforeFlutter(), isNull);
        expect(await db.autoBackup(), isNull);
        expect(Directory(env.backupsDir).listSync(), isEmpty);
      },
    );

    test(
      'autoBackup writes one auto backup per day only when data exists',
      () async {
        var now = DateTime(2026, 12, 24, 12, 0, 0);
        final db = await env.openFixture('legacy_v1.db', clock: () => now);
        addTearDown(db.close);
        final first = await db.autoBackup();
        expect(first, isNotNull);
        expect(p.basename(first!), 'exam_trainer-20261224-120000-auto.db');
        expect(await db.autoBackup(), isNull);
        now = DateTime(2026, 12, 25, 9, 30, 0);
        final second = await db.autoBackup();
        expect(p.basename(second!), 'exam_trainer-20261225-093000-auto.db');
        expect(
          Directory(env.backupsDir)
              .listSync()
              .where((e) => e.path.endsWith('-auto.db')),
          hasLength(2),
        );
      },
    );

    test(
      'backup prunes to the newest 15 and keeps VACUUM INTO snapshots valid',
      () async {
        var now = DateTime(2026, 1, 1, 0, 0, 0);
        final db = await env.openFresh(clock: () => now);
        addTearDown(db.close);
        for (var i = 0; i < 17; i++) {
          now = DateTime(2026, 1, 1, 0, 0, i);
          await db.backup(tag: 'b$i');
        }
        final files =
            Directory(env.backupsDir)
                .listSync()
                .whereType<File>()
                .map((e) => p.basename(e.path))
                .toList()
              ..sort();
        expect(files, hasLength(15));
        expect(files.first, 'exam_trainer-20260101-000002-b2.db');
        expect(files.last, 'exam_trainer-20260101-000016-b16.db');
        final check = await AppDatabase.open(
          File(p.join(env.backupsDir, files.last)),
          Directory(p.join(env.tempDir.path, 'check_b')),
          cutoverBackup: false,
        );
        addTearDown(check.close);
        expect(await check.userVersion(), 1);
        final tables = await check.query(
          "SELECT name FROM sqlite_master WHERE type='table' ORDER BY name",
        );
        expect(tables.map((r) => r['name']), contains('session_state'));
      },
    );

    test('backups from the Python fixture open with all data and journal fallback works', () async {
      final db = await env.openFixture('legacy_v1.db', clock: fixedClock);
      addTearDown(db.close);
      final backupPath = await db.backup(tag: 'manual');
      expect(p.basename(backupPath), 'exam_trainer-20261224-120000-manual.db');
      final restored = await AppDatabase.open(
        File(backupPath),
        Directory(p.join(env.tempDir.path, 'restore')),
        cutoverBackup: false,
      );
      addTearDown(restored.close);
      expect((await restored.pdfDao.listPdfs()).length, 2);
      expect((await restored.examsDao.listExams()).length, 4);
      expect((await restored.qStateDao.qstates(1)).length, 5);
      expect((await restored.settingsDao.getSetting('theme')), 'dark');
      // Journal mode is WAL on a normal writable file.
      final mode = await restored.queryOne('PRAGMA journal_mode');
      expect((mode!['journal_mode'] as String).toLowerCase(), 'wal');
      final fk = await restored.queryOne('PRAGMA foreign_keys');
      expect((fk!['foreign_keys'] as num).toInt(), 1);
    });
  });

  test('end-to-end Python data folder upgrade preserves data and writes a recoverable backup', () async {
    final python = pythonPath();
    if (python == null) {
      markTestSkipped('Python virtualenv not available');
      return;
    }
    final root = p.normalize(p.join(Directory.current.path, '..'));
    final dataDir = Directory(p.join(env.tempDir.path, 'data'));
    final pdfsDir = Directory(p.join(dataDir.path, 'pdfs'))..createSync();
    final pdf1 = File(p.join(pdfsDir.path, 'sample_40.pdf'))
      ..writeAsBytesSync(
        File('test/fixtures/pdf/sample_40.pdf').readAsBytesSync(),
      );
    final pdf2 = File(p.join(pdfsDir.path, 'images_formulas.pdf'))
      ..writeAsBytesSync(
        File('test/fixtures/pdf/images_formulas.pdf').readAsBytesSync(),
      );
    final pdf1Sha = fileSha256(pdf1.path);
    final pdf2Sha = fileSha256(pdf2.path);
    final pdf1Size = pdf1.lengthSync();
    final pdf2Size = pdf2.lengthSync();

    // Real fingerprint/option data and a real Python-compatible snapshot for
    // the sample PDF, generated by the Dart parser.
    final bank = QuestionBank(
      path: p.normalize(p.absolute(pdf1.path)),
      questions: sampleQuestions(env),
      pdfId: 1,
      name: 'Sample 40',
    );
    addTearDown(bank.close);
    final session = Session.create(
      bank,
      ExamConfig(pdfId: 1, mode: 'standard', pool: [1, 2, 3, 4, 5], count: 3),
      monotonic: () => 0.0,
      clock: () => DateTime(2026, 12, 24, 12, 0, 0),
    );
    session.answer(0, 0);
    session.flags.add(1);
    final questions = [
      for (final id in session.ids)
        {'num': id, 'fp': bank.fp(id), 'opts': bank.q[id]!.opts.length},
    ];
    final spec = File(p.join(env.tempDir.path, 'python_seed.json'))
      ..writeAsStringSync(
        jsonEncode({
          'db': env.dbPath,
          'backups': env.backupsDir,
          'pdf1': {
            'path': pdf1.path,
            'name': 'Sample 40',
            'sha256': pdf1Sha,
            'size': pdf1Size,
            'mtime': 1766473181.5,
            'q_count': 40,
          },
          'pdf2': {
            'path': pdf2.path,
            'name': 'Images and formulas',
            'sha256': pdf2Sha,
            'size': pdf2Size,
            'mtime': 1766473182.5,
            'q_count': 12,
          },
          'questions': questions,
          'snapshot': session.toState(),
        }),
      );

    const seedScript = r'''
import json, sys
root = sys.argv[1]
spec = json.load(open(sys.argv[2], encoding='utf-8'))
sys.path.insert(0, root)
from database import Database
db = Database(spec['db'], spec['backups'])
try:
    c1 = db.add_category('Math')
    c2 = db.add_category('Physics')
    p1 = db.add_pdf(spec['pdf1']['path'], spec['pdf1']['name'], spec['pdf1']['sha256'],
                    spec['pdf1']['size'], spec['pdf1']['mtime'], spec['pdf1']['q_count'], c1)
    p2 = db.add_pdf(spec['pdf2']['path'], spec['pdf2']['name'], spec['pdf2']['sha256'],
                    spec['pdf2']['size'], spec['pdf2']['mtime'], spec['pdf2']['q_count'], c2)
    db.set_setting('theme', 'dark')
    db.set_setting('font_size', 15)
    db.set_setting('autosave_sessions', True)
    db.set_setting('last_range', '1-5')
    q = spec['questions'][0]
    db.record_results(p1, False, [
        {'num': q['num'], 'fp': q['fp'], 'status': 'wrong', 'flagged': True},
    ])
    db.set_q_field(p1, q['fp'], q['num'], 'note', 'Python note: \u2714 saved')
    db.set_q_field(p1, q['fp'], q['num'], 'favorite', True)
    db.set_q_field(p1, q['fp'], q['num'], 'difficult', True)
    answers = [{'pos': i, 'qnum': qq['num'], 'fp': qq['fp'], 'chosen': 0,
                'correct': i == 0, 'flagged': i == 1,
                'opt_order': list(range(qq['opts']))}
               for i, qq in enumerate(spec['questions'])]
    db.save_exam({
        'pdf_id': p1, 'pdf_name': 'Sample 40', 'mode': 'standard', 'kind': 'exam',
        'source': 'pool', 'started_at': '2026-12-24T11:58:00',
        'finished_at': '2026-12-24T12:00:00', 'n_questions': len(answers),
        'correct': 1, 'wrong': len(answers) - 1, 'unanswered': 0, 'score': 33.33,
        'duration': 120.0, 'config': json.dumps({'pdf_id': p1, 'mode': 'standard'}),
    }, answers)
    db.save_state(spec['snapshot'])
finally:
    db.close()
print('seeded')
''';
    final seedFile = File(p.join(env.tempDir.path, 'seed.py'))
      ..writeAsStringSync(seedScript);
    final seed = Process.runSync(python, [
      seedFile.path,
      root,
      spec.path,
    ], workingDirectory: root);
    expect(seed.exitCode, 0, reason: '${seed.stdout}\n${seed.stderr}');
    expect(seed.stdout.toString().trim(), 'seeded');

    // Start-up path used by main.dart: open the populated Python folder with
    // the cutover backup enabled, then run the daily auto backup.
    final db = await AppDatabase.open(
      File(env.dbPath),
      Directory(env.backupsDir),
      clock: fixedClock,
    );
    final warningsBefore = db.journalModeWarning;
    await db.autoBackup();
    expect(warningsBefore, isNull);
    expect(
      (await db.queryOne(
        'PRAGMA journal_mode',
      ))!['journal_mode'].toString().toLowerCase(),
      'wal',
    );
    // Categories, PDFs and their source files.
    expect((await db.categoriesDao.listCategories()).map((c) => c.name), [
      'Math',
      'Physics',
    ]);
    final pdfs = await db.pdfDao.listPdfs();
    expect(pdfs, hasLength(2));
    expect(
      {for (final pdf in pdfs) pdf.name: pdf.qCount},
      {'Sample 40': 40, 'Images and formulas': 12},
    );
    expect(pdfs.map((e) => e.category).toSet(), {'Math', 'Physics'});
    // Question state, notes and bookmarks.
    final q = questions[0];
    final qs = await db.qStateDao.getQ(1, q['fp']! as String);
    expect(qs, isNotNull);
    expect(qs!.note, 'Python note: ✔ saved');
    expect(qs.favorite, 1);
    expect(qs.difficult, 1);
    expect(qs.marked, 1);
    expect(qs.timesWrong, 1);
    expect(qs.inMistakes, 1);
    expect((await db.qStateDao.qstates(1)).keys, contains(q['num']));
    // Exam history and answers.
    final exams = await db.examsDao.listExams();
    expect(exams, hasLength(1));
    final answers = await db.examsDao.examAnswers(exams.single.id);
    expect(answers, hasLength(3));
    expect(answers.first.qnum, questions[0]['num']);
    // Settings and unfinished snapshot.
    final settings = await db.settingsDao.allSettings();
    expect(settings['theme'], 'dark');
    expect(settings['font_size'], 15);
    expect(settings['autosave_sessions'], true);
    expect(settings['last_range'], '1-5');
    expect(await db.snapshotDao.loadState(), session.toState());
    // PDF files were not moved or changed.
    expect(fileSha256(pdf1.path), pdf1Sha);
    expect(fileSha256(pdf2.path), pdf2Sha);
    await db.close();

    // One-time pre-upgrade backup exists and holds the complete original data.
    final before = Directory(env.backupsDir)
        .listSync()
        .whereType<File>()
        .where((f) => p.basename(f.path).endsWith('-before-flutter.db'))
        .toList();
    expect(before, hasLength(1));
    expect(
      p.basename(before.single.path),
      matches(RegExp(r'^exam_trainer-\d{8}-\d{6}-before-flutter\.db$')),
    );
    expect(
      Directory(env.backupsDir)
          .listSync()
          .whereType<File>()
          .where((f) => p.basename(f.path).endsWith('-auto.db')),
      hasLength(1),
    );

    // Python can still open and read the original database and the backup.
    const readScript = r'''
import json, sys
root = sys.argv[1]
sys.path.insert(0, root)
from database import Database
db = Database(sys.argv[2], sys.argv[3])
try:
    cats = sorted(r['name'] for r in db.list_categories())
    pdfs = db.list_pdfs()
    exams = db.list_exams()
    q = db.get_q(1, sys.argv[4])
    state = db.load_state()
    print(json.dumps({
        'cats': cats, 'pdfs': len(pdfs), 'pdf_names': sorted(x['name'] for x in pdfs),
        'exams': len(exams), 'answers': len(db.exam_answers(exams[0]['id'])),
        'note': q['note'], 'favorite': q['favorite'], 'difficult': q['difficult'],
        'marked': q['marked'], 'times_wrong': q['times_wrong'],
        'theme': db.get_setting('theme'), 'font_size': db.get_setting('font_size'),
        'range': db.get_setting('last_range'),
        'snapshot_ids': state['ids'], 'user_version': db.one('PRAGMA user_version')[0],
    }))
finally:
    db.close()
''';
    final readFile = File(p.join(env.tempDir.path, 'read.py'))
      ..writeAsStringSync(readScript);
    for (final target in [env.dbPath, before.single.path]) {
      final read = Process.runSync(python, [
        readFile.path,
        root,
        target,
        p.join(env.tempDir.path, 'python_check_backups'),
        q['fp']! as String,
      ], workingDirectory: root);
      expect(read.exitCode, 0, reason: '${read.stdout}\n${read.stderr}');
      final data = jsonDecode(read.stdout.toString()) as Map<String, Object?>;
      expect(data['cats'], ['Math', 'Physics']);
      expect(data['pdfs'], 2);
      expect(data['pdf_names'], ['Images and formulas', 'Sample 40']);
      expect(data['exams'], 1);
      expect(data['answers'], 3);
      expect(data['note'], 'Python note: ✔ saved');
      expect(data['favorite'], 1);
      expect(data['difficult'], 1);
      expect(data['marked'], 1);
      expect(data['times_wrong'], 1);
      expect(data['theme'], 'dark');
      expect(data['font_size'], 15);
      expect(data['range'], '1-5');
      expect(data['snapshot_ids'], session.ids);
      expect(data['user_version'], 1);
    }

    // Opening again does not create a second before-flutter backup.
    final again = await AppDatabase.open(
      File(env.dbPath),
      Directory(env.backupsDir),
      clock: fixedClock,
    );
    await again.close();
    expect(
      Directory(env.backupsDir)
          .listSync()
          .whereType<File>()
          .where((f) => p.basename(f.path).endsWith('-before-flutter.db')),
      hasLength(1),
    );
  });

  test('WAL-unavailable filesystem falls back to DELETE journal mode and stays writable', () async {
    if (Platform.isWindows) {
      markTestSkipped('unix-dotfile VFS is only available on Unix');
      return;
    }
    final file = env.copyDbFixture(
      'legacy_v1.db',
      targetName: 'wal_fallback.db',
    );
    // The fixture was saved in WAL mode; a filesystem without WAL support
    // can only open a DELETE-mode database, so convert the copy first.
    final prepare = sqlite.sqlite3.open(file.path);
    try {
      prepare.select('PRAGMA journal_mode=DELETE');
    } finally {
      prepare.close();
    }
    final db = await AppDatabase.open(
      file,
      Directory(env.backupsDir),
      clock: fixedClock,
      cutoverBackup: false,
      sqlite3: () => const DotfileSqlite3(),
    );
    addTearDown(db.close);
    expect(db.journalModeWarning, isNotNull);
    expect(db.journalModeWarning, contains('WAL unavailable'));
    expect(db.journalModeWarning, contains('DELETE'));
    final mode = await db.queryOne('PRAGMA journal_mode');
    expect(mode!['journal_mode'].toString().toLowerCase(), 'delete');
    // The database is fully usable: existing data is readable and writes work.
    expect((await db.pdfDao.listPdfs()).length, 2);
    expect((await db.examsDao.listExams()).length, 4);
    await db.settingsDao.setSetting('written_in_delete_mode', true);
    expect(await db.settingsDao.getSetting('written_in_delete_mode'), true);
    final backup = await db.backup(tag: 'delete-mode');
    await db.close();
    // Data survives and the backup is readable with the normal SQLite setup.
    final check = sqlite.sqlite3.open(backup);
    try {
      expect(
        check
            .select(
              "SELECT value FROM settings WHERE key='written_in_delete_mode'",
            )
            .single
            .values
            .first,
        'true',
      );
    } finally {
      check.close();
    }
  });

  test(
    'unknown legacy tables and rows survive opening, writes and backups',
    () async {
      final file = env.copyDbFixture('legacy_v1.db', targetName: 'extra.db');
      final raw = sqlite.sqlite3.open(file.path);
      raw.execute(
        'CREATE TABLE legacy_extra (id INTEGER PRIMARY KEY, note TEXT)',
      );
      raw.execute("INSERT INTO legacy_extra(id, note) VALUES(1, 'keep me')");
      raw.close();
      final db = await AppDatabase.open(
        file,
        Directory(env.backupsDir),
        clock: fixedClock,
        cutoverBackup: false,
      );
      await db.settingsDao.setSetting('after_open', true);
      final backup = await db.backup(tag: 'extra');
      await db.close();
      for (final path in [file.path, backup]) {
        final check = sqlite.sqlite3.open(path);
        final row = check.select('SELECT * FROM legacy_extra').single;
        expect(row['id'], 1);
        expect(row['note'], 'keep me');
        check.close();
      }
    },
  );

  test('repositories are implemented by the DAOs', () async {
    final db = await env.openFresh();
    addTearDown(db.close);
    expect(db.settingsDao, isA<SettingsRepository>());
    expect(db.categoriesDao, isA<CategoriesRepository>());
    expect(db.pdfDao, isA<PdfRepository>());
    expect(db.qStateDao, isA<QStateRepository>());
    expect(db.examsDao, isA<ExamRepository>());
    expect(db.snapshotDao, isA<SnapshotRepository>());
  });
}

/// Test sqlite3 bindings that open every database with the `unix-dotfile`
/// VFS, which cannot use WAL and makes SQLite report `delete` from
/// `PRAGMA journal_mode = WAL` instead of WAL.
final class DotfileSqlite3 implements sqlite.Sqlite3 {
  const DotfileSqlite3();

  @override
  sqlite.Version get version => sqlite.sqlite3.version;

  @override
  String? get tempDirectory => sqlite.sqlite3.tempDirectory;

  @override
  set tempDirectory(String? value) => sqlite.sqlite3.tempDirectory = value;

  @override
  sqlite.Database open(
    String filename, {
    String? vfs,
    sqlite.OpenMode mode = sqlite.OpenMode.readWriteCreate,
    bool uri = false,
    bool? mutex,
  }) => sqlite.sqlite3.open(
    filename,
    vfs: filename == ':memory:' ? vfs : 'unix-dotfile',
    mode: mode,
    uri: uri,
    mutex: mutex,
  );

  @override
  sqlite.Database openInMemory({String? vfs}) =>
      sqlite.sqlite3.openInMemory(vfs: vfs);

  @override
  sqlite.Database fromPointer(
    Pointer<void> database, {
    bool borrowed = false,
  }) => sqlite.sqlite3.fromPointer(database, borrowed: borrowed);

  @override
  sqlite.Database copyIntoMemory(sqlite.Database restoreFrom) =>
      sqlite.sqlite3.copyIntoMemory(restoreFrom);

  @override
  void ensureExtensionLoaded(sqlite.SqliteExtension extension) =>
      sqlite.sqlite3.ensureExtensionLoaded(extension);

  @override
  bool usedCompileOption(String name) => sqlite.sqlite3.usedCompileOption(name);

  @override
  Iterable<String> get compileOptions => sqlite.sqlite3.compileOptions;

  @override
  void registerVirtualFileSystem(
    sqlite.VirtualFileSystem vfs, {
    bool makeDefault = false,
  }) => sqlite.sqlite3.registerVirtualFileSystem(vfs, makeDefault: makeDefault);

  @override
  void unregisterVirtualFileSystem(sqlite.VirtualFileSystem vfs) =>
      sqlite.sqlite3.unregisterVirtualFileSystem(vfs);
}
