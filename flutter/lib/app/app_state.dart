import 'dart:async';

import 'package:flutter/foundation.dart';

import '../controllers/exam_flow_controller.dart';
import '../controllers/task_controller.dart';
import '../core/config.dart';
import '../data/database.dart';
import '../data/models/exam_models.dart';
import '../services/file_save_service.dart';
import '../services/import_service.dart';
import '../services/library_service.dart';
import '../services/platform_service.dart';
import '../services/revision_service.dart';
import '../services/session_service.dart';
import '../services/settings_service.dart';
import '../services/stats_service.dart';
import '../services/update_service.dart';
import '../services/window_service.dart';

/// App-wide state: theme mode, base font size, fullscreen flag, background tasks and the
/// library/exam services used by screens.
///
/// When a [SettingsService] is supplied, changes are written to the SQLite
/// `settings` table (keys `theme` and `font_size`), like the Python app. Passing [database] and
/// [library] enables Home/Setup data and the exam start/resume flow; without them the app still
/// runs with an empty library (used by shell tests and startup fallback).
class AppState extends ChangeNotifier {
  AppState({
    String theme = 'light',
    int fontSize = AppConfig.defaultFontSize,
    this.settings,
    WindowService? windowService,
    TaskController? taskController,
    AppDatabase? database,
    this.library,
    SessionService? sessions,
    StatsService? stats,
    RevisionService? revision,
    ExamFlowController? examFlow,
    PdfImportService? importService,
    PdfFilePicker? filePicker,
    FileSavePicker? fileSavePicker,
    PlatformService? platformService,
    UpdateService? updates,
  }) : _theme = theme == 'dark' ? 'dark' : 'light',
       _fontSize = _clampFontSize(fontSize),
       windowService = windowService ?? const NoopWindowService(),
       platformService = platformService ?? PlatformService(),
       updates = updates ?? UpdateService(settings: settings),
       tasks = taskController ?? TaskController() {
    this.database = database;
    this.sessions =
        sessions ?? (database != null ? SessionService(database) : null);
    this.stats = stats ?? (database != null ? StatsService(database) : null);
    this.revision =
        revision ?? (database != null ? RevisionService(database) : null);
    final resolvedLibrary = library;
    final resolvedSessions = this.sessions;
    if (examFlow != null) {
      this.examFlow = examFlow;
    } else if (database != null &&
        resolvedLibrary != null &&
        resolvedSessions != null) {
      this.examFlow = ExamFlowController(
        db: database,
        library: resolvedLibrary,
        sessions: resolvedSessions,
        settings: settings,
        isFullscreen: () => _fullscreen,
        toggleFullscreen: toggleFullscreen,
        onSessionChanged: (_) => notifyListeners(),
      );
    }
    this.importService =
        importService ??
        (database != null && resolvedLibrary != null
            ? PdfImportService(
                db: database,
                library: resolvedLibrary,
                tasks: tasks,
              )
            : null);
    this.filePicker =
        filePicker ??
        (database != null && resolvedLibrary != null
            ? const FileImportService()
            : null);
    this.fileSavePicker = fileSavePicker ?? const FileSaveService();
  }

  /// Builds state from the values loaded in [settings].
  factory AppState.fromSettings(
    SettingsService settings, {
    AppDatabase? database,
    LibraryService? library,
    SessionService? sessions,
    StatsService? stats,
    RevisionService? revision,
    ExamFlowController? examFlow,
    PdfImportService? importService,
    PdfFilePicker? filePicker,
    FileSavePicker? fileSavePicker,
    WindowService? windowService,
    TaskController? taskController,
    PlatformService? platformService,
    UpdateService? updates,
  }) => AppState(
    theme: settings.theme,
    fontSize: settings.fontSize,
    settings: settings,
    database: database,
    library: library,
    sessions: sessions,
    stats: stats,
    revision: revision,
    examFlow: examFlow,
    importService: importService,
    filePicker: filePicker,
    fileSavePicker: fileSavePicker,
    windowService: windowService,
    taskController: taskController,
    platformService: platformService,
    updates: updates,
  );

  String _theme;
  int _fontSize;
  final SettingsService? settings;
  final WindowService windowService;

