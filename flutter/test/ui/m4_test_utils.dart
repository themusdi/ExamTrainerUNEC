import 'package:exam_trainer/ui/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Sets the logical test window size and text scale; registers tear-down resets.
void setTestWindow(
  WidgetTester tester, {
  Size size = const Size(800, 900),
  double textScale = 1.0,
}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// MaterialApp wrapper with the real light/dark theme and optional width constraint.
Widget m4App({
  required Widget child,
  Brightness brightness = Brightness.light,
  double? width,
  double? height,
  double textScale = 1.0,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(brightness: brightness, fontBaseSize: 12),
    home: Builder(
      builder: (context) {
        Widget body = child;
        if (width != null || height != null) {
          body = SizedBox(width: width, height: height, child: body);
        }
        return MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: Scaffold(body: body),
        );
      },
    ),
  );
}
