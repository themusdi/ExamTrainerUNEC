import 'package:exam_trainer/app/routes.dart';
import 'package:exam_trainer/ui/screens/bookmarks_screen.dart';
import 'package:exam_trainer/ui/screens/history_screen.dart';
import 'package:exam_trainer/ui/screens/library_screen.dart';
import 'package:exam_trainer/ui/screens/revision_screen.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../m5_test_utils.dart';
import '../m8_test_utils.dart';

const _longName =
    'Advanced Mathematics and Discrete Structures Final Revision Collection 2026';

Future<Map<String, int>> _seedAll(M5Env env) async {
  final pdf = await env.seedPdfCopy(
    fixture: 'sample_40.pdf',
    fileName: 'final.pdf',
    name: _longName,
    categoryName: 'Mathematics for Engineering Students',
  );
  final bank = (await env.state.examFlow!.openBank(pdf.id)).bank;
  await env.seedQstate(
    pdf.id,
    bank.fp(1),
    1,
    mistakes: true,
    favorite: true,
    marked: true,
    difficult: true,
    skipped: true,
    note:
        'A very long saved note that has to wrap over several lines on a narrow '
        'phone screen without overflowing the card or pushing controls off '
        'screen. It keeps going to test real notes.',
  );
  await env.seedQstate(pdf.id, bank.fp(2), 2, skipped: true, marked: true);
  await env.seedQstate(pdf.id, bank.fp(3), 3, favorite: true, note: 'short');
  await env.seedExam(
    pdfId: pdf.id,
    pdfName: _longName,
    finishedAt: '2026-12-24T10:30:00',
    score: 80,
  );
  await env.seedExam(
    pdfId: pdf.id,
    pdfName: _longName,
    finishedAt: '2026-12-25T11:30:00',
    score: 66,
    mode: 'survival',
  );
  return {'pdf': pdf.id};
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const cases = <String, (Size, double, String)>{
    'phone 320': (Size(320, 568), 2.0, 'light'),
    'phone landscape': (Size(568, 320), 2.0, 'dark'),
    'tablet': (Size(768, 1024), 1.5, 'light'),
    'desktop': (Size(1280, 800), 1.0, 'dark'),
  };

  for (final entry in cases.entries) {
    testWidgets(
      '${entry.key}: Library, Revision, Bookmarks, History fit and scroll',
      (tester) async {
        final (size, scale, theme) = entry.value;
        final env = await M5Env.create(prefix: 'm8_resp_', theme: theme);
        addTearDown(env.dispose);
        final ids = await _seedAll(env);

        Future<void> open(String route, Object? args) async {
          await pumpM8(
            tester,
            env,
            size: size,
            textScale: scale,
            route: route,
            arguments: args,
          );
          expect(
            tester.takeException(),
            isNull,
            reason: '$route overflow at ${entry.key}',
          );
        }

        await open(AppRoutes.library, null);
        expect(find.byType(LibraryScreen), findsOneWidget);
        expect(find.text(_longName), findsWidgets);
        // The page scrolls to the last row's Remove action.
        final remove = find.byKey(ValueKey('library-remove-${ids['pdf']}'));
        await tester.scrollUntilVisible(
          remove,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump();
        expect(remove, findsOneWidget);
        expect(tester.takeException(), isNull);

        await open(AppRoutes.revision, {'pdf_id': ids['pdf']});
        expect(find.byType(RevisionScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
        final start = find.byKey(const ValueKey('revision-start'));
        await tester.scrollUntilVisible(
          start,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump();
        expect(start, findsOneWidget);

        await open(AppRoutes.bookmarks, {'pdf_id': ids['pdf']});
        expect(find.byType(BookmarksScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
        final unmark = find.byKey(const ValueKey('bookmarks-clear'));
        await tester.scrollUntilVisible(
          unmark,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump();
        expect(unmark, findsOneWidget);

        await open(AppRoutes.history, null);
        expect(find.byType(HistoryScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
        final delete = find.byKey(const ValueKey('history-delete'));
        await tester.scrollUntilVisible(
          delete,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump();
        expect(delete, findsOneWidget);
      },
    );
  }

  testWidgets('phone touch targets are at least 48 dp', (tester) async {
    final env = await M5Env.create(prefix: 'm8_touch_');
    addTearDown(env.dispose);
    await _seedAll(env);
    await pumpM8(
      tester,
      env,
      size: const Size(390, 844),
      textScale: 1.0,
      route: AppRoutes.library,
    );
    for (final key in [
      'library-add',
      'library-categories',
      'library-category',
      'library-search',
    ]) {
      final finder = find.byKey(ValueKey(key));
      expect(finder, findsOneWidget, reason: key);
      expect(
        tester.getSize(finder).height,
        greaterThanOrEqualTo(48),
        reason: key,
      );
    }
    final rowRemove = find.byKey(const ValueKey('library-remove-1'));
    await tester.scrollUntilVisible(
      rowRemove,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    expect(tester.getSize(rowRemove).height, greaterThanOrEqualTo(48));
  });

  testWidgets('keyboard Tab moves focus through Revision controls', (
    tester,
  ) async {
    final env = await M5Env.create(prefix: 'm8_keys_');
    addTearDown(env.dispose);
    final ids = await _seedAll(env);
    await pumpM8(
      tester,
      env,
      route: AppRoutes.revision,
      arguments: {'pdf_id': ids['pdf']},
    );
    final seen = <String>{};
    for (var i = 0; i < 18; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focus = FocusManager.instance.primaryFocus;
      final context = focus?.context;
      if (context != null) {
        seen.add(
          '${focus?.debugLabel}-${context.widget.runtimeType}-${context.hashCode}',
        );
      }
    }
    expect(seen.length, greaterThan(4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('narrow phone rename and category dialogs fit without overflow', (
    tester,
  ) async {
    final env = await M5Env.create(prefix: 'm8_dialog_');
    addTearDown(env.dispose);
    final ids = await _seedAll(env);
    await pumpM8(
      tester,
      env,
      size: const Size(320, 568),
      textScale: 2.0,
      route: AppRoutes.library,
    );
    final rename = find.byKey(ValueKey('library-rename-${ids['pdf']}'));
    await tester.scrollUntilVisible(
      rename,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tapM8(tester, rename);
    expect(find.text(AppStrings.renamePdfTitle), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.widgetWithText(OutlinedButton, AppStrings.cancel));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('library-categories')),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tapM8(tester, find.byKey(const ValueKey('library-categories')));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.categoriesTitle), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.widgetWithText(FilledButton, AppStrings.close));
    await tester.pumpAndSettle();
  });
}
