/// Drift database for the SQLite file shared with the Python application.
///
/// The schema is created and migrated with the exact DDL of `database.py`
/// (including column order, constraints and indexes), and `PRAGMA user_version`
/// is kept as the application schema version. Drift provides the connection,
/// typed table metadata and transaction handling; DAOs use SQL statements that
/// mirror the Python queries.
library;

import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite_api show Database;

import '../core/formatters.dart';
import '../core/result.dart';
import 'daos/categories_dao.dart';
import 'daos/exams_dao.dart';
import 'daos/pdf_dao.dart';
import 'daos/qstate_dao.dart';
import 'daos/settings_dao.dart';
import 'daos/snapshot_dao.dart';

part 'database.g.dart';

/// Message shown when a database was written by a newer app version.
const String newerDatabaseMessage =
    'This data was written by a newer version of Exam Trainer. '
    'Please update the program.';

/// Latest schema version supported by this Flutter build (`database.LATEST`).
const int latestSchemaVersion = 1;

/// Exact V1 statements from `database.py::SCHEMA_V1`. SQLite removes
/// `IF NOT EXISTS` when storing `sqlite_master.sql`, so the stored schema is
/// identical to a database created by the Python app.
const List<String> schemaV1Statements = [
  'CREATE TABLE IF NOT EXISTS settings (\n'
      '    key TEXT PRIMARY KEY, value TEXT NOT NULL)',
  'CREATE TABLE IF NOT EXISTS categories (\n'
      '    id INTEGER PRIMARY KEY AUTOINCREMENT,\n'
      '    name TEXT NOT NULL UNIQUE COLLATE NOCASE)',
  'CREATE TABLE IF NOT EXISTS pdfs (\n'
      '    id INTEGER PRIMARY KEY AUTOINCREMENT,\n'
      '    path TEXT NOT NULL,\n'
      '    path_key TEXT NOT NULL UNIQUE,\n'
      '    name TEXT NOT NULL,\n'
      '    category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,\n'
      '    sha256 TEXT, size INTEGER, mtime REAL,\n'
      '    q_count INTEGER NOT NULL DEFAULT 0,\n'
      '    added_at TEXT NOT NULL,\n'
      '    last_opened TEXT,\n'
      '    removed INTEGER NOT NULL DEFAULT 0)',
  'CREATE TABLE IF NOT EXISTS qstate (\n'
      '    id INTEGER PRIMARY KEY AUTOINCREMENT,\n'
      '    pdf_id INTEGER NOT NULL REFERENCES pdfs(id),\n'
      '    fp TEXT NOT NULL,\n'
      '    qnum INTEGER,\n'
      '    last_qnum INTEGER,\n'
      '    favorite INTEGER NOT NULL DEFAULT 0,\n'
      '    difficult INTEGER NOT NULL DEFAULT 0,\n'
      '    marked INTEGER NOT NULL DEFAULT 0,\n'
      "    note TEXT NOT NULL DEFAULT '',\n"
      '    times_wrong INTEGER NOT NULL DEFAULT 0,\n'
      '    times_correct INTEGER NOT NULL DEFAULT 0,\n'
      '    times_skipped INTEGER NOT NULL DEFAULT 0,\n'
      '    in_mistakes INTEGER NOT NULL DEFAULT 0,\n'
      '    in_skipped INTEGER NOT NULL DEFAULT 0,\n'
      '    last_result TEXT,\n'
      '    last_seen TEXT,\n'
      '    last_wrong TEXT,\n'
      '    stale INTEGER NOT NULL DEFAULT 0,\n'
      '    updated_at TEXT,\n'
      '    UNIQUE (pdf_id, fp))',
  'CREATE INDEX IF NOT EXISTS idx_qstate_num ON qstate(pdf_id, qnum)',
  'CREATE TABLE IF NOT EXISTS exams (\n'
      '    id INTEGER PRIMARY KEY AUTOINCREMENT,\n'
      '    pdf_id INTEGER,\n'
      '    pdf_name TEXT NOT NULL,\n'
      '    mode TEXT NOT NULL,\n'
      "    kind TEXT NOT NULL DEFAULT 'exam',\n"
      '    source TEXT,\n'
      '    started_at TEXT,\n'
      '    finished_at TEXT NOT NULL,\n'
      '    n_questions INTEGER NOT NULL,\n'
      '    correct INTEGER NOT NULL,\n'
      '    wrong INTEGER NOT NULL,\n'
      '    unanswered INTEGER NOT NULL,\n'
      '    score REAL NOT NULL,\n'
      '    duration REAL NOT NULL DEFAULT 0,\n'
      '    config TEXT)',
  'CREATE INDEX IF NOT EXISTS idx_exams_pdf ON exams(pdf_id)',
  'CREATE INDEX IF NOT EXISTS idx_exams_finished ON exams(finished_at)',
  'CREATE TABLE IF NOT EXISTS exam_answers (\n'
      '    exam_id INTEGER NOT NULL REFERENCES exams(id) ON DELETE CASCADE,\n'
      '    pos INTEGER NOT NULL,\n'
      '    qnum INTEGER NOT NULL,\n'
      '    fp TEXT,\n'
      '    chosen INTEGER,\n'
      '    correct INTEGER NOT NULL DEFAULT 0,\n'
      '    flagged INTEGER NOT NULL DEFAULT 0,\n'
      '    opt_order TEXT,\n'
      '    PRIMARY KEY (exam_id, pos))',
  'CREATE TABLE IF NOT EXISTS session_state (\n'
      '    id INTEGER PRIMARY KEY CHECK (id = 1),\n'
      '    data TEXT NOT NULL,\n'
      '    updated_at TEXT NOT NULL)',
];

