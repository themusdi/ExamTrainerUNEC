import 'dart:convert';

import '../../core/python_json.dart';
import '../database.dart';
import '../repositories.dart';

class SnapshotDao implements SnapshotRepository {
  SnapshotDao(this.db);

  final AppDatabase db;

  @override
  Future<void> saveState(Object? data) async {
    await db.execute(
      'INSERT INTO session_state(id,data,updated_at) VALUES(1,?,?) '
      'ON CONFLICT(id) DO UPDATE SET data=excluded.data, '
      'updated_at=excluded.updated_at',
      [pythonJsonEncode(data), db.now()],
    );
  }

  @override
  Future<Object?> loadState() async {
    final row = await db.queryOne('SELECT data FROM session_state WHERE id=1');
    if (row == null) return null;
    try {
      return jsonDecode(row['data']! as String);
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> clearState() async {
    await db.execute('DELETE FROM session_state');
  }
}
