import 'dart:convert';
import 'dart:io';

import 'package:exam_trainer/data/database.dart';
import 'package:exam_trainer/pdf/pdf_loader.dart';
import 'package:exam_trainer/pdf/pdf_models.dart';
import 'package:path/path.dart' as p;

/// Fixed clock helpers.
DateTime fixedClock() => DateTime(2026, 12, 24, 12, 0, 0);

class M3Env {
  M3Env._(this.tempDir);

  final Directory tempDir;

  String get dbPath => p.join(tempDir.path, 'data', 'exam_trainer.db');
  String get backupsDir => p.join(tempDir.path, 'data', 'backups');
  String get cacheDir => p.join(tempDir.path, 'data', 'cache');

  static M3Env create(String prefix) {
    final dir = Directory.systemTemp.createTempSync(prefix);
    Directory(p.join(dir.path, 'data')).createSync(recursive: true);
    Directory(p.join(dir.path, 'data', 'backups')).createSync(recursive: true);
    Directory(p.join(dir.path, 'data', 'cache')).createSync(recursive: true);
    return M3Env._(dir);
  }

  void dispose() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  }

  /// Copies a fixture database into a fresh writable file.
  File copyDbFixture(String name, {String? targetName}) {
    final target = File(p.join(tempDir.path, targetName ?? 'copy_$name'));
    File(p.join('test', 'fixtures', 'db', name)).copySync(target.path);
    return target;
  }

  Future<AppDatabase> openFixture(
    String name, {
    bool cutoverBackup = false,
    DateTime Function()? clock,
    String? targetName,
  }) async {
    final file = copyDbFixture(name, targetName: targetName);
    return AppDatabase.open(
      file,
      Directory(backupsDir),
      clock: clock,
      cutoverBackup: cutoverBackup,
    );
  }

  Future<AppDatabase> openFresh({DateTime Function()? clock}) async {
    final file = File(dbPath);
    return AppDatabase.open(file, Directory(backupsDir), clock: clock);
  }
}

Map<String, Object?> readJson(String path) =>
    (jsonDecode(File(path).readAsStringSync()) as Map).cast<String, Object?>();

List<PdfQuestion> sampleQuestions(M3Env env) => loadQuestions(
  p.join('test', 'fixtures', 'pdf', 'sample_40.pdf'),
  fileSha256(p.join('test', 'fixtures', 'pdf', 'sample_40.pdf')),
  env.cacheDir,
);

String sampleSha() =>
    fileSha256(p.join('test', 'fixtures', 'pdf', 'sample_40.pdf'));

/// Interpreter used by the Python/Dart cross-runtime database tests.
///
/// Resolution order: `EXAM_TRAINER_PYTHON`, `PYTHON`, then a project or parent
/// `.venv` (`bin/python` on Unix, `Scripts\python.exe` on Windows). Set
/// `EXAM_TRAINER_REQUIRE_PYTHON=1` (CI does) to make a missing interpreter a
/// test failure instead of a silent skip.
String? pythonPath() {
  for (final key in const ['EXAM_TRAINER_PYTHON', 'PYTHON']) {
    final value = Platform.environment[key]?.trim();
    if (value == null || value.isEmpty) continue;
    if (File(value).existsSync() || !value.contains(Platform.pathSeparator)) {
      return value;
    }
  }
  final candidates = <String>[];
  for (final root in [
    p.normalize(p.join(Directory.current.path, '..')),
    p.normalize(Directory.current.path),
  ]) {
    if (Platform.isWindows) {
      candidates.add(p.join(root, '.venv', 'Scripts', 'python.exe'));
    } else {
      candidates.add(p.join(root, '.venv', 'bin', 'python'));
      candidates.add(p.join(root, '.venv', 'bin', 'python3'));
    }
  }
  for (final candidate in candidates) {
    if (File(candidate).existsSync()) return candidate;
  }
  if (Platform.environment['EXAM_TRAINER_REQUIRE_PYTHON'] == '1') {
    throw StateError(
      'EXAM_TRAINER_REQUIRE_PYTHON=1 but no Python interpreter was found. '
      'Set EXAM_TRAINER_PYTHON or PYTHON.',
    );
  }
  return null;
}

/// Recursively compares JSON-like maps/lists with numeric equality.
bool deepJsonEquals(Object? a, Object? b) {
  if (a is num && b is num) return a == b;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      if (!b.containsKey(key)) return false;
      if (!deepJsonEquals(a[key], b[key])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!deepJsonEquals(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}
