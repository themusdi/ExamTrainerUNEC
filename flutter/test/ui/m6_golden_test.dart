import 'dart:math';

import 'package:exam_trainer/app/app.dart';
import 'package:exam_trainer/app/routes.dart';
import 'package:exam_trainer/controllers/exam_controller.dart';
import 'package:exam_trainer/data/models/exam_models.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../m5_test_utils.dart';
import '../m6_test_utils.dart';
import 'golden_fonts.dart';
import 'm4_test_utils.dart';

/// Golden coverage for M6: desktop Standard exam in light theme, phone Survival
/// game-over in dark theme, and a desktop question with a PDF image.
Future<void> _loadAppFonts() => loadGoldenFonts();

Future<void> _pumpGoldenExam(
  WidgetTester tester,
  M5Env env,
  Key boundaryKey, {
  required Session session,
  double Function()? monotonic,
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
      .pushReplacementNamed(
        AppRoutes.exam,
        arguments: ExamArgs(session: session, monotonic: monotonic),
      );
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

  testWidgets('Standard exam desktop light golden', (tester) async {
    final env = await M5Env.create(prefix: 'm6_golden_std_');
    addTearDown(env.dispose);
    final pdfId = await seedDummyPdf(env, name: 'Calculus');
    final clock = FakeClock(0);
    final bank = syntheticBank(
      pdfId: pdfId,
      count: 4,
      name: 'Calculus',
      stems: [
        'Which statement about the derivative of f(x) = x² at x = 3 is correct?',
        'What is the value of the definite integral of 2x from x = 0 to x = 4?',
        'Which of the following is a solution of the equation 3x − 7 = 11?',
        'If a sequence has first term 2 and common difference 5, what is the fifth term?',
      ],
      optionTexts: [
        ['It is 3', 'It is 6', 'It is 9', 'It does not exist'],
        ['4', '16', '8', '32'],
        ['x = 3', 'x = 6', 'x = 4', 'x = 18'],
        ['17', '22', '27', '25'],
      ],
    );
    await env.seedQstate(
      pdfId,
      bank.fp(2),
      2,
      favorite: true,
      difficult: true,
      note: 'Review the power rule before the retake.',
    );
    final s = makeSession(
      bank,
      clock: clock,
      config: ExamConfig(
        pdfId: pdfId,
        mode: 'standard',
        pool: [1, 2, 3, 4],
        count: 4,
      ),
      markedNumbers: [2],
      rng: Random(11),
    );
    // Standard mode samples questions and shuffles options randomly; pin both
    // so the golden shows a known question with answer/mark state.
    s.ids.setAll(0, [1, 2, 3, 4]);
    s.order.setAll(0, [
      [0, 1, 2, 3],
      [0, 1, 2, 3],
      [0, 1, 2, 3],
      [0, 1, 2, 3],
    ]);
    s.flags
      ..clear()
      ..add(1);
    s.visit(1);
    s.answer(1, 1);

    const key = ValueKey('m6-standard-golden');
    await _pumpGoldenExam(tester, env, key, session: s, monotonic: clock.call);
    expect(find.text('Question 2 / 4'), findsOneWidget);
    expect(find.text('marked'), findsOneWidget);
    expect(
      find.text('Review the power rule before the retake.'),
      findsOneWidget,
    );
    expect(find.text(AppStrings.examFavouriteAction(true)), findsOneWidget);
    expect(find.text(AppStrings.examDifficultAction(true)), findsOneWidget);
    expect(find.text(AppStrings.examNoteAction(true)), findsOneWidget);
    await expectLater(
      find.byKey(key),
      matchesGoldenFile('goldens/m6_exam_standard_light.png'),
    );
  });

  testWidgets('Survival game over phone dark golden', (tester) async {
    final env = await M5Env.create(prefix: 'm6_golden_surv_', theme: 'dark');
    addTearDown(env.dispose);
    final pdfId = await seedDummyPdf(env, name: 'Algebra');
    final clock = FakeClock(0);
    final bank = syntheticBank(pdfId: pdfId, count: 4, name: 'Algebra');
    final s = makeSession(
      bank,
      clock: clock,
      config: ExamConfig(
        pdfId: pdfId,
        mode: 'survival',
        pool: [1, 2, 3, 4],
        count: 4,
        lives: 2,
      ),
      rng: Random(11),
    );
    // Survival samples the pool randomly; pin the order for a stable golden.
    s.ids.setAll(0, [1, 2, 3, 4]);
    for (var i = 0; i < 4; i++) {
      s.order[i] = [0, 1, 2, 3];
    }
    s.visit(0);
    s.answer(0, 0); // wrong
    s.visit(1);
    s.answer(1, 0); // wrong: last life spent
    expect(s.gameOver, isTrue);

    const key = ValueKey('m6-survival-golden');
    await _pumpGoldenExam(
      tester,
      env,
      key,
      session: s,
      monotonic: clock.call,
      size: const Size(390, 844),
    );
    expect(find.byKey(const ValueKey('exam-game-over')), findsOneWidget);
    expect(find.byKey(const ValueKey('exam-hearts')), findsOneWidget);
    expect(find.text('Finish'), findsOneWidget);
    await expectLater(
      find.byKey(key),
      matchesGoldenFile('goldens/m6_exam_survival_dark.png'),
    );
  });

  testWidgets('Question with images desktop light golden', (tester) async {
    final env = await M5Env.create(prefix: 'm6_golden_img_');
    addTearDown(env.dispose);
    final pdf = await env.seedPdf(
      fixture: 'images_formulas.pdf',
      name: 'Formulas',
    );
    final opened = await env.state.examFlow!.openBank(pdf.id);
    final clock = FakeClock(0);
    final s = makeSession(
      opened.bank,
      clock: clock,
      config: ExamConfig(
        pdfId: pdf.id,
        mode: 'sequential',
        pool: [1, 2, 3, 4],
        count: 4,
      ),
    );

    const key = ValueKey('m6-image-golden');
    await _pumpGoldenExam(
      tester,
      env,
      key,
      session: s,
      monotonic: clock.call,
      size: const Size(1024, 768),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(RawImage), findsWidgets);
    expect(find.text('[picture not available]'), findsNothing);
    await expectLater(
      find.byKey(key),
      matchesGoldenFile('goldens/m6_exam_images_light.png'),
    );
  });
}
