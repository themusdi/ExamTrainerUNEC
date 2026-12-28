/// Platform window operations used by the shell (fullscreen, desktop window setup).
///
/// [WindowManagerService] is the real desktop implementation (Linux, Windows,
/// macOS) built on the `window_manager` and `screen_retriever` plugins.
/// [NoopWindowService] is used by tests and on mobile, where fullscreen is not
/// a desktop window operation.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Size;

import 'package:screen_retriever/screen_retriever.dart';
import 'package:window_manager/window_manager.dart';

import '../core/config.dart';

abstract class WindowService {
  Future<void> setFullscreen(bool fullscreen);

  Future<bool> isFullscreen();
}

/// Safe default for tests and mobile, where fullscreen is not a window operation.
class NoopWindowService implements WindowService {
  const NoopWindowService();

  @override
  Future<void> setFullscreen(bool fullscreen) async {}

  @override
  Future<bool> isFullscreen() async => false;
}

/// Real desktop window implementation.
///
/// Initial size 1180x800 and minimum size 600x480 (RESPONSIVE_UI_SPEC.md 1.1),
/// clamped to the primary display's visible work area.
class WindowManagerService implements WindowService {
  const WindowManagerService({
    this.initialSize = const Size(1180, 800),
    this.minimumSize = const Size(600, 480),
  });

  final Size initialSize;
  final Size minimumSize;

  /// Prepares the native window before the first Flutter frame is shown.
  Future<void> initialize() async {
    await windowManager.ensureInitialized();
    var target = initialSize;
    var minSize = minimumSize;
    try {
      final display = await screenRetriever.getPrimaryDisplay();
      final area = display.visibleSize ?? display.size;
      if (area.width > 0 && area.height > 0) {
        target = Size(
          math.min(initialSize.width, area.width),
          math.min(initialSize.height, area.height),
        );
        minSize = Size(
          math.min(minimumSize.width, area.width),
          math.min(minimumSize.height, area.height),
        );
        if (target.width < minSize.width) {
          target = Size(minSize.width, target.height);
        }
        if (target.height < minSize.height) {
          target = Size(target.width, minSize.height);
        }
      }
    } catch (_) {
      // Keep the default size if the display query is unavailable.
    }
    await windowManager.waitUntilReadyToShow(
      WindowOptions(
        size: target,
        minimumSize: minSize,
        center: true,
        title: AppConfig.appName,
        titleBarStyle: TitleBarStyle.normal,
        skipTaskbar: false,
      ),
      () {
        unawaited(_showAndFocus());
      },
    );
  }

  Future<void> _showAndFocus() async {
    try {
      await windowManager.show();
      await windowManager.focus();
    } catch (_) {
      // The window may already be visible if show() is unsupported.
    }
  }

  @override
  Future<void> setFullscreen(bool fullscreen) =>
      windowManager.setFullScreen(fullscreen);

  @override
  Future<bool> isFullscreen() => windowManager.isFullScreen();
}
