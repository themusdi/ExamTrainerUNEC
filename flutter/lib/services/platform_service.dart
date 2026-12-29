/// Small platform helpers (opening the data folder) with injectable process
/// launchers, ported from `ui/settings_screen.py::open_folder`.
library;

import 'dart:io';

import 'package:flutter/services.dart';

/// Throws [ProcessException] / [FileSystemException] when the folder cannot be
/// opened, so callers can show the path in a fallback dialog/info box.
class PlatformService {
  PlatformService({
    String? platform,
    Future<ProcessResult> Function(String executable, List<String> args)? run,
    this.startfile,
  }) : _platform = platform ?? _currentPlatform,
       _run = run ?? Process.run;

  final String _platform;
  final Future<ProcessResult> Function(String executable, List<String> args)
  _run;
  final Future<void> Function(String path)? startfile;

  static String get _currentPlatform {
    if (Platform.isWindows) return 'windows';
    if (Platform.isMacOS) return 'macos';
    if (Platform.isAndroid) return 'android';
    if (Platform.isIOS) return 'ios';
    return 'linux';
  }

  Future<void> openFolder(String path) async {
    if (_platform == 'android' || _platform == 'ios') {
      throw UnsupportedError(
        'Opening the data folder is not available on this device. '
        'Use the shown path with a file manager.',
      );
    }
    if (_platform == 'windows') {
      if (startfile != null) {
        await startfile!(path);
      } else {
        await Process.start('explorer.exe', [path]);
      }
      return;
    }
    if (_platform == 'macos' && Platform.isMacOS) {
      try {
        await const MethodChannel('exam_trainer/platform')
            .invokeMethod<void>('openFolder', {'path': path});
        return;
      } on MissingPluginException {
        // Fall back to the command-line opener in tests or non-standard builds.
      } on PlatformException catch (e) {
        throw ProcessException('open', [path], e.message ?? e.code, 0);
      }
    }
    final result = await _run(_platform == 'macos' ? 'open' : 'xdg-open', [
      path,
    ]);
    if (result.exitCode != 0) {
      throw ProcessException(
        _platform == 'macos' ? 'open' : 'xdg-open',
        [path],
        '${result.stderr}',
        result.exitCode,
      );
    }
  }
}