// ---------------------------------------------------------------------------
// Drift table metadata (queries in the DAOs use the exact SQL above; these
// definitions let Drift generate typed metadata and keep the schema in one
// place for future migrations).
// ---------------------------------------------------------------------------

@DataClassName('SettingsRow')
class SettingsTable extends Table {
  @override
  String get tableName => 'settings';
  TextColumn get key => text()();
  TextColumn get value => text()();
  @override
  Set<Column<Object>> get primaryKey => {key};
}

@DataClassName('CategoriesRow')
class CategoriesTable extends Table {
  @override
  String get tableName => 'categories';
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
}

@DataClassName('PdfsRow')
class PdfsTable extends Table {
  @override
  String get tableName => 'pdfs';
  IntColumn get id => integer().autoIncrement()();
  TextColumn get path => text()();
  TextColumn get pathKey => text().named('path_key')();
  TextColumn get name => text()();
  IntColumn get categoryId => integer()
      .nullable()
      .references(CategoriesTable, #id, onDelete: KeyAction.setNull)
      .named('category_id')();
  TextColumn get sha256 => text().nullable()();
  IntColumn get size => integer().nullable()();
  RealColumn get mtime => real().nullable()();
  IntColumn get qCount =>
      integer().withDefault(const Constant(0)).named('q_count')();
  TextColumn get addedAt => text().named('added_at')();
  TextColumn get lastOpened => text().nullable().named('last_opened')();
  IntColumn get removed => integer().withDefault(const Constant(0))();
}

@DataClassName('QstateRow')
class QstateTable extends Table {
  @override
  String get tableName => 'qstate';
  IntColumn get id => integer().autoIncrement()();
  IntColumn get pdfId => integer().references(PdfsTable, #id).named('pdf_id')();
  TextColumn get fp => text()();
  IntColumn get qnum => integer().nullable()();
  IntColumn get lastQnum => integer().nullable().named('last_qnum')();
  IntColumn get favorite => integer().withDefault(const Constant(0))();
  IntColumn get difficult => integer().withDefault(const Constant(0))();
  IntColumn get marked => integer().withDefault(const Constant(0))();
  TextColumn get note => text().withDefault(const Constant(''))();
  IntColumn get timesWrong =>
      integer().withDefault(const Constant(0)).named('times_wrong')();
  IntColumn get timesCorrect =>
      integer().withDefault(const Constant(0)).named('times_correct')();
  IntColumn get timesSkipped =>
      integer().withDefault(const Constant(0)).named('times_skipped')();
  IntColumn get inMistakes =>
      integer().withDefault(const Constant(0)).named('in_mistakes')();
  IntColumn get inSkipped =>
      integer().withDefault(const Constant(0)).named('in_skipped')();
  TextColumn get lastResult => text().nullable().named('last_result')();
  TextColumn get lastSeen => text().nullable().named('last_seen')();
  TextColumn get lastWrong => text().nullable().named('last_wrong')();
  IntColumn get stale => integer().withDefault(const Constant(0))();
  TextColumn get updatedAt => text().nullable().named('updated_at')();
}

@DataClassName('ExamsRow')
class ExamsTable extends Table {
  @override
  String get tableName => 'exams';
  IntColumn get id => integer().autoIncrement()();
  IntColumn get pdfId => integer().nullable().named('pdf_id')();
  TextColumn get pdfName => text().named('pdf_name')();
  TextColumn get mode => text()();
  TextColumn get kind => text().withDefault(const Constant('exam'))();
  TextColumn get source => text().nullable()();
  TextColumn get startedAt => text().nullable().named('started_at')();
  TextColumn get finishedAt => text().named('finished_at')();
  IntColumn get nQuestions => integer().named('n_questions')();
  IntColumn get correct => integer()();
  IntColumn get wrong => integer()();
  IntColumn get unanswered => integer()();
  RealColumn get score => real()();
  RealColumn get duration => real().withDefault(const Constant(0))();
  TextColumn get config => text().nullable()();
}

@DataClassName('ExamAnswersRow')
class ExamAnswersTable extends Table {
  @override
  String get tableName => 'exam_answers';
  IntColumn get examId => integer()
      .references(ExamsTable, #id, onDelete: KeyAction.cascade)
      .named('exam_id')();
  IntColumn get pos => integer()();
  IntColumn get qnum => integer()();
  TextColumn get fp => text().nullable()();
  IntColumn get chosen => integer().nullable()();
  IntColumn get correct => integer().withDefault(const Constant(0))();
  IntColumn get flagged => integer().withDefault(const Constant(0))();
  TextColumn get optOrder => text().nullable().named('opt_order')();
  @override
  Set<Column<Object>> get primaryKey => {examId, pos};
}

@DataClassName('SessionStateRow')
class SessionStateTable extends Table {
  @override
  String get tableName => 'session_state';
  IntColumn get id => integer()();
  TextColumn get data => text()();
  TextColumn get updatedAt => text().named('updated_at')();
  @override
  Set<Column<Object>> get primaryKey => {id};
  @override
  List<String> get customConstraints => const ['CHECK (id = 1)'];
}

@DriftDatabase(
  tables: [
    SettingsTable,
    CategoriesTable,
    PdfsTable,
    QstateTable,
    ExamsTable,
    ExamAnswersTable,
    SessionStateTable,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(
    super.e, {
    required this.dbFile,
    required this.backupDir,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final File dbFile;
  final Directory backupDir;
  final DateTime Function() _clock;

  /// Fallback/notice text when WAL or DELETE could not be enabled.
  String? journalModeWarning;

  /// Opens the database file, runs migrations/PRAGMAs, maps open errors to
  /// [DatabaseError] and writes the one-time `before-flutter` backup when an
  /// existing populated database is opened.
  static Future<AppDatabase> open(
    File dbFile,
    Directory backupDir, {
    DateTime Function()? clock,
    bool cutoverBackup = true,
    SqliteResolver? sqlite3,
  }) async {
    backupDir.createSync(recursive: true);
    var setupWarning = '';
    void setupDatabase(sqlite_api.Database raw) {
      raw.execute('PRAGMA foreign_keys = ON');
      raw.execute('PRAGMA busy_timeout = 15000');
      final wal = _tryJournalMode(raw, 'WAL');
      if (wal.mode == 'wal') return;
      final del = _tryJournalMode(raw, 'DELETE');
      if (del.mode == 'delete') {
        setupWarning =
            'WAL unavailable, using DELETE journal mode: ${wal.error ?? 'WAL returned "${wal.mode}"'}';
      } else {
        setupWarning =
            'Could not set WAL or DELETE journal mode: '
            '${wal.error ?? 'WAL returned "${wal.mode}"'} / '
            '${del.error ?? 'DELETE returned "${del.mode}"'}';
      }
    }

    final executor = sqlite3 == null
        ? NativeDatabase(dbFile, setup: setupDatabase)
        : NativeDatabase(dbFile, setup: setupDatabase, sqlite3: sqlite3);
    final db = AppDatabase(
      executor,
      dbFile: dbFile,
      backupDir: backupDir,
      clock: clock,
    );
    try {
      await db.customSelect('SELECT 1').get();
    } on DatabaseError {
      await db.close();
      rethrow;
    } catch (e) {
      await db.close();
      throw DatabaseError('The database file could not be opened: $e');
    }
    if (setupWarning.isNotEmpty) db.journalModeWarning = setupWarning;
    if (cutoverBackup) {
      try {
        await db.maybeBackupBeforeFlutter();
      } catch (_) {
        // A failed one-time backup must not make the library unusable.
      }
    }
    return db;
  }

  @override
  int get schemaVersion => latestSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await _applyMigration(1);
    },
    onUpgrade: (m, from, to) async {
      if (from > latestSchemaVersion) {
        throw const DatabaseError(newerDatabaseMessage);
      }
      var current = from;
      for (
        var version = current + 1;
        version <= latestSchemaVersion;
        version++
      ) {
        if (current > 0) {
          await backup(tag: 'before-migration-v$version');
        }
        await _applyMigration(version);
        current = version;
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      final wal = await _tryJournalModeAsync('WAL');
      if (wal.mode == 'wal') return;
      final del = await _tryJournalModeAsync('DELETE');
      if (del.mode == 'delete') {
        journalModeWarning ??=
            'WAL unavailable, using DELETE journal mode: ${wal.error ?? 'WAL returned "${wal.mode}"'}';
      } else {
        journalModeWarning ??=
            'Could not set WAL or DELETE journal mode: '
            '${wal.error ?? 'WAL returned "${wal.mode}"'} / '
            '${del.error ?? 'DELETE returned "${del.mode}"'}';
      }
    },
  );

  static ({String mode, String? error}) _tryJournalMode(
    sqlite_api.Database raw,
    String name,
  ) {
    try {
      final rows = raw.select('PRAGMA journal_mode = $name');
      if (rows.isEmpty || rows.first.values.isEmpty) {
        return (mode: '', error: null);
      }
      return (
        mode: rows.first.values.first.toString().toLowerCase(),
        error: null,
      );
    } catch (e) {
      return (mode: '', error: '$e');
    }
  }

  Future<({String mode, String? error})> _tryJournalModeAsync(
    String name,
  ) async {
    try {
      final rows = await customSelect('PRAGMA journal_mode = $name').get();
      if (rows.isEmpty || rows.first.data.values.isEmpty) {
        return (mode: '', error: null);
      }
      return (
        mode: rows.first.data.values.first.toString().toLowerCase(),
        error: null,
      );
    } catch (e) {
      return (mode: '', error: '$e');
    }
  }

  Future<void> _applyMigration(int version) async {
    if (version == 1) {
      for (final sql in schemaV1Statements) {
        await customStatement(sql);
      }
      return;
    }
    throw DatabaseError('No migration is defined for schema version $version.');
  }

  // ------------------------------------------------------------------ helpers
  /// Converts positional `?` parameters to typed Drift variables.
  List<Variable<Object>> variables(List<Object?> args) => [
    for (final value in args)
      if (value == null)
        const Variable<String>(null)
      else if (value is int)
        Variable<int>(value)
      else if (value is double)
        Variable<double>(value)
      else if (value is bool)
        Variable<bool>(value)
      else if (value is String)
        Variable<String>(value)
      else
        Variable<String>(value.toString()),
  ];

  Future<List<Map<String, Object?>>> query(
    String sql, [
    List<Object?> args = const [],
  ]) async {
    final rows = await customSelect(sql, variables: variables(args)).get();
    return [for (final row in rows) row.data];
  }

  Future<Map<String, Object?>?> queryOne(
    String sql, [
    List<Object?> args = const [],
  ]) async {
    final rows = await query(sql, args);
    return rows.isEmpty ? null : rows.first;
  }

  Future<int> insert(String sql, [List<Object?> args = const []]) =>
      customInsert(sql, variables: variables(args));

  Future<void> execute(String sql, [List<Object?> args = const []]) =>
      customStatement(sql, args);

  /// Runs [action] in a Drift transaction.
  Future<T> inTransaction<T>(Future<T> Function() action) =>
      transaction(action);

  /// Local timestamp with seconds, same as `database.now()`.
  String now() => isoLocalSeconds(_clock());

  DateTime nowTime() => _clock();

  /// Current schema version read from SQLite.
  Future<int> userVersion() async {
    final row = await queryOne('PRAGMA user_version');
    return (row!['user_version']! as num).toInt();
  }

  /// Executes a read query on an existing connection without opening the
  /// database (used by migrations/tests).
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?> args = const [],
  ]) => query(sql, args);

  // ------------------------------------------------------------------ backup
  DateTime today() => _clock();

  String _backupStamp(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.year.toString().padLeft(4, '0')}${two(t.month)}${two(t.day)}'
        '-${two(t.hour)}${two(t.minute)}${two(t.second)}';
  }

