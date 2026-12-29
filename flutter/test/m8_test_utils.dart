import 'dart:io';

import 'package:exam_trainer/app/app.dart';
import 'package:exam_trainer/app/routes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'm5_test_utils.dart';
import 'ui/m4_test_utils.dart';

/// Pumps the real app with [env], optionally replacing the route and arguments.
Future<void> pumpM8(
  WidgetTester tester,
  M5Env env, {
  Size size = const Size(1280, 900),
  double textScale = 1.0,
  String? route,
  Object? arguments,
  bool settle = true,
  String? legacyFilePath,
}) async {
  setTestWindow(tester, size: size, textScale: textScale);
  await tester.pumpWidget(
    ExamTrainerApp(state: env.state, legacyFilePath: legacyFilePath),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  if (route != null) {
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .pushReplacementNamed(route, arguments: arguments);
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }
}

/// Pumps frames and real asynchronous work until [condition] is true.
Future<void> waitForM8(
  WidgetTester tester,
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 15),
  String reason = 'condition',
}) async {
  final end = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(end)) {
      final texts = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
          .where((t) => t.isNotEmpty)
          .join(' | ');
      fail('Timed out waiting for $reason. Visible texts: $texts');
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 30));
  }
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

/// Taps a control after scrolling it into view and pumps a short frame sequence.
Future<void> tapM8(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump();
}

/// Creates a copy of a fixture PDF inside the test directory.
String copyFixture(M5Env env, String fixture, String fileName) {
  final path = '${env.dir.path}${Platform.pathSeparator}$fileName';
  File(path)
      .writeAsBytesSync(File(M5Env.fixturePath(fixture)).readAsBytesSync());
  return path;
}

/// Convenience route helper.
Object libraryAddArgs() => const {'add': true};

String get libraryRoute => AppRoutes.library;
String get revisionRoute => AppRoutes.revision;
String get bookmarksRoute => AppRoutes.bookmarks;
String get historyRoute => AppRoutes.history;
