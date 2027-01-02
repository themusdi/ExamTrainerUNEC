import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'app/app.dart';
import 'app/app_state.dart';
import 'app/startup_error_app.dart';
import 'core/config.dart';
import 'data/database.dart';
import 'services/import_service.dart';
import 'services/legacy_settings_importer.dart';
import 'services/library_service.dart';
import 'services/settings_service.dart';
import 'services/superwall_service.dart';
import 'services/window_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SuperwallService.configure();
  SuperwallService.startDeepLinkHandling();

  // Desktop window setup must happen before the first frame. A failure here
  // falls back to a normal Flutter window instead of failing startup.
  WindowService windowService = const NoopWindowService();
  if (Platform.isLinux || Platform.isWindows || Platform.isMacOS) {
    const desktopWindow = WindowManagerService();
    try {
      await desktopWindow.initialize();
      windowService = desktopWindow;
    } catch (_) {
      windowService = const NoopWindowService();
    }
  }

  final isMobile = Platform.isAndroid || Platform.isIOS;
  String? legacyFilePath;
  try {
    AppPaths paths;
    if (isMobile) {
      final support = await getApplicationSupportDirectory();
      paths = AppPaths.forCurrentPlatform(appSupportDir: support.path);
    } else {
      paths = AppPaths.forCurrentPlatform(
        appDir: File(Platform.resolvedExecutable).parent.path,
      );
    }
    final db = await AppDatabase.open(
      File(paths.dbPath),
      Directory(paths.backupsDir),
    );
    final settings = await SettingsService.open(db);
    final legacy = await importLegacySettings(
      settings,
      legacyPath: legacyConfigPath(),
    );
    legacyFilePath = legacy.legacyFilePath;
    await db.autoBackup();
    final library = LibraryService(
      db,
      paths.cacheDir,
      importCopyDir: isMobile ? paths.pdfsDir : null,
    );
    final state = AppState.fromSettings(
      settings,
      database: db,
      library: library,
      filePicker: const FileImportService(),
      windowService: windowService,
    );
    runApp(ExamTrainerApp(state: state, legacyFilePath: legacyFilePath));
    // Non-blocking, at most once per day; failures are ignored by design.
    unawaited(state.checkForUpdatesOnStartup());
  } catch (e) {
    // Python shows an error dialog and exits. Show the same failure clearly
    // instead of silently starting with an empty state.
    runApp(StartupErrorApp(message: '$e'));
  }
}
