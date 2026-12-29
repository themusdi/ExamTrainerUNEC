import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/config.dart';
import '../ui/dialogs/help_dialog.dart';
import '../ui/keyboard/app_shortcuts.dart';
import '../ui/screens/import_feedback.dart';
import '../ui/theme/app_theme.dart';
import 'app_router.dart';
import 'app_scope.dart';
import 'app_state.dart';
import 'routes.dart';

/// Counts open popup routes (dialogs, bottom sheets, menus) so global Escape can
/// tell whether a modal is open without relying on the route stack depth.
class _ModalRouteObserver extends NavigatorObserver {
  int openModals = 0;

  void _add(Route<dynamic>? route) {
    if (route is PopupRoute) openModals++;
  }

  void _remove(Route<dynamic>? route) {
    if (route is PopupRoute && openModals > 0) openModals--;
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _add(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _remove(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _remove(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _remove(oldRoute);
    _add(newRoute);
  }
}

/// Root widget: binds [AppState] to the Material theme, routes and global keyboard shortcuts.
class ExamTrainerApp extends StatefulWidget {
  const ExamTrainerApp({super.key, required this.state, this.legacyFilePath});

  final AppState state;

  /// Last PDF from a one-time v1 settings import; imported after 900 ms (Python
  /// `App.__init__`), when the file still exists.
  final String? legacyFilePath;

  @override
  State<ExamTrainerApp> createState() => _ExamTrainerAppState();
}

class _ExamTrainerAppState extends State<ExamTrainerApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final _ModalRouteObserver _modalObserver = _ModalRouteObserver();
  Timer? _helpTimer;
  Timer? _legacyTimer;

  @override
  void initState() {
    super.initState();
    _scheduleStartup();
  }

  @override
  void dispose() {
    _helpTimer?.cancel();
    _legacyTimer?.cancel();
    super.dispose();
  }

  /// First-run guide after 500 ms and the legacy v1 PDF import after 900 ms
  /// (`ui/app.py::__init__`). `seen_help` is written before the timer fires.
  void _scheduleStartup() {
    final settings = widget.state.settings;
    if (settings != null && !settings.seenHelp) {
      unawaited(settings.set('seen_help', true));
      _helpTimer = Timer(const Duration(milliseconds: 500), () {
        if (mounted) _showHelp();
      });
    }
    final legacy = widget.legacyFilePath;
    if (legacy != null && legacy.isNotEmpty && File(legacy).existsSync()) {
      _legacyTimer = Timer(const Duration(milliseconds: 900), () {
        unawaited(_importLegacyFile(legacy));
      });
    }
  }

  Future<void> _importLegacyFile(String path) async {
    final imports = widget.state.importService;
    if (imports == null) return;
    try {
      final outcome = await imports.importPaths(<String>[path]);
      if (!mounted) return;
      final context = _navigatorKey.currentContext;
      if (context == null || !context.mounted) return;
      await showImportOutcome(context, outcome);
    } catch (_) {
      // A failed one-time auto-import must not break startup; the PDF stays in the library
      // untouched and can still be added from Library or New exam.
    }
  }

  void _showHelp() {
    final context = _navigatorKey.currentContext;
    if (context != null) {
      showHelpDialog(context);
    }
  }

  void _toggleFullscreen() {
    unawaited(widget.state.toggleFullscreen());
  }

  Map<ShortcutActivator, VoidCallback> _shortcuts() {
    final state = widget.state;
    return buildGlobalShortcuts(
      onHelp: _showHelp,
      onToggleTheme: state.toggleTheme,
      onToggleFullscreen: _toggleFullscreen,
      onFontIncrease: () => state.setFontSize(state.fontSize + 1),
      onFontDecrease: () => state.setFontSize(state.fontSize - 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final state = widget.state;
        return AppScope(
          state: state,
          child: MaterialApp(
            title: AppConfig.appName,
            debugShowCheckedModeBanner: false,
            navigatorKey: _navigatorKey,
            navigatorObservers: [_modalObserver],
            theme: buildAppTheme(
              brightness: Brightness.light,
              fontBaseSize: state.fontSize.toDouble(),
            ),
            darkTheme: buildAppTheme(
              brightness: Brightness.dark,
              fontBaseSize: state.fontSize.toDouble(),
            ),
            themeMode: state.isDark ? ThemeMode.dark : ThemeMode.light,
            themeAnimationDuration: Duration.zero,
            initialRoute: AppRoutes.home,
            onGenerateRoute: onGenerateAppRoute,
            builder: (context, child) {
              final media = MediaQuery.of(context);
              // System text scale is honoured up to 2.0 (RESPONSIVE_UI_SPEC.md section 1.6).
              final clamped = media.copyWith(
                textScaler: media.textScaler.clamp(maxScaleFactor: 2.0),
              );
              return CallbackShortcuts(
                bindings: _shortcuts(),
                child: Focus(
                  autofocus: true,
                  skipTraversal: true,
                  onKeyEvent: (node, event) {
                    // Escape leaves fullscreen on desktop (ui/app.py::_key). Dialogs handle
                    // Escape themselves first, so this only fires when no modal is open.
                    final navigator = _navigatorKey.currentState;
                    if (event is KeyDownEvent &&
                        event.logicalKey == LogicalKeyboardKey.escape &&
                        widget.state.fullscreen &&
                        navigator != null &&
                        _modalObserver.openModals == 0) {
                      unawaited(widget.state.exitFullscreen());
                      return KeyEventResult.handled;
                    }
                    return KeyEventResult.ignored;
                  },
                  child: MediaQuery(
                    data: clamped,
                    child: child ?? const SizedBox.shrink(),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
