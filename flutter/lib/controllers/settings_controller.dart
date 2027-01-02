/// State and actions for the Settings screen (`ui/settings_screen.py`).
///
/// Appearance goes through [AppState] so the theme and font size change immediately and are
/// persisted. The remaining preferences use the same SQLite `settings` keys and defaults as
/// Python. Data actions call the database backup/clear methods and the platform folder opener.
library;

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../app/app_state.dart';
import '../data/database.dart';
import '../data/models/exam_models.dart';
import '../services/platform_service.dart';
import '../services/settings_service.dart';
import '../services/update_service.dart';

class SettingsController extends ChangeNotifier {
  SettingsController({required this.state, PlatformService? platformService})
    : _platform = platformService ?? state.platformService;

  final AppState state;
  final PlatformService _platform;

  SettingsService? get settings => state.settings;
  AppDatabase? get db => state.database;

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // ---------------------------------------------------------------- appearance
  String get theme => state.theme;
  int get fontSize => state.fontSize;

  void setTheme(String name) => state.setTheme(name);
  bool setFontSize(num size) => state.setFontSize(size);

  // ---------------------------------------------------------------- exams
  bool get fullscreenExams => settings?.fullscreenExams ?? false;
  bool get confirmFinish => settings?.confirmFinish ?? true;
  bool get autosaveSessions => settings?.autosaveSessions ?? true;
  bool get defaultShuffle => settings?.defaultShuffle ?? false;

  String get defaultMode {
    final mode = settings?.defaultMode ?? 'standard';
    return modeOrder.contains(mode) ? mode : 'standard';
  }

  /// Stored default question count. Invalid stored values fall back to the Python default (30);
  /// the screen also rejects invalid input and restores this value.
  int get defaultCount {
    final value = settings?.defaultCount ?? 30;
    return value >= 1 ? value : 30;
  }

  Future<void> setBool(String key, bool value) async {
    await settings?.set(key, value);
    _notify();
  }

  Future<void> setDefaultMode(String mode) async {
    if (!modeOrder.contains(mode)) return;
    await settings?.set('default_mode', mode);
    _notify();
  }

  /// Parses and stores the default question count.
  ///
  /// Python `_count` accepts whole numbers from 1 upward and reverts anything else on focus
  /// out; the spinbox range in the Python screen is 1–9999, so values outside it are rejected
  /// here as well. Returns false when [raw] was invalid (nothing is stored).
  Future<bool> setDefaultCountText(String raw) async {
    final text = raw.trim();
    final value = int.tryParse(text);
    if (value == null || value < 1 || value > 9999) {
      _notify();
      return false;
    }
    if (settings != null && settings!.defaultCount == value) {
      _notify();
      return true;
    }
    await settings?.set('default_count', value);
    _notify();
    return true;
  }

  // ---------------------------------------------------------------- data
  /// Base data folder (`App.paths.base`): the folder that holds `exam_trainer.db`, `cache/`
  /// and `backups/`.
  String? get dataDir {
    final database = db;
    if (database != null) return database.dbFile.parent.path;
    final library = state.library;
    if (library != null) return p.dirname(library.cacheDir);
    return null;
  }

  String? _statusMessage;
  String? get statusMessage => _statusMessage;

  bool _statusIsError = false;
  bool get statusIsError => _statusIsError;

  void _setStatus(String message, {required bool error}) {
    _statusMessage = message;
    _statusIsError = error;
    _notify();
  }

  Future<void> backupNow() async {
    final database = db;
    if (database == null) {
      _setStatus('Backup failed: no database is open', error: true);
      return;
    }
    try {
      final path = await database.backup(tag: 'manual');
      _setStatus('Backup saved: ${p.basename(path)}', error: false);
    } catch (e) {
      _setStatus('Backup failed: $e', error: true);
    }
  }

  /// Opens the data folder with the platform helper. Returns null on success, otherwise the
  /// error so the screen can show Python's `Data folder` info box with the path.
  Future<Object?> openDataFolder() async {
    final path = dataDir;
    if (path == null) return StateError('No data folder is available.');
    try {
      await _platform.openFolder(path);
      return null;
    } catch (e) {
      return e;
    }
  }

  /// Clears every exam (Python double confirmation happens in the screen first).
  ///
  /// `ExamsDao.clearHistory` writes the `before-clear-history` backup first and deletes
  /// `exam_answers` + `exams` in one transaction; notes, bookmarks and mistake lists stay.
  Future<void> clearHistory() async {
    final database = db;
    if (database == null) {
      _setStatus('Clear failed: no database is open', error: true);
      return;
    }
    try {
      await database.examsDao.clearHistory();
      _setStatus(
        'Exam history cleared. A backup was saved in the backup folder.',
        error: false,
      );
    } catch (e) {
      _setStatus('Clear failed: $e', error: true);
    }
  }

  // ---------------------------------------------------------------- updates
  UpdateCheckResult? get updateResult => state.latestUpdate;
  String get currentVersion => state.updates.currentVersion.toString();
  bool get checkingUpdates => _checkingUpdates;
  bool _checkingUpdates = false;

  /// Manual "Check for updates" action. Never throws.
  Future<UpdateCheckResult?> checkForUpdates() async {
    if (_checkingUpdates) return state.latestUpdate;
    _checkingUpdates = true;
    _notify();
    try {
      return await state.checkForUpdates(manual: true);
    } finally {
      _checkingUpdates = false;
      _notify();
    }
  }

  Future<bool> openUpdateUrl(String url) => state.updates.openUrl(url);
}
