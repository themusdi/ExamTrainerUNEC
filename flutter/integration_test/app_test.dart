import 'package:exam_trainer/app/app.dart';
import 'package:exam_trainer/app/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

/// Device/emulator smoke test for M0. Run with:
///   flutter test integration_test/app_test.dart -d DEVICE_ID
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app starts on Home and routes to Settings', (tester) async {
    await tester.pumpWidget(ExamTrainerApp(state: AppState()));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to Exam Trainer'), findsOneWidget);
    expect(find.text('Exam Trainer'), findsWidgets);

    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );
    navigator.pushReplacementNamed('/settings');
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
