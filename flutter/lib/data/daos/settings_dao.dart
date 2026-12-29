import 'dart:convert';

import '../../core/python_json.dart';
import '../database.dart';
import '../repositories.dart';

/// Settings table access with Python `json.dumps` payload bytes.
class SettingsDao implements SettingsRepository {
  SettingsDao(this.db);

  final AppDatabase db;

  @override
  Future<Object?> getSetting(String key, {Object? defaultValue}) async {
    final row = await db.queryOne('SELECT value FROM settings WHERE key=?', [
      key,
    ]);
    if (row == null) return defaultValue;
    try {
      return jsonDecode(row['value']! as String);
    } on FormatException {
      return defaultValue;
    }
  }

  @override
  Future<void> setSetting(String key, Object? value) async {
    await db.execute(
      'INSERT INTO settings(key,value) VALUES(?,?) '
      'ON CONFLICT(key) DO UPDATE SET value=excluded.value',
      [key, pythonJsonEncode(value)],
    );
  }

  @override
  Future<Map<String, Object?>> allSettings() async {
    final rows = await db.query('SELECT key, value FROM settings');
    final out = <String, Object?>{};
    for (final row in rows) {
      try {
        out[row['key']! as String] = jsonDecode(row['value']! as String);
      } on FormatException {
        // Invalid JSON values are skipped, like Python.
      }
    }
    return out;
  }
}
