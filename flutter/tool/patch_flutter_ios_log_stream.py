#!/usr/bin/env python3
"""Apply the flutter/flutter#193142 fix to the installed Flutter 3.50.x tool.

Flutter 3.50 can start an iOS simulator app before its `simctl log stream` is
ready. The log stream then misses the "Dart VM service is listening" line and
`flutter test` waits forever after "Xcode build done."
(flutter/flutter#181771). The fix is flutter/flutter#193142, merged upstream
to master on 2026-10-15; this script applies the same change to the local
Flutter SDK used by CI and removes the cached tool snapshot so the next
`flutter` command rebuilds it.

The script is a no-op when the fix is already present and fails if the
installed `simulators.dart` does not match the expected Flutter 3.50.x text.
Remove this script and its CI step once FLUTTER_VERSION is a Flutter release
that contains flutter/flutter#193142 (`logReader._ready.future` in
`simulators.dart`). The script then reports the fix as already present.
"""
from __future__ import annotations

import argparse
import os
import pathlib
import shutil
import sys

REPLACEMENTS = [
    (
        "  final _logReaders = <IOSApp?, DeviceLogReader>{};",
        "  final _logReaders = <IOSApp?, _IOSSimulatorLogReader>{};",
    ),
    (
        """    ProtocolDiscovery? vmServiceDiscovery;
    if (debuggingOptions.debuggingEnabled) {
      vmServiceDiscovery = ProtocolDiscovery.vmService(
        getLogReader(app: package),
        ipv6: debuggingOptions.ipv6,
        hostPort: debuggingOptions.hostVmServicePort,
        devicePort: debuggingOptions.deviceVmServicePort,
        logger: globals.logger,
      );
    }
""",
        """    ProtocolDiscovery? vmServiceDiscovery;
    if (debuggingOptions.debuggingEnabled) {
      final _IOSSimulatorLogReader logReader = getLogReader(app: package);
      vmServiceDiscovery = ProtocolDiscovery.vmService(
        logReader,
        ipv6: debuggingOptions.ipv6,
        hostPort: debuggingOptions.hostVmServicePort,
        devicePort: debuggingOptions.deviceVmServicePort,
        logger: globals.logger,
      );
      // Launch the app only after the log stream is ready; otherwise the
      // Dart VM Service URL it logs on startup can be missed.
      const warningDelay = Duration(seconds: 30);
      final timer = Timer(warningDelay, () {
        globals.printError(
          'The iOS simulator log stream did not start after ${warningDelay.inSeconds} seconds. '
          'This is taking much longer than expected...',
        );
      });
      await logReader._ready.future;
      timer.cancel();
    }
""",
    ),
    (
        """  @override
  DeviceLogReader getLogReader({covariant IOSApp? app, bool includePastLogs = false}) {
""",
        """  @override
  _IOSSimulatorLogReader getLogReader({covariant IOSApp? app, bool includePastLogs = false}) {
""",
    ),
    (
        """  late final _linesController = StreamController<String>.broadcast(
    onListen: _start,
    onCancel: _stop,
  );

  @override
  @visibleForTesting
  StreamController<String> get linesController => _linesController;
""",
        """  late final _linesController = StreamController<String>.broadcast(
    onListen: _start,
    onCancel: _stop,
  );

  /// Completes once the log stream is ready to deliver events, or has exited.
  ///
  /// `log stream` is ready once it prints its first line (a \"Filtering the log
  /// data using ...\" header).
  ///
  /// Recreated on every listen, since each one starts a new `log stream`.
  var _ready = Completer<void>();

  @override
  @visibleForTesting
  StreamController<String> get linesController => _linesController;
""",
    ),
    (
        """  Future<void> _start() async {
    // Unified logging iOS 11 and greater (introduced in iOS 10).
    if (await device.sdkMajorVersion >= 11) {
      _deviceProcess = await launchDeviceUnifiedLogging(device, _appName);
      _deviceProcess?.stdout.transform(utf8LineDecoder).listen(_onUnifiedLoggingLine);
      _deviceProcess?.stderr.transform(utf8LineDecoder).listen(_onUnifiedLoggingLine);
    } else {
""",
        """  Future<void> _start() async {
    // Use a local so that a previous process exiting late cannot complete it.
    _ready = Completer<void>();
    final Completer<void> ready = _ready;
    // Unified logging iOS 11 and greater (introduced in iOS 10).
    if (await device.sdkMajorVersion >= 11) {
      _deviceProcess = await launchDeviceUnifiedLogging(device, _appName);
      _deviceProcess?.stdout.transform(utf8LineDecoder).listen((String line) {
        if (!ready.isCompleted) {
          ready.complete();
        }
        _onUnifiedLoggingLine(line);
      });
      _deviceProcess?.stderr.transform(utf8LineDecoder).listen(_onUnifiedLoggingLine);
    } else {
""",
    ),
    (
        """      _deviceProcess?.exitCode.whenComplete(() {
        if (_linesController.hasListener) {
          _linesController.close();
        }
      }),
""",
        """      _deviceProcess?.exitCode.whenComplete(() {
        if (!ready.isCompleted) {
          ready.complete();
        }
        if (_linesController.hasListener) {
          _linesController.close();
        }
      }),
""",
    ),
]


def find_sdk_root() -> pathlib.Path:
    env_root = os.environ.get("FLUTTER_ROOT")
    if env_root:
        return pathlib.Path(env_root).resolve()
    exe = shutil.which("flutter")
    if not exe:
        raise SystemExit("flutter executable not found on PATH and FLUTTER_ROOT is not set")
    return pathlib.Path(exe).resolve().parent.parent


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sdk-root", type=pathlib.Path)
    parser.add_argument("--file", type=pathlib.Path, help="patch one file and skip cache removal")
    args = parser.parse_args()

    if args.file:
        sdk: pathlib.Path | None = None
        target = args.file
    else:
        sdk = (args.sdk_root or find_sdk_root()).resolve()
        target = sdk / "packages/flutter_tools/lib/src/ios/simulators.dart"
    if not target.is_file():
        raise SystemExit(f"simulators.dart not found: {target}")

    text = target.read_text(encoding="utf-8")
    if "logReader._ready.future" in text:
        print(f"Flutter iOS simulator log-stream fix is already present: {target}")
        return 0

    for index, (old, new) in enumerate(REPLACEMENTS, start=1):
        count = text.count(old)
        if count != 1:
            raise SystemExit(
                f"Replacement {index} matched {count} times in {target}; expected Flutter 3.50.x source"
            )
        text = text.replace(old, new, 1)

    target.write_text(text, encoding="utf-8")
    removed = []
    if sdk is not None:
        cache = sdk / "bin/cache"
        for name in ("flutter_tools.snapshot", "flutter_tools.stamp"):
            path = cache / name
            if path.exists():
                path.unlink()
                removed.append(str(path))
    print(f"Patched {target}")
    if removed:
        print("Removed cached tool files: " + ", ".join(removed))
    return 0


if __name__ == "__main__":
    sys.exit(main())
