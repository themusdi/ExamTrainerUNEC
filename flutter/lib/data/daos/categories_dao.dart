import '../../core/result.dart';
import '../database.dart';
import '../models/db_models.dart';
import '../repositories.dart';

class CategoriesDao implements CategoriesRepository {
  CategoriesDao(this.db);

  final AppDatabase db;

  @override
  Future<List<CategoryRow>> listCategories() async {
    final rows = await db.query(
      'SELECT c.id, c.name, '
      '(SELECT COUNT(*) FROM pdfs p WHERE p.category_id=c.id AND p.removed=0) AS n '
      'FROM categories c ORDER BY c.name COLLATE NOCASE',
    );
    return [
      for (final r in rows)
        CategoryRow(
          id: (r['id']! as num).toInt(),
          name: r['name']! as String,
          count: (r['n']! as num).toInt(),
        ),
    ];
  }

  @override
  Future<int> addCategory(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ValueError('The category name cannot be empty.');
    }
    if (trimmed.runes.length > 60) {
      throw const ValueError(
        'The category name is too long (60 characters max).',
      );
    }
    return db.inTransaction(() async {
      await db.execute('INSERT OR IGNORE INTO categories(name) VALUES(?)', [
        trimmed,
      ]);
      final row = await db.queryOne('SELECT id FROM categories WHERE name=?', [
        trimmed,
      ]);
      return (row!['id']! as num).toInt();
    });
  }

  @override
  Future<void> renameCategory(int cid, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ValueError('The category name cannot be empty.');
    }
    final clash = await db.queryOne(
      'SELECT id FROM categories WHERE name=? AND id<>?',
      [trimmed, cid],
    );
    if (clash != null) {
      throw const ValueError('A category with this name already exists.');
    }
    await db.execute('UPDATE categories SET name=? WHERE id=?', [trimmed, cid]);
  }

  @override
  Future<void> deleteCategory(int cid) async {
    await db.inTransaction(() async {
      await db.execute('UPDATE pdfs SET category_id=NULL WHERE category_id=?', [
        cid,
      ]);
      await db.execute('DELETE FROM categories WHERE id=?', [cid]);
    });
  }
}
