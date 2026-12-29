import 'package:exam_trainer/app/app.dart';
import 'package:exam_trainer/app/routes.dart';
import 'package:exam_trainer/controllers/results_controller.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../m5_test_utils.dart';
import '../m6_test_utils.dart';
import '../m7_test_utils.dart';
import 'golden_fonts.dart';
import 'm4_test_utils.dart';

/// Golden coverage for M7: desktop Results in light theme and phone Results in dark theme.
Future<void> _loadAppFonts() => loadGoldenFonts();

Future<void> _pumpGoldenResults(
  WidgetTester tester,
  M5Env env,
  Key boundaryKey, {
  required ResultsArgs args,
  Size size = const Size(1280, 900),
}) async {
  setTestWindow(tester, size: size);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundaryKey,
      child: ExamTrainerApp(state: env.state),
    ),
  );
  await tester.pump();
  tester
      .state<NavigatorState>(find.byType(Navigator).first)
      .pushReplacementNamed(AppRoutes.results, arguments: args);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 100));
  expect(tester.takeException(), isNull);
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadAppFonts();
  });

  testWidgets('Results desktop light golden', (tester) async {
    final env = await M5Env.create(prefix: 'm7_golden_desktop_');
    addTearDown(env.dispose);
    const pdfName = 'Calculus';
    final pdfId = await seedDummyPdf(env, name: pdfName);
    final bank = syntheticBank(
      pdfId: pdfId,
      count: 6,
      name: pdfName,
      correctIndex: 1,
      stems: [
        'Which statement about the derivative of f(x) = x² at x = 3 is correct?',
        'What is the value of the definite integral of 2x from x = 0 to x = 4?',
        'Which of the following is a solution of the equation 3x − 7 = 11?',
        'If a sequence has first term 2 and common difference 5, what is the fifth term?',
        'What is the limit of (sin x) / x as x approaches 0?',
        'Which of these functions is even?',
      ],
      optionTexts: [
        ['It is 3', 'It is 6', 'It is 9', 'It does not exist'],
        ['4', '16', '8', '32'],
        ['x = 3', 'x = 6', 'x = 4', 'x = 18'],
        ['17', '22', '27', '25'],
        ['0', '1', '∞', 'Does not exist'],
        ['f(x) = x³', 'f(x) = cos x', 'f(x) = x² + x', 'f(x) = 2ˣ'],
      ],
    );
    await env.seedQstate(
      pdfId,
      bank.fp(2),
      2,
      favorite: true,
      note: 'Review the power rule before the retake.',
    );
    await env.seedQstate(pdfId, bank.fp(5), 5, difficult: true);
    final s = referenceResultsSession(bank);
    const key = ValueKey('m7-results-desktop-golden');
    await _pumpGoldenResults(tester, env, key, args: ResultsArgs(session: s));
    expect(find.text('3 / 6 correct'), findsOneWidget);
    expect(find.text('Sample  ·  Sequential mode'), findsNothing);
    expect(find.text('Calculus  ·  Sequential mode'), findsOneWidget);
    expect(find.text('All (6)'), findsOneWidget);
    expect(
      find.text('Review the power rule before the retake.'),
      findsOneWidget,
    );
    expect(find.text(AppStrings.resultsPdfSavedInfo), findsNothing);
    await expectLater(
      find.byKey(key),
      matchesGoldenFile('goldens/m7_results_light.png'),
    );
  });

  testWidgets('Results phone dark golden', (tester) async {
    final env = await M5Env.create(prefix: 'm7_golden_phone_', theme: 'dark');
    addTearDown(env.dispose);
    const pdfName = 'Algebra';
    final pdfId = await seedDummyPdf(env, name: pdfName);
    final bank = syntheticBank(
      pdfId: pdfId,
      count: 6,
      name: pdfName,
      correctIndex: 1,
      stems: [
        'If 3x − 7 = 11, what is the value of x?',
        'Which expression is equal to (x + 2)(x − 2)?',
        'What is the slope of the line 2y = 6x + 4?',
        'Solve the system: x + y = 10, x − y = 2.',
        'Which value of x satisfies x² = 49?',
        'What is the value of 2³ + 3²?',
      ],
      optionTexts: [
        ['x = 3', 'x = 6', 'x = 4', 'x = 18'],
        ['x² − 4', 'x² + 4', 'x² − 4x + 4', 'x² + 4x + 4'],
        ['2', '3', '4', '6'],
        ['(6, 4)', '(4, 6)', '(8, 2)', '(7, 3)'],
        ['7 only', '−7 only', '7 and −7', '49 and −49'],
        ['15', '17', '12', '18'],
      ],
    );
    await env.seedQstate(pdfId, bank.fp(2), 2, favorite: true, note: '');
    final s = referenceResultsSession(bank);
    const key = ValueKey('m7-results-phone-golden');
    await _pumpGoldenResults(
      tester,
      env,
      key,
      args: ResultsArgs(session: s),
      size: const Size(390, 844),
    );
    expect(find.text('3 / 6 correct'), findsOneWidget);
    expect(find.text('Algebra  ·  Sequential mode'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    await expectLater(
      find.byKey(key),
      matchesGoldenFile('goldens/m7_results_phone_dark.png'),
    );
  });
}
