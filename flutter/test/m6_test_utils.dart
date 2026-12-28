import 'dart:math';

import 'package:exam_trainer/app/app.dart';
import 'package:exam_trainer/app/routes.dart';
import 'package:exam_trainer/controllers/exam_controller.dart';
import 'package:exam_trainer/data/models/exam_models.dart';
import 'package:exam_trainer/pdf/pdf_models.dart';
import 'package:exam_trainer/pdf/question_bank.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'm5_test_utils.dart';
import 'ui/m4_test_utils.dart';

/// Controllable monotonic clock shared by a Session, its ExamController and the timer.
class FakeClock {
  FakeClock([this.now = 0.0]);

  double now;

  double call() => now;

  void advance(double seconds) => now += seconds;
}

/// Builds a text-only [QuestionBank] (no PDF file needed) for fast, deterministic tests.
QuestionBank syntheticBank({
  int count = 6,
  int optionCount = 4,
  int correctIndex = 1,
  int? pdfId = 1,
  String name = 'Sample',
  List<String>? stems,
  List<List<String>>? optionTexts,
}) {
  final questions = <PdfQuestion>[];
  for (var n = 1; n <= count; n++) {
    final stemText = stems != null && stems.length >= n
        ? stems[n - 1]
        : 'Question $n stem text';
    final texts = optionTexts != null && optionTexts.length >= n
        ? optionTexts[n - 1]
        : null;
    final opts = <PdfOption>[];
    for (var o = 0; o < optionCount; o++) {
      final text = texts != null && texts.length > o
          ? texts[o]
          : 'Q$n option $o';
      opts.add(
        PdfOption(
          correct: o == correctIndex,
          items: [
            PdfTextItem(
              page: 0,
              top: n * 100.0 + o,
              bottom: n * 100.0 + o + 10,
              x0: 44,
              x1: 200,
              text: text,
              maxx: 400,
              isOption: true,
            ),
          ],
        ),
      );
    }
    questions.add(
      PdfQuestion(
        num: n,
        stem: [
          PdfTextItem(
            page: 0,
            top: n * 100.0,
            bottom: n * 100.0 + 10,
            x0: 10,
            x1: 200,
            text: stemText,
            maxx: 400,
          ),
        ],
        opts: opts,
      ),
    );
  }
  return QuestionBank(
    path: '/no/such/synthetic.pdf',
    questions: questions,
    pdfId: pdfId,
    name: name,
  );
}

/// Registers a PDF row in the database without parsing a file, so qstate foreign keys and
/// `finish` PDF-name lookups work for synthetic banks.
Future<int> seedDummyPdf(
  M5Env env, {
  String name = 'Sample',
  int qCount = 6,
  String path = '/tmp/synthetic.pdf',
}) async {
  return env.db.insert(
    'INSERT INTO pdfs(path,path_key,name,added_at,q_count) VALUES(?,?,?,?,?)',
    [path, path, name, env.db.now(), qCount],
  );
}

/// Builds a session over [bank] with an injected clock and optional rng.
Session makeSession(
  QuestionBank bank, {
  required FakeClock clock,
  ExamConfig? config,
  Iterable<int> markedNumbers = const [],
  Random? rng,
}) {
  final cfg =
      config ??
      ExamConfig(
        pdfId: bank.pdfId,
        mode: 'sequential',
        pool: List<int>.of(bank.numbers),
        count: min(4, bank.numbers.length),
      );
  return Session.create(
    bank,
    cfg,
    markedNumbers: markedNumbers,
    rng: rng ?? Random(11),
    monotonic: clock.call,
    clock: () => DateTime(2026, 12, 24, 12, 0, 0),
  );
}

/// Pumps the real app and opens the Exam screen for [session] without `pumpAndSettle`
/// (the exam timer is periodic).
Future<void> pumpExam(
  WidgetTester tester,
  M5Env env, {
  required Session session,
  Size size = const Size(1280, 900),
  double textScale = 1.0,
  double Function()? monotonic,
  bool withApp = true,
}) async {
  setTestWindow(tester, size: size, textScale: textScale);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
  await tester.pumpWidget(ExamTrainerApp(state: env.state));
  await tester.pump();
  if (withApp) {
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .pushReplacementNamed(
          AppRoutes.exam,
          arguments: ExamArgs(session: session, monotonic: monotonic),
        );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }
}

/// Taps [finder] and pumps the dialog/route animation without `pumpAndSettle`.
Future<void> tapExam(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump();
}

/// Sends a hardware key and pumps async work.
Future<void> sendExamKey(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool control = false,
}) async {
  if (control) {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  }
  await tester.sendKeyEvent(key);
  if (control) {
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  }
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

/// Clears the periodic exam timer after a test that ends on the Exam screen.
Future<void> disposeExam(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

/// Reads the text of the widget with [key] (the widget itself when it is a [Text], or all
/// descendant [Text] widgets otherwise).
String textOfKey(WidgetTester tester, String key) {
  final root = find.byKey(ValueKey(key));
  final self = tester.widget(root);
  if (self is Text) return self.data ?? '';
  final texts = tester.widgetList<Text>(
    find.descendant(of: root, matching: find.byType(Text)),
  );
  return texts.map((t) => t.data ?? '').join(' ');
}