  /// Opens the data folder from Settings (injectable for tests).
  final PlatformService platformService;

  /// Checks GitHub Releases for stable updates (never required for startup).
  final UpdateService updates;

  /// Latest update-check result shown in Settings.
  UpdateCheckResult? latestUpdate;

  /// Checks for a stable update. Failures are returned, never thrown.
  Future<UpdateCheckResult?> checkForUpdates({bool manual = false}) async {
    final result = await updates.checkForUpdates(manual: manual);
    if (result != null) {
      latestUpdate = result;
      notifyListeners();
    }
    return result;
  }

  /// Startup check: runs in the background, at most once per day, and never
  /// blocks or interrupts application startup.
  Future<void> checkForUpdatesOnStartup() async {
    try {
      await checkForUpdates();
    } catch (_) {
      // Update checks must never affect normal startup.
    }
  }

  /// App-level background task state (progress strip in the shell).
  final TaskController tasks;

  /// Data layer handles; nullable for the startup fallback and lightweight shell tests.
  AppDatabase? database;
  LibraryService? library;
  SessionService? sessions;
  StatsService? stats;
  RevisionService? revision;
  ExamFlowController? examFlow;
  PdfImportService? importService;
  PdfFilePicker? filePicker;

  /// Save dialog used by export actions (PDF results report).
  FileSavePicker? fileSavePicker;

  bool _fullscreen = false;
  bool _autoFullscreen = false;

  bool get fullscreen => _fullscreen;

  /// True when fullscreen was entered automatically because of `fullscreen_exams`.
  bool get autoFullscreen => _autoFullscreen;

  /// Running/reviewed session handed off to the Exam screen (wired in M6).
  Session? get currentSession => examFlow?.currentSession;

  /// `'light'` or `'dark'`, the same values stored in the `theme` setting.
  String get theme => _theme;

  bool get isDark => _theme == 'dark';

  int get fontSize => _fontSize;

  static int _clampFontSize(num size) {
    return size.round().clamp(AppConfig.minFontSize, AppConfig.maxFontSize);
  }

  void setTheme(String name) {
    final next = name == 'dark' ? 'dark' : 'light';
    if (next == _theme) return;
    _theme = next;
    if (settings != null) unawaited(settings!.set('theme', next));
    notifyListeners();
  }

  void toggleTheme() => setTheme(_theme == 'dark' ? 'light' : 'dark');

  /// Toggles OS fullscreen through [windowService] while keeping the shell state in sync.
  ///
  /// Mirrors `App.toggle_fullscreen`: if the platform refuses, fullscreen falls back to false.
  /// With [auto] true the fullscreen is remembered as automatic and left again when the exam
  /// ends (`_leave_fullscreen_if_auto`).
  Future<void> toggleFullscreen({bool auto = false}) async {
    final next = !_fullscreen;
    try {
      await windowService.setFullscreen(next);
      _fullscreen = next;
      _autoFullscreen = auto && next;
    } catch (_) {
      _fullscreen = false;
      _autoFullscreen = false;
    }
    notifyListeners();
  }

  /// Leaves fullscreen (used by Escape on desktop, like `App._key`).
  Future<void> exitFullscreen() async {
    _autoFullscreen = false;
    if (!_fullscreen) return;
    try {
      await windowService.setFullscreen(false);
    } catch (_) {
      // Ignore: the flag is cleared either way.
    }
    _fullscreen = false;
    notifyListeners();
  }

  /// Leaves fullscreen only when it was entered automatically for an exam
  /// (Python `App._leave_fullscreen_if_auto`).
  Future<void> exitFullscreenIfAuto() async {
    if (_fullscreen && _autoFullscreen) await exitFullscreen();
  }

  /// Clamps to [AppConfig.minFontSize]..[AppConfig.maxFontSize]. Returns true when the value
  /// changed. Mirrors `App.set_font_size`.
  bool setFontSize(num size) {
    final next = _clampFontSize(size);
    if (next == _fontSize) return false;
    _fontSize = next;
    if (settings != null) unawaited(settings!.set('font_size', next));
    notifyListeners();
    return true;
  }

  @override
  void dispose() {
    library?.closeAll();
    tasks.dispose();
    super.dispose();
  }
}
