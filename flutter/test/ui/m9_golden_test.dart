import 'package:exam_trainer/app/app.dart';
import 'package:exam_trainer/app/routes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../m5_test_utils.dart';
import '../m8_test_utils.dart';
import '../m9_test_utils.dart';
import 'golden_fonts.dart';
import 'm4_test_utils.dart';

/// Golden coverage for M9: Statistics desktop light and phone dark, Settings desktop light
/// and phone dark. Uses the fixed 2026-12-24 history from [seedM9Stats].
Future<void> _loadAppFonts() => loadGoldenFonts();

Future<void> _pumpGolden(
  WidgetTester tester,
  M5Env env,
  Key boundaryKey, {
  required String route,
  required Size size,
  bool waitForStats = false,
}) async {
  setTestWindow(tester, size: size);
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundaryKey,
      child: ExamTrainerApp(state: env.state),
    ),
  );
  await tester.pump();
  tester
      .state<NavigatorState>(find.byType(Navigator).first)
      .pushReplacementNamed(route);
  await tester.pump();
  if (waitForStats) {
    await waitForM8(
      tester,
      () =>
          find.byKey(const ValueKey('stats-score-chart')).evaluate().isNotEmpty,
      reason: 'golden stats loaded',
    );
  }
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadAppFonts();
  });

  testWidgets('Statistics desktop light golden', (tester) async {
    final env = await createM9StatsEnv(prefix: 'm9_golden_stats_light_');
    addTearDown(env.dispose);
    await seedM9Stats(env);
    const key = ValueKey('m9-stats-light');
    await _pumpGolden(
      tester,
      env,
      key,
      route: AppRoutes.stats,
      size: const Size(1280, 900),
      waitForStats: true,
    );
    expect(find.text('Algebra'), findsWidgets);
    await expectLater(
      find.byKey(key),
      matchesGoldenFile('goldens/m9_stats_desktop_light.png'),
    );
  });

  testWidgets('Statistics phone dark golden', (tester) async {
    final env = await createM9StatsEnv(
      prefix: 'm9_golden_stats_dark_',
      theme: 'dark',
    );
    addTearDown(env.dispose);
    await seedM9Stats(env);
    const key = ValueKey('m9-stats-dark');
    await _pumpGolden(
      tester,
      env,
      key,
      route: AppRoutes.stats,
      size: const Size(390, 844),
      waitForStats: true,
    );
    expect(find.text('Algebra'), findsWidgets);
    await expectLater(
      find.byKey(key),
      matchesGoldenFile('goldens/m9_stats_phone_dark.png'),
    );
  });

  testWidgets('Settings desktop light golden', (tester) async {
    final env = await M5Env.create(
      prefix: 'm9_golden_settings_light_',
      rootDir: '/tmp/exam_trainer_m9_golden_settings_light',
    );
    addTearDown(env.dispose);
    const key = ValueKey('m9-settings-light');
    await _pumpGolden(
      tester,
      env,
      key,
      route: AppRoutes.settings,
      size: const Size(1280, 900),
    );
    expect(find.text('Appearance'), findsOneWidget);
    await expectLater(
      find.byKey(key),
      matchesGoldenFile('goldens/m9_settings_desktop_light.png'),
    );
  });

  testWidgets('Settings phone dark golden', (tester) async {
    final env = await M5Env.create(
      prefix: 'm9_golden_settings_dark_',
      theme: 'dark',
      rootDir: '/tmp/exam_trainer_m9_golden_settings_dark',
    );
    addTearDown(env.dispose);
    const key = ValueKey('m9-settings-dark');
    await _pumpGolden(
      tester,
      env,
      key,
      route: AppRoutes.settings,
      size: const Size(390, 844),
    );
    expect(find.text('Appearance'), findsOneWidget);
    await expectLater(
      find.byKey(key),
      matchesGoldenFile('goldens/m9_settings_phone_dark.png'),
    );
  });
}
