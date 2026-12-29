import 'package:exam_trainer/app/app.dart';
import 'package:exam_trainer/app/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('app starts on Home and the shell navigates to New exam', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(ExamTrainerApp(state: AppState()));
    await tester.pumpAndSettle();

    expect(find.text('Exam Trainer'), findsOneWidget);
    expect(find.text('Welcome to Exam Trainer'), findsOneWidget);
    expect(find.text('New exam'), findsOneWidget);

    await tester.tap(find.text('New exam'));
    await tester.pumpAndSettle();

    expect(
      find.text('Choose a PDF, pick a mode and configure it.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
