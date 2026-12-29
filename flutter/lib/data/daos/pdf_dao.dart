import 'dart:io';

import 'package:path/path.dart' as p;

import '../database.dart';
import '../models/db_models.dart';
import '../repositories.dart';

/// `os.path.abspath(str(path))`.
String absolutePath(String path) => p.normalize(p.absolute(path));

/// `os.path.normcase(os.path.abspath(str(path)))`.
String pathKey(String path) {
  final abs = absolutePath(path);
  return Platform.isWindows ? abs.toLowerCase() : abs;
}

class PdfDao implements PdfRepository {
  PdfDao(this.db);

  final AppDatabase db;

  @override
  Future<int> addPdf({
    required String path,
    required String name,
    required String? sha256,
    required int? size,
    required double? mtime,
    required int qCount,
    int? categoryId,
  }) async {
    final abs = absolutePath(path);
    final key = pathKey(path);
    final ts = db.now();
    return db.inTransaction(() async {
      final row = await db.queryOne('SELECT id FROM pdfs WHERE path_key=?', [
        key,
      ]);
      if (row != null) {
        final id = (row['id']! as num).toInt();
        await db.execute(
          'UPDATE pdfs SET path=?, sha256=?, size=?, mtime=?, q_count=?, '
          'removed=0 WHERE id=?',
          [abs, sha256, size, mtime, qCount, id],
        );
        return id;
      }
      return db.insert(
        'INSERT INTO pdfs(path,path_key,name,category_id,sha256,size,mtime,'
        'q_count,added_at) VALUES(?,?,?,?,?,?,?,?,?)',
        [abs, key, name, categoryId, sha256, size, mtime, qCount, ts],
      );
    });
  }

  @override
  Future<PdfRow?> getPdf(int pdfId) async {
    final row = await db.queryOne(
      'SELECT p.*, c.name AS category FROM pdfs p '
      'LEFT JOIN categories c ON c.id=p.category_id WHERE p.id=?',
      [pdfId],
    );
    return row == null ? null : PdfRow.fromMap(row);
  }

  @override
  Future<PdfRow?> pdfByPath(String path) async {
    final row = await db.queryOne('SELECT * FROM pdfs WHERE path_key=?', [
      pathKey(path),
    ]);
    return row == null ? null : PdfRow.fromMap(row);
  }

  @override
  Future<List<PdfRow>> pdfsBySha(String sha) async {
    final rows = await db.query('SELECT * FROM pdfs WHERE sha256=?', [sha]);
    return [for (final r in rows) PdfRow.fromMap(r)];
  }

  @override
  Future<List<PdfRow>> listPdfs({
    bool includeRemoved = false,
    int? categoryId,
    String? search,
  }) async {
    var sql =
        'SELECT p.*, c.name AS category FROM pdfs p '
        'LEFT JOIN categories c ON c.id=p.category_id WHERE 1=1';
    final args = <Object?>[];
    if (!includeRemoved) sql += ' AND p.removed=0';
    if (categoryId == 0) {
      sql += ' AND p.category_id IS NULL';
    } else if (categoryId != null) {
      sql += ' AND p.category_id=?';
      args.add(categoryId);
    }
    if (search != null && search.isNotEmpty) {
      sql += ' AND p.name LIKE ?';
      args.add('%$search%');
    }
    sql += ' ORDER BY p.name COLLATE NOCASE';
    final rows = await db.query(sql, args);
    return [for (final r in rows) PdfRow.fromMap(r)];
  }

  @override
  Future<List<PdfRow>> recentPdfs({int limit = 5}) async {
    final rows = await db.query(
      'SELECT p.*, c.name AS category FROM pdfs p '
      'LEFT JOIN categories c ON c.id=p.category_id '
      'WHERE p.removed=0 AND p.last_opened IS NOT NULL '
      'ORDER BY p.last_opened DESC LIMIT ?',
      [limit],
    );
    return [for (final r in rows) PdfRow.fromMap(r)];
  }

  static const Object _unset = Object();

  @override
  Future<void> updatePdf(
    int pdfId, {
    Object? path = _unset,
    Object? name = _unset,
    Object? categoryId = _unset,
    Object? sha256 = _unset,
    Object? size = _unset,
    Object? mtime = _unset,
    Object? qCount = _unset,
    Object? lastOpened = _unset,
    Object? removed = _unset,
  }) async {
    final sets = <String>[];
    final args = <Object?>[];
    void add(String field, Object? value) {
      sets.add('$field=?');
      args.add(value);
    }

    if (!identical(path, _unset)) {
      final abs = path == null ? null : absolutePath(path as String);
      add('path', abs);
      add('path_key', abs == null ? null : pathKey(abs));
    }
    if (!identical(name, _unset)) add('name', name);
    if (!identical(categoryId, _unset)) add('category_id', categoryId);
    if (!identical(sha256, _unset)) add('sha256', sha256);
    if (!identical(size, _unset)) add('size', size);
    if (!identical(mtime, _unset)) add('mtime', mtime);
    if (!identical(qCount, _unset)) add('q_count', qCount);
    if (!identical(lastOpened, _unset)) add('last_opened', lastOpened);
    if (!identical(removed, _unset)) {
      add('removed', _truthy(removed) ? 1 : 0);
    }
    if (sets.isEmpty) return;
    args.add(pdfId);
    await db.execute('UPDATE pdfs SET ${sets.join(', ')} WHERE id=?', args);
  }

  @override
  Future<void> removePdf(int pdfId) async {
    await db.execute('UPDATE pdfs SET removed=1 WHERE id=?', [pdfId]);
  }

  bool _truthy(Object? value) {
    if (value == null) return false;
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) return value.isNotEmpty;
    return true;
  }
}
