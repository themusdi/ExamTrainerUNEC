import 'package:exam_trainer/app/app.dart';
import 'package:exam_trainer/app/routes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../m5_test_utils.dart';
import 'golden_fonts.dart';
import 'm4_test_utils.dart';

/// Golden coverage for M5: populated Home with an unfinished-exam banner (light)
/// and New exam Setup with a loaded PDF (dark), at a desktop window size.
Future<void> _loadAppFonts() => loadGoldenFonts();

Future<void> _pumpGoldenApp(
  WidgetTester tester,
  M5Env env,
  Key boundaryKey, {
  String? route,
  Size size = const Size(1280, 900),
}) async {
  setTestWindow(tester, size: size);
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundaryKey,
      child: ExamTrainerApp(state: env.state),
    ),
  );
  await tester.pumpAndSettle();
  if (route != null) {
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .pushReplacementNamed(route);
    await tester.pumpAndSettle();
  }
  expect(tester.takeException(), isNull);
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadAppFonts();
  });

  testWidgets(
    'populated Home with unfinished banner matches the light golden',
    (tester) async {
      final env = await M5Env.create(prefix: 'm5_golden_home_');
      addTearDown(env.dispose);
      final pdf = await env.seedPdf(name: 'Algebra', categoryName: 'Math');
      await env.seedQstate(pdf.id, 'fp-1', 1, mistakes: true);
      await env.seedQstate(pdf.id, 'fp-2', 2, mistakes: true, skipped: true);
      await env.seedQstate(pdf.id, 'fp-3', 3, skipped: true);
      await env.db.snapshotDao.saveState({
        'pdf_id': pdf.id,
        'config': {'mode': 'practice', 'pdf_id': pdf.id},
        'ids': [1, 2, 3, 4],
        'order': [
          [0, 1, 2, 3],
          [0, 1, 2, 3],
          [0, 1, 2, 3],
          [0, 1, 2, 3],
        ],
        'ans': [0, 2, null, null],
        'flags': <int>[],
        'remaining': <int>[],
        'elapsed': 42.0,
      });
      await env.seedExam(
        pdfId: pdf.id,
        pdfName: 'Algebra',
        mode: 'standard',
        finishedAt: '2026-12-24T10:30:00',
        n: 10,
        correct: 8,
        wrong: 1,
        unanswered: 1,
        score: 80,
        duration: 125,
      );
      await env.seedExam(
        pdfId: pdf.id,
        pdfName: 'Algebra',
        mode: 'timed',
        finishedAt: '2026-12-23T09:15:00',
        n: 10,
        correct: 5,
        wrong: 5,
        unanswered: 0,
        score: 50,
        duration: 60,
      );

      const key = ValueKey('m5-home-golden');
      await _pumpGoldenApp(tester, env, key);
      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.text('You have an unfinished exam'), findsOneWidget);
      await expectLater(
        find.byKey(key),
        matchesGoldenFile('goldens/m5_home_light.png'),
      );
    },
  );

  testWidgets('Setup with loaded PDF matches the dark golden', (tester) async {
    final env = await M5Env.create(prefix: 'm5_golden_setup_', theme: 'dark');
    addTearDown(env.dispose);
    await env.seedPdf(name: 'Algebra', categoryName: 'Math');
    await env.settings.set('last_range', '1-20');
    await env.settings.set('default_count', 10);
    await env.settings.set('default_mode', 'standard');

    const key = ValueKey('m5-setup-golden');
    await _pumpGoldenApp(tester, env, key, route: AppRoutes.setup);
    expect(find.text('Configure: Standard mode'), findsOneWidget);
    expect(find.text('Pool: 20 questions'), findsOneWidget);
    await expectLater(
      find.byKey(key),
      matchesGoldenFile('goldens/m5_setup_dark.png'),
    );
  });
}
