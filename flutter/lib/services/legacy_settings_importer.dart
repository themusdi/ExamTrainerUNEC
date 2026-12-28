/// One-time import of Exam Trainer 1.x settings from `~/.exam_trainer.json`,
/// ported from `ui/app.py::_import_legacy_settings`.
///
/// The legacy file is only read, never modified or deleted.
library;

import 'dart:convert';
import 'dart:io';

import 'settings_service.dart';

class LegacyImportResult {
  const LegacyImportResult({
    required this.imported,
    required this.skipped,
    this.legacyFile,
  });

  /// True when the legacy file was read and the mapping ran this time.
  final bool imported;

  /// True when `legacy_imported` was already set (nothing read).
  final bool skipped;

  /// Raw `file` value from the legacy file (may be null or non-string).
  final Object? legacyFile;

  String? get legacyFilePath =>
      legacyFile is String ? legacyFile! as String : null;
}

bool _pyTruthy(Object? v) {
  if (v == null) return false;
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) return v.isNotEmpty;
  if (v is List) return v.isNotEmpty;
  if (v is Map) return v.isNotEmpty;
  return true;
}

int _pyInt(Object? v) {
  if (v is bool) return v ? 1 : 0;
  if (v is int) return v;
  if (v is double) return v.truncate();
  if (v is String) {
    // Python int('12.0') raises ValueError; only integer strings convert.
    final n = int.tryParse(v.trim());
    if (n != null) return n;
  }
  throw const FormatException('Not an integer');
}

String _pyStr(Object? v) {
  if (v is String) return v;
  if (v is bool) return v ? 'True' : 'False';
  if (v == null) return 'None';
  if (v is List) {
    return '[${v.map((e) => e is String ? "'$e'" : _pyStr(e)).join(', ')}]';
  }
  if (v is Map) {
    return '{${v.entries.map((e) => "'${e.key}': ${e.value is String ? "'${e.value}'" : _pyStr(e.value)}").join(', ')}}';
  }
  return v.toString();
}

/// Imports the legacy file if present. Sets `legacy_imported` even when the
/// file is missing or invalid, exactly like the Python app.
Future<LegacyImportResult> importLegacySettings(
  SettingsService settings, {
  String? legacyPath,
  File? legacyFile,
}) async {
  if (_pyTruthy(settings.get('legacy_imported'))) {
    return const LegacyImportResult(imported: false, skipped: true);
  }
  final path = legacyFile?.path ?? legacyPath;
  Object? old;
  if (legacyFile != null) {
    try {
      old = jsonDecode(await legacyFile.readAsString(encoding: utf8));
    } catch (_) {
      old = null;
    }
  } else if (path != null) {
    final file = File(path);
    if (await file.exists()) {
      try {
        old = jsonDecode(await file.readAsString(encoding: utf8));
      } catch (_) {
        old = null;
      }
    }
  }
  Object? legacyFilePathValue;
  if (old is Map) {
    final map = old.cast<Object?, Object?>();
    if (map.containsKey('dark')) {
      try {
        await settings.set('theme', _pyTruthy(map['dark']) ? 'dark' : 'light');
      } catch (_) {}
    }
    if (map.containsKey('count')) {
      try {
        await settings.set('default_count', _pyInt(map['count']));
      } catch (_) {}
    }
    if (map.containsKey('shuffle')) {
      try {
        await settings.set('default_shuffle', _pyTruthy(map['shuffle']));
      } catch (_) {}
    }
    if (map.containsKey('range')) {
      try {
        await settings.set('last_range', _pyStr(map['range']));
      } catch (_) {}
    }
    if (map.containsKey('seen_help')) {
      try {
        await settings.set('seen_help', _pyTruthy(map['seen_help']));
      } catch (_) {}
    }
    if (_pyTruthy(map['practice'])) {
      await settings.set('default_mode', 'practice');
    }
    legacyFilePathValue = map['file'];
  } else if (old != null) {
    // A valid legacy JSON value that is not an object: Python leaves
    // `_legacy_file` as None and still marks the import done.
  }
  await settings.set('legacy_imported', true);
  return LegacyImportResult(
    imported: true,
    skipped: false,
    legacyFile: legacyFilePathValue,
  );
}