  /// Consistent copy of the whole database (SQLite `VACUUM INTO`), named
  /// `exam_trainer-YYYYMMDD-HHMMSS-<tag>.db`. Keeps the newest [keep] backups.
  Future<String> backup({String tag = 'manual', int keep = 15}) async {
    backupDir.createSync(recursive: true);
    final dest = p.join(
      backupDir.path,
      'exam_trainer-${_backupStamp(_clock())}-$tag.db',
    );
    final existing = File(dest);
    if (existing.existsSync()) existing.deleteSync();
    await customStatement('VACUUM INTO ?', [dest]);
    await _pruneBackups(keep);
    return dest;
  }

  Future<void> _pruneBackups(int keep) async {
    final files = backupDir
        .listSync()
        .whereType<File>()
        .where((f) => p.basename(f.path).startsWith('exam_trainer-'))
        .where((f) => f.path.endsWith('.db'))
        .toList();
    files.sort((a, b) {
      final byTime = a.statSync().modified.compareTo(b.statSync().modified);
      if (byTime != 0) return byTime;
      return a.path.compareTo(b.path);
    });
    final cutoff = files.length - keep;
    for (var i = 0; i < cutoff; i++) {
      try {
        files[i].deleteSync();
      } catch (_) {
        // Best effort pruning, like Python.
      }
    }
  }

