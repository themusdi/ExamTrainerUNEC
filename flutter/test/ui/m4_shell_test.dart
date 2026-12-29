import 'package:exam_trainer/app/app.dart';
import 'package:exam_trainer/app/app_state.dart';
import 'package:exam_trainer/app/routes.dart';
import 'package:exam_trainer/core/result.dart';
import 'package:exam_trainer/services/window_service.dart';
import 'package:exam_trainer/ui/keyboard/app_shortcuts.dart';
import 'package:exam_trainer/ui/shell/app_shell.dart';
import 'package:exam_trainer/ui/shell/navigation_destinations.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'm4_test_utils.dart';

Future<AppState> pumpApp(
  WidgetTester tester, {
  required Size size,
  double textScale = 1.0,
  AppState? state,
  String? route,
}) async {
  setTestWindow(tester, size: size, textScale: textScale);
  final appState = state ?? AppState();
  await tester.pumpWidget(ExamTrainerApp(state: appState));
  await tester.pumpAndSettle();
  if (route != null) {
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .pushReplacementNamed(route);
    await tester.pumpAndSettle();
  }
  return appState;
}

Future<void> tapNavDestination(
  WidgetTester tester,
  DestinationInfo info,
) async {
  final size = MediaQuery.sizeOf(tester.element(find.byType(AppShell)));
  if (AppShell.usesBottomBar(size.width, size.height)) {
    if (primaryPhoneDestinations.contains(info.id)) {
      final bar = find.byType(NavigationBar);
      final label = find.descendant(
        of: bar,
        matching: find.text(info.shortLabel),
      );
      await tester.tap(label.first);
      await tester.pumpAndSettle();
    } else {
      await tester.tap(find.text(AppStrings.more).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(info.label));
      await tester.pumpAndSettle();
    }
  } else if (AppShell.usesRail(size.width, size.height)) {
    final rail = find.byKey(AppShell.railKey);
    final label = find.descendant(
      of: rail,
      matching: find.text(info.shortLabel),
    );
    await tester.ensureVisible(label.first);
    await tester.pumpAndSettle();
    await tester.tap(label.first);
    await tester.pumpAndSettle();
  } else {
    final labels = find.text(info.label);
    await tester.tap(labels.first);
    await tester.pumpAndSettle();
  }
  expect(tester.takeException(), isNull, reason: 'navigation to ${info.label}');
}

class FakeWindowService implements WindowService {
  final List<bool> calls = [];
  @override
  Future<void> setFullscreen(bool fullscreen) async => calls.add(fullscreen);
  @override
  Future<bool> isFullscreen() async => calls.isNotEmpty && calls.last;
}

