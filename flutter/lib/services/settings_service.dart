/// Persistent application settings (`ui/app.py::Settings`).
///
/// Defaults from `config.DEFAULT_SETTINGS` are merged with every row in the
/// `settings` table. Unknown keys read from the database stay in the cache and
/// are never discarded; invalid JSON rows remain in the file untouched.
library;

import '../core/config.dart';
import '../data/database.dart';

class SettingsService {
  SettingsService(this.db);

  final AppDatabase db;
  final Map<String, Object?> _cache = Map.of(AppConfig.defaultSettings);

  /// Load the stored values over the defaults. Call before normal use.
  Future<void> reload() async {
    _cache
      ..clear()
      ..addAll(AppConfig.defaultSettings);
    final stored = await db.settingsDao.allSettings();
    _cache.addAll(stored);
  }

  /// Create and load a service in one step.
  static Future<SettingsService> open(AppDatabase db) async {
    final s = SettingsService(db);
    await s.reload();
    return s;
  }

  /// In-memory snapshot of the merged settings (defaults + stored + unknown).
  Map<String, Object?> get values => Map.unmodifiable(_cache);

  /// Python `Settings.get`: stored/default value, or [fallback] when unknown.
  Object? get(String key, {Object? fallback}) {
    if (_cache.containsKey(key)) return _cache[key];
    if (AppConfig.defaultSettings.containsKey(key)) {
      return AppConfig.defaultSettings[key];
    }
    return fallback;
  }

  /// Persist [value] as Python-compatible JSON and update the cache.
  Future<void> set(String key, Object? value) async {
    await db.settingsDao.setSetting(key, value);
    _cache[key] = value;
  }

  // Typed shortcuts used by the UI layer. They only read stored values.
  String get theme {
    final v = get('theme');
    return v == 'dark' ? 'dark' : 'light';
  }

  int get fontSize {
    final v = get('font_size');
    if (v is num) {
      return v.round().clamp(AppConfig.minFontSize, AppConfig.maxFontSize);
    }
    return AppConfig.defaultFontSize;
  }

  bool get fullscreenExams => _bool('fullscreen_exams');
  bool get confirmFinish => _bool('confirm_finish');
  String get defaultMode {
    final v = get('default_mode');
    return v is String ? v : 'standard';
  }

  int get defaultCount {
    final v = get('default_count');
    return v is num ? v.toInt() : 30;
  }

  bool get defaultShuffle => _bool('default_shuffle');
  bool get autosaveSessions => _bool('autosave_sessions');
  bool get seenHelp => _bool('seen_help');
  int? get lastPdfId {
    final v = get('last_pdf_id');
    return v is num ? v.toInt() : null;
  }

  String get lastRange {
    final v = get('last_range');
    return v is String ? v : '';
  }

  bool get legacyImported => _bool('legacy_imported');

  bool _bool(String key) {
    final v = get(key);
    if (v is bool) return v;
    if (v is num) return v != 0;
    return false;
  }
}