  /// At most one automatic backup per day, only when exams/qstate have rows.
  Future<String?> autoBackup() async {
    final hasExam = await queryOne('SELECT 1 AS x FROM exams LIMIT 1');
    final hasState = await queryOne('SELECT 1 AS x FROM qstate LIMIT 1');
    if (hasExam == null && hasState == null) return null;
    final t = _clock();
    String two(int n) => n.toString().padLeft(2, '0');
    final todayKey =
        '${t.year.toString().padLeft(4, '0')}${two(t.month)}${two(t.day)}';
    final prefix = 'exam_trainer-$todayKey-';
    final exists =
        backupDir.existsSync() &&
        backupDir.listSync().whereType<File>().any((f) {
          final name = p.basename(f.path);
          return name.startsWith(prefix) && name.endsWith('-auto.db');
        });
    if (exists) return null;
    try {
      return await backup(tag: 'auto');
    } catch (_) {
      return null;
    }
  }

  /// One-time cutover backup for an existing populated Python database.
  Future<String?> maybeBackupBeforeFlutter() async {
    if (!backupDir.existsSync()) return null;
    final already = backupDir.listSync().whereType<File>().any(
      (f) => p.basename(f.path).endsWith('-before-flutter.db'),
    );
    if (already) return null;
    const tables = ['settings', 'pdfs', 'qstate', 'exams', 'session_state'];
    var hasData = false;
    for (final table in tables) {
      final row = await queryOne('SELECT 1 AS x FROM $table LIMIT 1');
      if (row != null) {
        hasData = true;
        break;
      }
    }
    if (!hasData) return null;
    return backup(tag: 'before-flutter');
  }

  // ------------------------------------------------------------------ DAOs
  late final SettingsDao settingsDao = SettingsDao(this);
  late final CategoriesDao categoriesDao = CategoriesDao(this);
  late final PdfDao pdfDao = PdfDao(this);
  late final QStateDao qStateDao = QStateDao(this);
  late final ExamsDao examsDao = ExamsDao(this);
  late final SnapshotDao snapshotDao = SnapshotDao(this);
}
