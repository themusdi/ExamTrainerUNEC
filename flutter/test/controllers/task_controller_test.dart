import 'package:exam_trainer/app/app_state.dart';
import 'package:exam_trainer/controllers/task_controller.dart';
import 'package:exam_trainer/core/result.dart';
import 'package:exam_trainer/services/task_service.dart';
import 'package:exam_trainer/services/window_service.dart';
import 'package:exam_trainer/ui/shell/task_progress_strip.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/m4_test_utils.dart';

class FakeWindowService implements WindowService {
  final List<bool> calls = [];
  bool fail = false;

  @override
  Future<void> setFullscreen(bool fullscreen) async {
    if (fail) throw StateError('no fullscreen');
    calls.add(fullscreen);
  }

  @override
  Future<bool> isFullscreen() async => calls.isNotEmpty && calls.last;
}

void main() {
  group('TaskService single active task', () {
    test(
      'rejects a second task while one is running and clears busy afterwards',
      () async {
        final service = TaskService();
        final first = service.run<int>(
          work: (progress) async {
            await Future<void>.delayed(const Duration(milliseconds: 30));
            return 1;
          },
        );
        expect(service.isBusy, isTrue);
        expect(
          () => service.run<int>(work: (_) async => 2),
          throwsA(isA<TaskBusyException>()),
        );
        expect(
          () => service.runIsolate<int>(
            op: 'slowProgress',
            decode: (value) => value as int,
          ),
          throwsA(isA<TaskBusyException>()),
        );
        expect(await first.future, 1);
        expect(service.isBusy, isFalse);
        expect(await service.run<int>(work: (_) async => 3).future, 3);
      },
    );
  });

  group('TaskController', () {
    test('tracks progress, label and busy, and clears busy before onDone', () async {
      final controller = TaskController();
      final states = <String>[];
      controller.addListener(
        () => states.add(
          '${controller.busy}:${controller.fraction.toStringAsFixed(2)}:${controller.label}',
        ),
      );
      var doneBusy = true;
      final handle = controller.start<int>(
        label: 'Importing…',
        work: (progress) async {
          await Future<void>.delayed(const Duration(milliseconds: 60));
          progress(0.5, 'Halfway');
          await Future<void>.delayed(const Duration(milliseconds: 60));
          progress(1.0, 'Done step');
          return 42;
        },
        onDone: (_) => doneBusy = controller.busy,
      );
      expect(controller.busy, isTrue);
      expect(controller.label, 'Importing…');
      expect(controller.serviceBusy, isTrue);
      expect(
        () => controller.start<int>(label: 'Second', work: (_) async => 1),
        throwsA(isA<TaskBusyException>()),
      );
      final value = await handle.future;
      expect(value, 42);
      expect(doneBusy, isFalse);
      expect(controller.busy, isFalse);
      expect(controller.serviceBusy, isFalse);
      expect(controller.label, '');
      expect(states.any((s) => s.startsWith('true:0.50:Halfway')), isTrue);
      expect(states.any((s) => s.startsWith('true:1.00:Done step')), isTrue);
      expect(states.last, 'false:0.00:');
    });

    test(
      'cancel ends the busy state and rejects with CancelledError',
      () async {
        final controller = TaskController();
        final handle = controller.start<int>(
          label: 'Working…',
          work: (progress) async {
            for (var i = 0; i < 20; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 10));
              progress(i / 20, 'step $i');
            }
            return 1;
          },
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        controller.cancel();
        await expectLater(handle.future, throwsA(isA<CancelledError>()));
        expect(controller.busy, isFalse);
        expect(controller.serviceBusy, isFalse);
        controller.cancel();
        expect(controller.busy, isFalse);
      },
    );

    test('delivers errors and allows the next task', () async {
      final controller = TaskController();
      Object? error;
      final handle = controller.start<int>(
        label: 'Failing',
        work: (_) async => throw StateError('boom'),
        onError: (e) => error = e,
      );
      await expectLater(handle.future, throwsStateError);
      expect(error, isA<StateError>());
      expect(controller.busy, isFalse);
      final next = controller.start<int>(label: 'Next', work: (_) async => 7);
      expect(await next.future, 7);
    });
  });

  group('TaskProgressStrip', () {
    testWidgets('shows label, progress and Cancel, and cancels the task', (
      tester,
    ) async {
      final controller = TaskController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        m4App(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: TaskProgressStrip(controller: controller),
          ),
        ),
      );
      expect(find.byType(LinearProgressIndicator), findsNothing);
      final handle = controller.start<int>(
        label: 'Importing…',
        work: (progress) async {
          progress(1.0, 'Reading PDF…');
          for (var i = 1; i <= 50; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            progress(i / 50, '');
          }
          return 1;
        },
      );
      await tester.pump();
      expect(find.text('Importing…'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('Reading PDF…'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump();
      await expectLater(handle.future, throwsA(isA<CancelledError>()));
      await tester.pumpAndSettle();
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.text('Cancel'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hides Cancel when the task is not cancellable', (
      tester,
    ) async {
      final controller = TaskController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        m4App(
          child: Column(
            children: [
              const Expanded(child: SizedBox()),
              TaskProgressStrip(controller: controller),
            ],
          ),
        ),
      );
      controller.start<int>(
        label: 'Fixed',
        cancellable: false,
        work: (progress) async {
          await Future<void>.delayed(const Duration(milliseconds: 80));
          return 1;
        },
      );
      await tester.pump();
      expect(find.text('Fixed'), findsOneWidget);
      expect(find.text('Cancel'), findsNothing);
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('does not overflow at 320 px and 2x text', (tester) async {
      setTestWindow(tester, size: const Size(320, 568), textScale: 2.0);
      final controller = TaskController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        m4App(
          width: 320,
          textScale: 2.0,
          child: Column(
            children: [
              const Expanded(child: SizedBox()),
              TaskProgressStrip(controller: controller),
            ],
          ),
        ),
      );
      controller.start<int>(
        label:
            'Opening a very long PDF name that needs wrapping on a phone.pdf…',
        work: (progress) async {
          await Future<void>.delayed(const Duration(milliseconds: 80));
          return 1;
        },
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Cancel'), findsOneWidget);
      controller.cancel();
      await tester.pumpAndSettle();
    });
  });

  group('AppState fullscreen', () {
    test('toggles through the window service and handles failures', () async {
      final window = FakeWindowService();
      final state = AppState(windowService: window);
      addTearDown(state.dispose);
      expect(state.fullscreen, isFalse);
      await state.exitFullscreen();
      expect(window.calls, isEmpty);

      await state.toggleFullscreen();
      expect(state.fullscreen, isTrue);
      expect(window.calls, [true]);

      window.fail = true;
      await state.toggleFullscreen();
      expect(state.fullscreen, isFalse);
      expect(window.calls, [true]);

      window.fail = false;
      await state.toggleFullscreen();
      expect(state.fullscreen, isTrue);
      await state.exitFullscreen();
      expect(state.fullscreen, isFalse);
      expect(window.calls, [true, true, false]);
    });

    test('uses a no-op window service by default', () async {
      final state = AppState();
      addTearDown(state.dispose);
      await state.toggleFullscreen();
      expect(state.fullscreen, isTrue);
      await state.exitFullscreen();
      expect(state.fullscreen, isFalse);
    });
  });
}
