import 'dart:convert';
import 'dart:io';

import 'package:exam_trainer/app/app.dart';
import 'package:exam_trainer/app/routes.dart';
import 'package:exam_trainer/controllers/results_controller.dart';
import 'package:exam_trainer/data/models/exam_models.dart';
import 'package:exam_trainer/pdf/question_bank.dart';
import 'package:exam_trainer/services/file_save_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'm5_test_utils.dart';
import 'ui/m4_test_utils.dart';

/// Controllable save dialog for PDF export tests.
class FakeFileSavePicker implements FileSavePicker {
  final List<String?> queue = [];
  final List<Map<String, Object?>> calls = [];
  Object? error;

  void enqueue(String? path) => queue.add(path);

  @override
  Future<String?> pickSavePath({
    required String title,
    required String suggestedName,
    required String typeLabel,
    required List<String> extensions,
    String? defaultExtension,
  }) async {
    calls.add({
      'title': title,
      'suggestedName': suggestedName,
      'typeLabel': typeLabel,
      'extensions': extensions,
      'defaultExtension': defaultExtension,
    });
    final err = error;
    if (err != null) {
      error = null;
      throw err;
    }
    if (queue.isEmpty) return null;
    return queue.removeAt(0);
  }
}

/// Loads a JSON fixture.
Map<String, Object?> readM7Json(String path) =>
    (jsonDecode(File(path).readAsStringSync()) as Map).cast<String, Object?>();

/// Builds the Python reference session from `test/fixtures/results/m7_results_reference.json`:
/// sequential 6-question exam, 3 correct, 2 wrong, 1 unanswered, 2 marked, 12 s duration.
Session referenceResultsSession(QuestionBank bank, {int? pdfId}) {
  final s = Session(
    bank: bank,
    config: ExamConfig(
      pdfId: pdfId ?? bank.pdfId,
      mode: 'sequential',
      pool: const [1, 2, 3, 4, 5, 6],
      count: 6,
    ),
    ids: const [1, 2, 3, 4, 5, 6],
    order: const [
      [0, 1, 2, 3],
      [0, 1, 2, 3],
      [0, 1, 2, 3],
      [0, 1, 2, 3],
      [0, 1, 2, 3],
      [0, 1, 2, 3],
    ],
    ans: const [1, 0, null, 1, 2, 1],
    flags: const [2, 4],
    elapsed: 12.0,
    startedAt: '2026-12-24T12:00:00',
    monotonic: () => 0.0,
    clock: () => DateTime(2026, 12, 24, 12, 0, 0),
  );
  s.finalize();
  return s;
}

/// Pumps the real app and opens the Results screen.
Future<void> pumpResults(
  WidgetTester tester,
  M5Env env, {
  ResultsArgs? args,
  Size size = const Size(1280, 900),
  double textScale = 1.0,
  bool settle = true,
}) async {
  setTestWindow(tester, size: size, textScale: textScale);
  await tester.pumpWidget(ExamTrainerApp(state: env.state));
  await tester.pump();
  tester
      .state<NavigatorState>(find.byType(Navigator).first)
      .pushReplacementNamed(AppRoutes.results, arguments: args);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Taps [finder] and pumps the route/dialog animation without `pumpAndSettle`
/// (safe when a periodic timer or SnackBar is present).
Future<void> tapResults(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

/// Waits for real asynchronous work (file I/O, PDF export) while pumping frames.
Future<void> waitForResults(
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
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

/// Captures clipboard writes made through `SystemChannels.platform`.
List<String> mockClipboard(WidgetTester tester) {
  final writes = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        final args = call.arguments;
        if (args is Map && args['text'] != null) {
          writes.add(args['text'].toString());
        }
        return null;
      }
      if (call.method == 'Clipboard.getData') {
        return {'text': writes.isEmpty ? null : writes.last};
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return writes;
}