void main() {
  group('navigation reachability at all breakpoints', () {
    testWidgets('phone bottom bar and More sheet reach all 8 destinations', (
      tester,
    ) async {
      for (final size in const [
        Size(320, 568),
        Size(360, 640),
        Size(390, 844),
        Size(480, 800),
        Size(568, 320),
        Size(640, 360),
        Size(740, 360),
      ]) {
        final state = await pumpApp(tester, size: size);
        addTearDown(state.dispose);
        expect(
          find.byType(NavigationBar),
          findsOneWidget,
          reason: 'bottom bar at $size',
        );
        expect(find.byType(NavigationRail), findsNothing);
        for (final id in primaryPhoneDestinations) {
          expect(
            find.descendant(
              of: find.byType(NavigationBar),
              matching: find.text(destinationInfo(id).shortLabel),
            ),
            findsOneWidget,
            reason: '${destinationInfo(id).shortLabel} at $size',
          );
        }
        expect(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text(AppStrings.more),
          ),
          findsOneWidget,
        );
        for (final d in appDestinations) {
          await tapNavDestination(tester, d);
        }
        // More sheet closes after selecting an item.
        expect(find.byType(BottomSheet), findsNothing);
        // Return Home so the next iteration starts fresh.
        await tapNavDestination(tester, destinationInfo(AppDestination.home));
      }
    });

    testWidgets('rail reaches all 8 destinations from 600 to 1199 dp', (
      tester,
    ) async {
      for (final size in const [
        Size(600, 960),
        Size(720, 1280),
        Size(800, 1280),
        Size(800, 900),
        Size(844, 390),
        Size(1024, 768),
      ]) {
        final state = await pumpApp(tester, size: size);
        addTearDown(state.dispose);
        if (!AppShell.usesRail(size.width, size.height)) {
          // W3 short windows use the bottom bar; already covered above.
          expect(find.byType(NavigationBar), findsOneWidget);
          continue;
        }
        final rail = find.byKey(AppShell.railKey);
        expect(rail, findsOneWidget, reason: 'rail at $size');
        if (size.height >= 660) {
          expect(
            find.byType(NavigationRail),
            findsOneWidget,
            reason: 'Material rail at $size',
          );
        } else {
          expect(
            find.byType(NavigationRail),
            findsNothing,
            reason: 'short windows use the scrollable rail at $size',
          );
        }
        for (final d in appDestinations) {
          final label = find.descendant(
            of: rail,
            matching: find.text(d.shortLabel),
          );
          expect(label, findsOneWidget, reason: '${d.label} at $size');
        }
        for (final d in appDestinations) {
          await tapNavDestination(tester, d);
        }
        await tapNavDestination(tester, destinationInfo(AppDestination.home));
      }
    });

    testWidgets('sidebar reaches all 8 destinations at desktop widths', (
      tester,
    ) async {
      for (final size in const [
        Size(1280, 720),
        Size(1280, 800),
        Size(1366, 768),
        Size(1600, 900),
        Size(1920, 1080),
        Size(2560, 1600),
      ]) {
        final state = await pumpApp(tester, size: size);
        addTearDown(state.dispose);
        expect(find.byType(NavigationRail), findsNothing);
        expect(find.byType(NavigationBar), findsNothing);
        expect(find.text(AppStrings.appName), findsWidgets);
        for (final d in appDestinations) {
          expect(
            find.text(d.label),
            findsWidgets,
            reason: '${d.label} at $size',
          );
        }
        for (final d in appDestinations) {
          await tapNavDestination(tester, d);
        }
        await tapNavDestination(tester, destinationInfo(AppDestination.home));
      }
    });
  });

  group('shell responsiveness, scale and themes', () {
    testWidgets('no overflow across sizes, text scales and both themes', (
      tester,
    ) async {
      const sizes = [
        Size(320, 568),
        Size(568, 320),
        Size(600, 960),
        Size(844, 390),
        Size(1280, 720),
        Size(2560, 1600),
      ];
      for (final theme in ['light', 'dark']) {
        for (final scale in [1.0, 1.5, 2.0]) {
          for (final size in sizes) {
            final state = AppState(theme: theme);
            await pumpApp(
              tester,
              size: size,
              textScale: scale,
              state: state,
              route: AppRoutes.history,
            );
            expect(
              tester.takeException(),
              isNull,
              reason: 'overflow at $size scale $scale theme $theme',
            );
            state.dispose();
          }
        }
      }
    });

    testWidgets('phone More sheet fits 320 px at 2x text', (tester) async {
      final state = await pumpApp(
        tester,
        size: const Size(320, 568),
        textScale: 2.0,
      );
      addTearDown(state.dispose);
      await tester.tap(find.text(AppStrings.more).first);
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.bookmarks), findsOneWidget);
      expect(find.text(AppStrings.settings), findsOneWidget);
      expect(tester.takeException(), isNull);
      for (final label in [
        AppStrings.bookmarks,
        AppStrings.history,
        AppStrings.statistics,
        AppStrings.settings,
      ]) {
        final tile = find.ancestor(
          of: find.text(label),
          matching: find.byType(ListTile),
        );
        expect(tester.getSize(tile).height, greaterThanOrEqualTo(48));
      }
    });

    testWidgets('phone navigation destinations meet the 48 dp touch target', (
      tester,
    ) async {
      final state = await pumpApp(tester, size: const Size(360, 640));
      addTearDown(state.dispose);
      final bar = find.byType(NavigationBar);
      for (final dest in tester.widgetList<NavigationDestination>(
        find.descendant(of: bar, matching: find.byType(NavigationDestination)),
      )) {
        expect(dest.label, isNotEmpty);
      }
      final barSize = tester.getSize(bar);
      expect(barSize.height, greaterThanOrEqualTo(48));
      expect(
        tester
            .getSize(find.byWidgetPredicate((w) => w is PopupMenuButton))
            .height,
        greaterThanOrEqualTo(48),
      );
    });
  });

  group('phone overflow menu and fullscreen shortcuts', () {
    testWidgets(
      'phone header collapses actions into overflow menu and they work',
      (tester) async {
        final window = FakeWindowService();
        final state = AppState(windowService: window);
        addTearDown(state.dispose);
        await pumpApp(tester, size: const Size(360, 640), state: state);
        expect(find.byTooltip(AppStrings.helpTooltip), findsNothing);
        expect(find.byTooltip(AppStrings.themeTooltip), findsNothing);
        expect(find.byTooltip('More actions'), findsOneWidget);

        await tester.tap(find.byTooltip('More actions'));
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.helpMenuLabel), findsOneWidget);
        expect(find.text(AppStrings.themeMenuLabel), findsOneWidget);
        expect(find.text(AppStrings.fullscreenMenuLabel), findsOneWidget);
        await tester.tap(find.text(AppStrings.themeMenuLabel));
        await tester.pumpAndSettle();
        expect(state.isDark, isTrue);

        await tester.tap(find.byTooltip('More actions'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(AppStrings.fullscreenMenuLabel));
        await tester.pumpAndSettle();
        expect(window.calls, [true]);
        expect(state.fullscreen, isTrue);

        await tester.tap(find.byTooltip('More actions'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(AppStrings.helpMenuLabel));
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.helpTitle), findsOneWidget);
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('desktop header has Fullscreen, Help and Theme controls', (
      tester,
    ) async {
      final window = FakeWindowService();
      final state = AppState(windowService: window);
      addTearDown(state.dispose);
      await pumpApp(tester, size: const Size(1280, 800), state: state);
      expect(find.text(AppStrings.fullscreenDesktopLabel), findsOneWidget);
      expect(find.text(AppStrings.helpDesktopLabel), findsOneWidget);
      expect(find.text(AppStrings.themeDesktopLabel), findsOneWidget);
      await tester.tap(find.text(AppStrings.fullscreenDesktopLabel));
      await tester.pumpAndSettle();
      expect(window.calls, [true]);
      expect(state.fullscreen, isTrue);

      await tester.tap(find.text(AppStrings.themeDesktopLabel));
      await tester.pumpAndSettle();
      expect(state.isDark, isTrue);

      await tester.tap(find.text(AppStrings.helpDesktopLabel));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.helpTitle), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'F11 toggles fullscreen and Escape leaves it when no modal is open',
      (tester) async {
        final window = FakeWindowService();
        final state = AppState(windowService: window);
        addTearDown(state.dispose);
        await pumpApp(tester, size: const Size(1280, 800), state: state);
        await tester.sendKeyEvent(LogicalKeyboardKey.f11);
        await tester.pumpAndSettle();
        expect(state.fullscreen, isTrue);
        expect(window.calls, [true]);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(state.fullscreen, isFalse);
        expect(window.calls, [true, false]);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Esc closes a dialog instead of leaving fullscreen', (
      tester,
    ) async {
      final window = FakeWindowService();
      final state = AppState(windowService: window);
      addTearDown(state.dispose);
      await pumpApp(tester, size: const Size(1280, 800), state: state);
      await tester.sendKeyEvent(LogicalKeyboardKey.f11);
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.helpDesktopLabel));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.helpTitle), findsNothing);
      expect(state.fullscreen, isTrue);
      expect(window.calls, [true]);
      expect(tester.takeException(), isNull);
    });
  });

  group('shell task strip', () {
    testWidgets('shows task progress and cancels from the shell on a phone', (
      tester,
    ) async {
      final state = AppState();
      addTearDown(state.dispose);
      await pumpApp(tester, size: const Size(320, 568), state: state);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      final handle = state.tasks.start<int>(
        label: 'Importing…',
        work: (progress) async {
          progress(1.0, 'Reading file 1');
          for (var i = 1; i <= 60; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            progress(i / 60, '');
          }
          return 1;
        },
      );
      await tester.pump(const Duration(milliseconds: 5));
      await tester.pump();
      expect(find.text('Reading file 1'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump();
      await expectLater(handle.future, throwsA(isA<CancelledError>()));
      await tester.pumpAndSettle();
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('keyboard guard helper', () {
    testWidgets(
      'character shortcuts are ignored while a text field has focus',
      (tester) async {
        var ran = 0;
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          m4App(
            child: Center(child: TextField(controller: controller)),
          ),
        );
        await tester.tap(find.byType(TextField));
        await tester.pump();
        expect(isEditingText(), isTrue);
        expect(
          runUnlessEditingText(() {
            ran++;
          }),
          isFalse,
        );
        expect(ran, 0);
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump();
        expect(isEditingText(), isFalse);
        expect(
          runUnlessEditingText(() {
            ran++;
          }),
          isTrue,
        );
        expect(ran, 1);
      },
    );
  });
}
