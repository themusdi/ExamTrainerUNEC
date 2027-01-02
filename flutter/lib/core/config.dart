/// Application-wide constants and data locations. Mirrors `config.py`.
library;

import 'dart:io';

import 'package:path/path.dart' as p;

class AppConfig {
  const AppConfig._();

  static const String appName = 'Exam Trainer';
  static const String appVersion = '3.0.0';

  /// Bump when PDF parsing changes -> invalidates the parse cache.
  static const int parserVersion = 2;

  static const int minFontSize = 9;
  static const int maxFontSize = 20;
  static const int defaultFontSize = 12;

  /// Settings keys and their default values, identical to `config.DEFAULT_SETTINGS`.
  static const Map<String, Object?> defaultSettings = <String, Object?>{
    'theme': 'light',
    'font_size': defaultFontSize,
    'fullscreen_exams': false,
    'confirm_finish': true,
    'default_mode': 'standard',
    'default_count': 30,
    'default_shuffle': false,
    'autosave_sessions': true,
    'seen_help': false,
    'last_pdf_id': null,
    'last_range': '',
    'legacy_imported': false,
  };
}

/// Result of resolving the per-user data folder (port of `config.data_dir`).
///
/// All arguments are injectable so every platform branch can be tested without
/// changing real environment variables or files outside a temporary folder.
String resolveDataDir({
  Map<String, String>? environment,
  String? platform,
  String? homeDir,
  String? appDir,
  bool? portableFlagExists,
  bool? legacyMacDirExists,
  String? appSupportDir,
}) {
  final env = environment ?? Platform.environment;
  final os = platform ?? currentPlatformName();
  final home = homeDir ?? env['HOME'] ?? env['USERPROFILE'] ?? '';
  final root = appDir ?? Directory.current.path;

  final override = env['EXAM_TRAINER_DATA'];
  if (override != null && override.isNotEmpty) {
    return p.normalize(p.absolute(override));
  }
  final portable =
      portableFlagExists ?? File(p.join(root, 'portable.flag')).existsSync();
  if (portable) return p.normalize(p.join(root, 'data'));

  switch (os) {
    case 'windows':
      final appData = env['APPDATA'];
      final base = (appData != null && appData.isNotEmpty) ? appData : home;
      return p.join(base, 'ExamTrainer');
    case 'macos':
      final modern = p.join(
        home,
        'Library',
        'Application Support',
        'ExamTrainer',
      );
      final old = p.join(home, '.local', 'share', 'ExamTrainer');
      final oldExists = legacyMacDirExists ?? Directory(old).existsSync();
      final modernExists = Directory(modern).existsSync();
      if (oldExists && !modernExists) return old;
      return modern;
    case 'android':
    case 'ios':
      if (appSupportDir != null && appSupportDir.isNotEmpty) {
        return p.join(appSupportDir, 'ExamTrainer');
      }
      // Callers on mobile resolve the directory with path_provider and pass it
      // explicitly; this fallback keeps the function total for tests.
      return p.join(home, 'ExamTrainer');
    default:
      final base = env['XDG_DATA_HOME'];
      final rootDir = (base != null && base.isNotEmpty)
          ? base
          : p.join(home, '.local', 'share');
      return p.join(rootDir, 'ExamTrainer');
  }
}

/// Current operating system in the naming used by [resolveDataDir].
String currentPlatformName() {
  if (Platform.isWindows) return 'windows';
  if (Platform.isMacOS) return 'macos';
  if (Platform.isAndroid) return 'android';
  if (Platform.isIOS) return 'ios';
  return 'linux';
}

/// Legacy v1 settings file location (`~/.exam_trainer.json`).
String legacyConfigPath({Map<String, String>? environment, String? homeDir}) {
  final env = environment ?? Platform.environment;
  final home = homeDir ?? env['HOME'] ?? env['USERPROFILE'] ?? '';
  return p.join(home, '.exam_trainer.json');
}

/// Data folder layout matching Python `config.Paths`.
class AppPaths {
  AppPaths(this.base, {bool create = true}) {
    if (create) ensureDirectories();
  }

  final String base;

  String get dbPath => p.join(base, 'exam_trainer.db');
  String get cacheDir => p.join(base, 'cache');
  String get backupsDir => p.join(base, 'backups');

  /// App-owned PDF copies on Android/iOS (R-16). Created on first import.
  String get pdfsDir => p.join(base, 'pdfs');

  void ensureDirectories() {
    Directory(base).createSync(recursive: true);
    Directory(cacheDir).createSync(recursive: true);
    Directory(backupsDir).createSync(recursive: true);
  }

  /// Paths for the current platform. Desktop paths are pure; mobile callers
  /// pass the application-support directory obtained from path_provider.
  factory AppPaths.forCurrentPlatform({
    Map<String, String>? environment,
    String? appSupportDir,
    String? appDir,
  }) {
    final base = resolveDataDir(
      environment: environment,
      appSupportDir: appSupportDir,
      appDir: appDir,
    );
    return AppPaths(base);
  }
}
