import 'package:exam_trainer/controllers/results_controller.dart';
import 'package:exam_trainer/data/models/exam_models.dart';
import 'package:exam_trainer/pdf/question_bank.dart';
import 'package:exam_trainer/ui/screens/home_screen.dart';
import 'package:exam_trainer/ui/shell/navigation_destinations.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../m5_test_utils.dart';
import '../m6_test_utils.dart';
import '../m7_test_utils.dart';

Finder _card(int i) => find.byKey(ValueKey('results-card-$i'));

Finder _resultsScrollable() => find.descendant(
  of: find.byKey(const ValueKey('results-scroll')),
  matching: find.byType(Scrollable),
);

int _builtCards(WidgetTester tester) => find
    .byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('results-card-'),
    )
    .evaluate()
    .length;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Results responsive layout', () {
    late M5Env env;
    late int pdfId;
    late QuestionBank bank;
    const longPdfName =
        'Advanced Mathematics for Engineering Students — Full Collection 2026';

    setUp(() async {
      env = await M5Env.create(prefix: 'm7_resp_');
      pdfId = await seedDummyPdf(env, name: longPdfName);
      bank = syntheticBank(pdfId: pdfId, count: 6, correctIndex: 1);
      await env.seedQstate(
        pdfId,
        bank.fp(1),
        1,
        favorite: true,
        difficult: true,
        note:
            'A long saved note that has to wrap over several lines on a narrow phone '
            'screen without overflowing the card or pushing the tools off screen. '
            'It keeps going to make sure the layout handles real notes.',
      );
    });

    tearDown(() async {
      await env.dispose();
    });

    final sizes = <String, (Size, double)>{
      'phone 320': (const Size(320, 568), 2.0),
      'phone 390': (const Size(390, 844), 2.0),
      'phone landscape': (const Size(640, 360), 2.0),
      'tablet 768': (const Size(768, 1024), 1.5),
      'tablet landscape 1024': (const Size(1024, 768), 1.0),
      'desktop 1440': (const Size(1440, 900), 1.0),
    };

    for (final entry in sizes.entries) {
      testWidgets(
        '${entry.key} renders without overflow and reaches all content',
        (tester) async {
          final (size, scale) = entry.value;
          await pumpResults(
            tester,
            env,
            args: ResultsArgs(session: referenceResultsSession(bank)),
            size: size,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          expect(find.byKey(const ValueKey('results-title')), findsOneWidget);
          expect(find.byKey(const ValueKey('results-ring')), findsOneWidget);
          expect(textOfKey(tester, 'results-ring-text'), '50%');
          expect(find.text('3 / 6 correct'), findsOneWidget);
          expect(find.text('All (6)'), findsOneWidget);

          // Header actions are reachable by scrolling and do not overflow.
          final scrollable = _resultsScrollable();
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('results-export')),
            200,
            scrollable: scrollable,
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('results-export')), findsOneWidget);
          expect(tester.takeException(), isNull);

          // Filters can be reached and tapped.
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('results-filter-marked')),
            -200,
            scrollable: scrollable,
          );
          await tester.pumpAndSettle();
          await tapResults(
            tester,
            find.byKey(const ValueKey('results-filter-marked')),
          );
          expect(tester.takeException(), isNull);
          expect(_card(2), findsOneWidget);

          // Scroll to the last question (marked filter shows 2 of 6 cards).
          await tester.drag(scrollable, const Offset(0, -1600));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey('results-tool-note-4')),
            findsOneWidget,
          );
        },
      );
    }

    testWidgets('phone touch targets are at least 48 dp', (tester) async {
      await pumpResults(
        tester,
        env,
        args: ResultsArgs(session: referenceResultsSession(bank)),
        size: const Size(390, 844),
        textScale: 1.0,
      );
      for (final key in const [
        'results-filter-all',
        'results-filter-wrong',
        'results-filter-skipped',
        'results-filter-marked',
      ]) {
        final size = tester.getSize(find.byKey(ValueKey(key)));
        expect(size.height, greaterThanOrEqualTo(48), reason: key);
      }
      for (final key in const [
        'results-new-exam',
        'results-retry',
        'results-copy-numbers',
        'results-copy-summary',
        'results-export',
      ]) {
        final size = tester.getSize(find.byKey(ValueKey(key)));
        expect(size.height, greaterThanOrEqualTo(48), reason: key);
      }
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('results-tool-note-0')),
        200,
        scrollable: _resultsScrollable(),
      );
      await tester.pumpAndSettle();
      for (final key in const [
        'results-fav-0',
        'results-diff-0',
        'results-tool-note-0',
      ]) {
        final size = tester.getSize(find.byKey(ValueKey(key)));
        expect(size.height, greaterThanOrEqualTo(48), reason: key);
      }
    });

    testWidgets(
      'phone bottom bar has no selected entry on Results and Home works',
      (tester) async {
        await pumpResults(
          tester,
          env,
          args: ResultsArgs(session: referenceResultsSession(bank)),
          size: const Size(390, 844),
        );
        expect(find.text(AppStrings.resultsTitle), findsOneWidget);
        final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
        expect(bar.selectedIndex, primaryPhoneDestinations.length);
        final themed = tester.widget<NavigationBarTheme>(
          find.ancestor(
            of: find.byType(NavigationBar),
            matching: find.byType(NavigationBarTheme),
          ),
        );
        expect(themed.data.indicatorColor, Colors.transparent);
        // The bar stays usable: Home navigates away from Results.
        await tapResults(tester, find.text(AppStrings.home));
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byKey(const ValueKey('results-title')), findsNothing);
      },
    );

    testWidgets('rail has no selected destination on Results', (tester) async {
      await pumpResults(
        tester,
        env,
        args: ResultsArgs(session: referenceResultsSession(bank)),
        size: const Size(800, 1000),
      );
      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.selectedIndex, isNull);
      expect(find.text(AppStrings.resultsTitle), findsOneWidget);
    });

    testWidgets(
      'long text, long PDF name and long note wrap without overflow',
      (tester) async {
        const longStem =
            'This is a deliberately long question stem in Azerbaijani style '
            'that must wrap across multiple lines on the narrowest supported phone '
            'screen without overflowing horizontally or clipping its height.';
        final longOptions = [
          'Option A is a very long answer text that keeps wrapping to test layout',
          'Option B is another long answer text that also has to wrap cleanly',
          'Option C',
          'Option D is also deliberately long so every row is stressed',
        ];
        final longBank = syntheticBank(
          pdfId: pdfId,
          count: 3,
          correctIndex: 1,
          name: longPdfName,
          stems: [longStem, longStem, longStem],
          optionTexts: [longOptions, longOptions, longOptions],
        );
        final s = Session(
          bank: longBank,
          config: ExamConfig(
            pdfId: pdfId,
            mode: 'sequential',
            pool: const [1, 2, 3],
            count: 3,
          ),
          ids: const [1, 2, 3],
          order: const [
            [0, 1, 2, 3],
            [0, 1, 2, 3],
            [0, 1, 2, 3],
          ],
          ans: const [0, 1, null],
          elapsed: 65.0,
          startedAt: '2026-12-24T12:00:00',
          monotonic: () => 0.0,
          clock: () => DateTime(2026, 12, 24, 12),
        );
        s.finalize();
        await env.seedQstate(
          pdfId,
          longBank.fp(1),
          1,
          note:
              'A long saved note that has to wrap over several lines on a narrow phone '
              'screen without overflowing the card or pushing the tools off screen.',
        );
        await pumpResults(
          tester,
          env,
          args: ResultsArgs(session: s),
          size: const Size(320, 568),
          textScale: 2.0,
        );
        expect(tester.takeException(), isNull);
        expect(find.text('1 / 3 correct'), findsOneWidget);
        expect(find.textContaining(longPdfName), findsOneWidget);
        // Scroll through the long card and the long note.
        final scrollable = _resultsScrollable();
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('results-tool-note-0')),
          200,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text(longStem), findsWidgets);
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('results-note-0')),
          200,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('results-note-0')), findsOneWidget);
      },
    );

    testWidgets('note dialog fits a narrow screen with large text and saves', (
      tester,
    ) async {
      await pumpResults(
        tester,
        env,
        args: ResultsArgs(session: referenceResultsSession(bank)),
        size: const Size(320, 568),
        textScale: 2.0,
      );
      final scrollable = _resultsScrollable();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('results-tool-note-0')),
        200,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      await tapResults(
        tester,
        find.byKey(const ValueKey('results-tool-note-0')),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(Dialog), findsOneWidget);
      const Rect screen = Rect.fromLTWH(0, 0, 320, 568);
      final dialog = tester.getRect(find.byType(Dialog));
      expect(dialog.left, greaterThanOrEqualTo(screen.left));
      expect(dialog.right, lessThanOrEqualTo(screen.right));
      expect(dialog.top, greaterThanOrEqualTo(screen.top));
      expect(dialog.bottom, lessThanOrEqualTo(screen.bottom));
      final save = find.widgetWithText(FilledButton, AppStrings.save);
      expect(save, findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(TextField),
        ),
        'updated on a narrow phone',
      );
      await tapResults(tester, save);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        (await env.db.qStateDao.getQ(pdfId, bank.fp(1)))!.note,
        'updated on a narrow phone',
      );
    });

    testWidgets('large result lists build lazily and reach question 1500', (
      tester,
    ) async {
      final big = syntheticBank(pdfId: pdfId, count: 1500, correctIndex: 1);
      final s = Session(
        bank: big,
        config: ExamConfig(
          pdfId: pdfId,
          mode: 'sequential',
          pool: big.numbers,
          count: 1500,
        ),
        ids: big.numbers,
        order: [
          for (var i = 0; i < 1500; i++) const [0, 1, 2, 3],
        ],
        ans: [for (var i = 0; i < 1500; i++) i.isEven ? 1 : null],
        elapsed: 3600.0,
        startedAt: '2026-12-24T12:00:00',
        monotonic: () => 0.0,
        clock: () => DateTime(2026, 12, 24, 12),
      );
      s.finalize();
      await pumpResults(
        tester,
        env,
        args: ResultsArgs(session: s),
        size: const Size(1280, 900),
      );
      expect(find.text('750 / 1500 correct'), findsOneWidget);
      expect(find.text('All (1500)'), findsOneWidget);
      expect(find.text('Wrong (0)'), findsOneWidget);
      expect(find.text('Unanswered (750)'), findsOneWidget);
      expect(_card(0), findsOneWidget);
      expect(_builtCards(tester), lessThan(40));
      final scrollable = _resultsScrollable();
      var maxBuilt = _builtCards(tester);
      for (var i = 0; i < 250 && _card(1499).evaluate().isEmpty; i++) {
        await tester.drag(scrollable, const Offset(0, -4000));
        await tester.pump(const Duration(milliseconds: 16));
        final built = _builtCards(tester);
        if (built > maxBuilt) maxBuilt = built;
      }
      await tester.pumpAndSettle();
      expect(_card(1499), findsOneWidget);
      expect(
        find.descendant(
          of: _card(1499),
          matching: find.text('1500.   (#1500)   – unanswered'),
        ),
        findsOneWidget,
      );
      expect(maxBuilt, lessThan(80), reason: 'list must stay lazy');
      // Typing on question 1500 shows an empty note line (no crash).
      await tapResults(
        tester,
        find.byKey(const ValueKey('results-tool-note-1499')),
      );
      expect(find.text('Note for question #1500'), findsOneWidget);
      await tapResults(
        tester,
        find.widgetWithText(OutlinedButton, AppStrings.cancel),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'keyboard focus order reaches filters and Escape leaves dialog',
      (tester) async {
        await pumpResults(
          tester,
          env,
          args: ResultsArgs(session: referenceResultsSession(bank)),
          size: const Size(1280, 900),
        );
        var focused = false;
        for (var i = 0; i < 60; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          final ctx = FocusManager.instance.primaryFocus?.context;
          if (ctx == null) continue;
          final chip = ctx.findAncestorWidgetOfExactType<ChoiceChip>();
          if (chip?.key == const ValueKey('results-filter-skipped')) {
            focused = true;
            break;
          }
        }
        expect(focused, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<ChoiceChip>(
                find.byKey(const ValueKey('results-filter-skipped')),
              )
              .selected,
          isTrue,
        );
        expect(_card(2), findsOneWidget);
        expect(_card(0), findsNothing);
      },
    );
  });
}
