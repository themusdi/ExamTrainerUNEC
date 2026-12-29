import 'package:exam_trainer/app/app.dart';
import 'package:exam_trainer/app/app_state.dart';
import 'package:exam_trainer/app/routes.dart';
import 'package:exam_trainer/ui/dialogs/help_content.dart';
import 'package:exam_trainer/ui/shell/app_shell.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<AppState> pumpApp(
  WidgetTester tester, {
  Size size = const Size(1280, 800),
  String? route,
  AppState? state,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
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

void main() {
  group('shell breakpoints', () {
    test('breakpoint helpers follow RESPONSIVE_UI_SPEC.md', () {
      expect(AppShell.usesBottomBar(360, 640), isTrue);
      expect(AppShell.usesBottomBar(599, 900), isTrue);
      expect(AppShell.usesBottomBar(740, 360), isTrue); // short landscape phone
      expect(AppShell.usesRail(600, 960), isTrue);
      expect(AppShell.usesRail(800, 900), isTrue);
      expect(
        AppShell.usesBottomBar(800, 360),
        isTrue,
      ); // W3 short window uses bottom bar in H1
      expect(
        AppShell.usesRail(800, 500),
        isTrue,
      ); // W4 keeps the rail at normal sizes
      expect(AppShell.usesRail(844, 390), isTrue);
      expect(AppShell.usesSidebar(1200), isTrue);
      expect(AppShell.usesSidebar(1600), isTrue);
    });

    testWidgets(
      'phone width shows bottom navigation with all destinations reachable',
      (tester) async {
        final state = await pumpApp(tester, size: const Size(360, 640));
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(find.byType(NavigationRail), findsNothing);
        for (final label in [
          'Home',
          'New exam',
          'Revision',
          'Library',
          'More',
        ]) {
          expect(
            find.text(label),
            findsWidgets,
            reason: 'bottom bar label $label',
          );
        }
        expect(find.text('Home'), findsWidgets);

        await tester.tap(find.text('More'));
        await tester.pumpAndSettle();
        for (final label in [
          'Bookmarks',
          'History',
          'Statistics',
          'Settings',
        ]) {
          expect(
            find.text(label),
            findsOneWidget,
            reason: 'More sheet item $label',
          );
        }

        await tester.tap(find.text('History'));
        await tester.pumpAndSettle();
        expect(
          find.text('Every finished exam. Open one to review your answers.'),
          findsOneWidget,
        );
        expect(state.theme, 'light');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'tablet width shows the navigation rail with all 8 labelled destinations',
      (tester) async {
        await pumpApp(tester, size: const Size(800, 900));
        expect(find.byType(NavigationRail), findsOneWidget);
        expect(find.byType(NavigationBar), findsNothing);
        for (final label in [
          'Home',
          'New exam',
          'Revision',
          'Library',
          'Bookmarks',
          'History',
          'Statistics',
          'Settings',
        ]) {
          expect(find.text(label), findsOneWidget, reason: 'rail label $label');
        }

        await tester.tap(find.text('Bookmarks'));
        await tester.pumpAndSettle();
        expect(find.text('Bookmarks & notes'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('desktop width shows header and sidebar with labels', (
      tester,
    ) async {
      await pumpApp(tester, size: const Size(1280, 800));
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('Exam Trainer'), findsOneWidget);
      expect(find.text('How to use   F1'), findsOneWidget);
      expect(find.text('Dark / Light   F2'), findsOneWidget);
      for (final label in [
        'Home',
        'New exam',
        'Revision',
        'PDF Library',
        'Bookmarks',
        'History',
        'Statistics',
        'Settings',
      ]) {
        expect(
          find.text(label),
          findsOneWidget,
          reason: 'sidebar label $label',
        );
      }
      expect(tester.takeException(), isNull);
    });
  });

  group('theme and font controls (AppState)', () {
    testWidgets('desktop header toggles theme and shows the dark palette', (
      tester,
    ) async {
      final state = await pumpApp(tester, size: const Size(1280, 800));
      await tester.tap(find.text('Dark / Light   F2'));
      await tester.pumpAndSettle();
      expect(state.isDark, isTrue);
      final context = tester.element(find.text('Welcome to Exam Trainer'));
      expect(Theme.of(context).brightness, Brightness.dark);
      await tester.tap(find.text('Dark / Light   F2'));
      await tester.pumpAndSettle();
      expect(state.isDark, isFalse);
    });

    testWidgets('Settings changes theme and font size within 9..20', (
      tester,
    ) async {
      final state = await pumpApp(tester, size: const Size(1280, 800));
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Appearance'), findsOneWidget);
      expect(find.text('12 pt'), findsOneWidget);

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(state.theme, 'dark');

      await tester.tap(find.text('+'));
      await tester.pumpAndSettle();
      expect(state.fontSize, 13);
      expect(find.text('13 pt'), findsOneWidget);

      state.setFontSize(99);
      await tester.pumpAndSettle();
      expect(state.fontSize, 20);
      state.setFontSize(2);
      await tester.pumpAndSettle();
      expect(state.fontSize, 9);
    });

    test('AppState clamps and ignores no-op values', () {
      final state = AppState(theme: 'light', fontSize: 12);
      var notified = 0;
      state.addListener(() => notified++);
      state.setTheme('light');
      expect(notified, 0);
      state.setTheme('dark');
      expect(state.isDark, isTrue);
      expect(notified, 1);
      state.toggleTheme();
      expect(state.theme, 'light');
      expect(state.setFontSize(12), isFalse);
      expect(state.setFontSize(13), isTrue);
      expect(state.setFontSize(3), isTrue);
      expect(state.fontSize, 9);
      expect(state.setFontSize(3), isFalse);
      expect(state.setFontSize(50), isTrue);
      expect(state.fontSize, 20);
      expect(AppState(theme: 'unknown').theme, 'light');
    });

    testWidgets('global F2 and Ctrl+= shortcuts work', (tester) async {
      final state = await pumpApp(tester, size: const Size(1280, 800));
      await tester.sendKeyEvent(LogicalKeyboardKey.f2);
      await tester.pumpAndSettle();
      expect(state.isDark, isTrue);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.equal);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(state.fontSize, 13);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.minus);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(state.fontSize, 12);
    });
  });

  group('help dialog', () {
    test('content matches the Python guide', () {
      expect(helpSteps.length, 7);
      expect(helpKeySections.length, 4);
      expect(helpTips.length, 6);
      expect(helpSteps.first.title, 'Add your PDF');
      expect(helpSteps.first.text, contains('Browse…'));
      expect(helpKeySections.first.rows.length, 11);
    });

    testWidgets(
      'opens from the desktop header and closes with the close button',
      (tester) async {
        await pumpApp(tester, size: const Size(1280, 800));
        await tester.tap(find.text('How to use   F1'));
        await tester.pumpAndSettle();
        expect(find.text('How to use Exam Trainer'), findsOneWidget);
        expect(find.text('Getting started'), findsOneWidget);

        await tester.tap(find.text('Keyboard & mouse'));
        await tester.pumpAndSettle();
        expect(find.text('During the exam'), findsOneWidget);

        await tester.tap(find.text('Tips'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Statistics, history and exports'),
          findsOneWidget,
        );

        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        expect(find.text('How to use Exam Trainer'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('opens full screen on a phone from the app bar and via F1', (
      tester,
    ) async {
      await pumpApp(tester, size: const Size(360, 640));
      await tester.tap(find.byTooltip('More actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('How to use F1'));
      await tester.pumpAndSettle();
      expect(find.text('How to use Exam Trainer'), findsOneWidget);
      final dialog = tester.getSize(find.byType(Dialog));
      expect(dialog.width, 360);
      expect(dialog.height, 640);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('How to use Exam Trainer'), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.f1);
      await tester.pumpAndSettle();
      expect(find.text('How to use Exam Trainer'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('navigation and back handling', () {
    testWidgets('system back from a non-home destination returns to Home', (
      tester,
    ) async {
      await pumpApp(
        tester,
        size: const Size(360, 640),
        route: AppRoutes.settings,
      );
      expect(find.text('Appearance'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Welcome to Exam Trainer'), findsOneWidget);
    });

    testWidgets(
      'every route has no overflow on a small phone with 2x text scale',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        const routes = [
          AppRoutes.home,
          AppRoutes.setup,
          AppRoutes.revision,
          AppRoutes.library,
          AppRoutes.bookmarks,
          AppRoutes.history,
          AppRoutes.stats,
          AppRoutes.settings,
        ];
        await pumpApp(tester, size: const Size(320, 568));
        final navigator = tester.state<NavigatorState>(
          find.byType(Navigator).first,
        );
        for (final route in routes) {
          navigator.pushReplacementNamed(route);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'overflow at $route');
        }
      },
    );

    testWidgets('every route has no overflow across breakpoints', (
      tester,
    ) async {
      const sizes = [
        Size(320, 568),
        Size(360, 640),
        Size(740, 360),
        Size(600, 960),
        Size(840, 1000),
        Size(1024, 768),
        Size(1280, 800),
        Size(1600, 900),
      ];
      const routes = [
        AppRoutes.home,
        AppRoutes.setup,
        AppRoutes.revision,
        AppRoutes.library,
        AppRoutes.bookmarks,
        AppRoutes.history,
        AppRoutes.stats,
        AppRoutes.settings,
      ];
      for (final size in sizes) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        await tester.pumpWidget(ExamTrainerApp(state: AppState()));
        await tester.pumpAndSettle();
        final navigator = tester.state<NavigatorState>(
          find.byType(Navigator).first,
        );
        for (final route in routes) {
          navigator.pushReplacementNamed(route);
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'overflow at $route on $size',
          );
        }
      }
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    });
  });
}
