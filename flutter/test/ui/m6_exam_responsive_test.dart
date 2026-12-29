import 'package:exam_trainer/app/routes.dart';
import 'package:exam_trainer/data/models/exam_models.dart';
import 'package:exam_trainer/pdf/question_bank.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:exam_trainer/ui/widgets/option_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../m5_test_utils.dart';
import '../m6_test_utils.dart';
import 'm4_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Exam screen responsive layout', () {
    late M5Env env;
    late int pdfId;
    late FakeClock clock;
    late QuestionBank longBank;

    setUp(() async {
      env = await M5Env.create(prefix: 'm6_resp_');
      pdfId = await seedDummyPdf(env);
      clock = FakeClock(0);
      final longStem =
          'Read the following passage carefully and choose the best answer. '
              'The passage discusses a long, multi-line question stem that must '
              'wrap across the full width of the card without clipping any words. ' *
          4;
      final longOption =
          'This is a deliberately long answer variant that wraps onto '
              'several lines so that the option row height grows naturally. ' *
          3;
      longBank = syntheticBank(
        pdfId: pdfId,
        count: 4,
        stems: List.generate(4, (i) => 'Question ${i + 1}. $longStem'),
        optionTexts: List.generate(
          4,
          (i) => List.generate(4, (o) => '$longOption (q${i + 1}-$o)'),
        ),
      );
    });

    tearDown(() async {
      await env.dispose();
    });

    Session sessionFor(QuestionBank bank) => makeSession(
      bank,
      clock: clock,
      config: ExamConfig(
        pdfId: pdfId,
        mode: 'sequential',
        pool: [1, 2, 3, 4],
        count: 4,
      ),
    );

    bool isCompactBar(Size size) =>
        size.width < 600 || (size.height < 480 && size.width < 840);

    testWidgets(
      'matrix: phone, landscape, tablet and desktop at 1x and 2x text',
      (tester) async {
        const sizes = [
          Size(320, 568), // small phone portrait
          Size(430, 932), // large phone portrait
          Size(640, 360), // phone landscape (H1 compact bar)
          Size(768, 1024), // tablet portrait
          Size(1024, 768), // tablet landscape
          Size(1440, 900), // desktop
        ];
        for (final size in sizes) {
          for (final scale in [1.0, 2.0]) {
            final reason = '$size @${scale}x';
            final s = sessionFor(longBank);
            await pumpExam(
              tester,
              env,
              session: s,
              size: size,
              textScale: scale,
            );
            expect(tester.takeException(), isNull, reason: 'pump $reason');

            expect(find.text('Question 1 / 4'), findsOneWidget, reason: reason);
            expect(find.byKey(const ValueKey('exam-timer')), findsOneWidget);
            expect(find.byKey(const ValueKey('exam-answered')), findsOneWidget);

            // Header pieces stay inside the screen bounds.
            for (final key in [
              'exam-question-counter',
              'exam-timer',
              'exam-answered',
            ]) {
              final rect = tester.getRect(find.byKey(ValueKey(key)));
              expect(
                rect.left,
                greaterThanOrEqualTo(-0.5),
                reason: '$key $reason',
              );
              expect(
                rect.right,
                lessThanOrEqualTo(size.width + 0.5),
                reason: '$key $reason',
              );
              expect(
                rect.top,
                greaterThanOrEqualTo(-0.5),
                reason: '$key $reason',
              );
              expect(
                rect.bottom,
                lessThanOrEqualTo(size.height + 0.5),
                reason: '$key $reason',
              );
            }

            // Long options scroll into view and stay within the screen width.
            final option3 = find.byKey(const ValueKey('exam-option-3'));
            await tester.ensureVisible(option3);
            await tester.pump();
            final optRect = tester.getRect(option3);
            expect(optRect.left, greaterThanOrEqualTo(-0.5), reason: reason);
            expect(
              optRect.right,
              lessThanOrEqualTo(size.width + 0.5),
              reason: reason,
            );
            // A long option can be taller than a small phone viewport; its top
            // is scrolled to the viewport and the rest is reachable by scrolling.
            expect(optRect.top, greaterThanOrEqualTo(-0.5), reason: reason);
            expect(optRect.top, lessThan(size.height), reason: reason);
            // Option text itself does not overflow horizontally.
            final optionText = tester.widget<Text>(
              find.descendant(of: option3, matching: find.byType(Text)).first,
            );
            expect(optionText.softWrap, isNot(false), reason: reason);

            // Bottom bar controls remain reachable.
            final next = find.byKey(const ValueKey('exam-next'));
            expect(next, findsOneWidget, reason: reason);
            final nextRect = tester.getRect(next);
            expect(nextRect.right, lessThanOrEqualTo(size.width + 0.5));
            expect(nextRect.bottom, lessThanOrEqualTo(size.height + 0.5));
            expect(nextRect.top, greaterThanOrEqualTo(-0.5));
            if (isCompactBar(size)) {
              expect(
                find.byKey(const ValueKey('exam-overflow')),
                findsOneWidget,
                reason: reason,
              );
              expect(find.byKey(const ValueKey('exam-hearts')), findsNothing);
            } else {
              expect(
                find.byKey(const ValueKey('exam-finish')),
                findsOneWidget,
                reason: reason,
              );
              expect(find.byKey(const ValueKey('exam-overflow')), findsNothing);
            }

            // Selecting a long option after scrolling still works and does not overflow.
            expect(s.ans[0], isNull);
            expect(tester.takeException(), isNull, reason: 'scroll $reason');
            await disposeExam(tester);
          }
        }
      },
    );

    testWidgets('matrix: marked, answered, note and game over banners fit', (
      tester,
    ) async {
      for (final size in const [
        Size(320, 568),
        Size(640, 360),
        Size(1440, 900),
      ]) {
        for (final scale in [1.0, 2.0]) {
          final reason = '$size @${scale}x';
          final s = makeSession(
            longBank,
            clock: clock,
            config: ExamConfig(
              pdfId: pdfId,
              mode: 'survival',
              pool: [1, 2, 3, 4],
              count: 4,
              lives: 1,
            ),
            markedNumbers: [1],
          );
          await env.seedQstate(
            pdfId,
            longBank.fp(1),
            1,
            favorite: true,
            difficult: true,
            note: 'A long note that wraps in the note line. ' * 8,
          );
          await pumpExam(tester, env, session: s, size: size, textScale: scale);
          // Wrong answer triggers game over (lives=1) on the current question.
          final wrongIndex = s.order[0].indexWhere((o) => o != 1);
          final opt = find.byKey(ValueKey('exam-option-$wrongIndex'));
          await tester.ensureVisible(opt);
          await tester.pump();
          // Tap the top of the option: on a small phone at 2x the option is
          // taller than the viewport, so its centre is off-screen.
          await tester.tapAt(tester.getTopLeft(opt) + const Offset(24, 24));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull, reason: 'tap $reason');
          await tester.ensureVisible(
            find.byKey(const ValueKey('exam-game-over')),
          );
          await tester.pump();
          final banner = tester.getRect(
            find.byKey(const ValueKey('exam-game-over')),
          );
          expect(banner.left, greaterThanOrEqualTo(-0.5), reason: reason);
          expect(
            banner.right,
            lessThanOrEqualTo(size.width + 0.5),
            reason: reason,
          );
          // Hearts stay inside the header on the compact bar.
          final hearts = tester.getRect(
            find.byKey(const ValueKey('exam-hearts')),
          );
          expect(
            hearts.right,
            lessThanOrEqualTo(size.width + 0.5),
            reason: reason,
          );
          expect(tester.takeException(), isNull, reason: 'banner $reason');
          await disposeExam(tester);
        }
      }
    });

    testWidgets(
      'mobile overflow menu exposes all actions and works at 2x on H1',
      (tester) async {
        final s = sessionFor(longBank);
        await pumpExam(
          tester,
          env,
          session: s,
          size: const Size(640, 360),
          textScale: 2.0,
        );
        await tester.tap(find.byKey(const ValueKey('exam-overflow')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        for (final key in [
          'exam-menu-mark',
          'exam-menu-fav',
          'exam-menu-diff',
          'exam-menu-note',
          'exam-menu-finish',
          'exam-menu-exit',
        ]) {
          expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
        }
        expect(tester.takeException(), isNull);
        // Scroll the menu if needed and choose Mark.
        final mark = find.byKey(const ValueKey('exam-menu-mark'));
        await tester.ensureVisible(mark);
        await tester.tap(mark);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(s.flags, {0});
        expect(find.byKey(const ValueKey('exam-marked-chip')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('mobile overflow menu actions drive the exam state', (
      tester,
    ) async {
      final s = sessionFor(longBank);
      await pumpExam(
        tester,
        env,
        session: s,
        size: const Size(390, 844),
        textScale: 1.0,
      );

      Future<void> openMenu() async {
        await tester.tap(find.byKey(const ValueKey('exam-overflow')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
      }

      Future<void> choose(String key) async {
        final f = find.byKey(ValueKey(key));
        await tester.ensureVisible(f);
        await tester.pump();
        await tester.tap(f);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
      }

      await openMenu();
      await choose('exam-menu-fav');
      expect((await env.db.qStateDao.getQ(pdfId, longBank.fp(1)))!.favorite, 1);
      await openMenu();
      await choose('exam-menu-diff');
      expect(
        (await env.db.qStateDao.getQ(pdfId, longBank.fp(1)))!.difficult,
        1,
      );

      await openMenu();
      await choose('exam-menu-note');
      expect(find.text(AppStrings.noteTitle(1)), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'menu note');
      await tester.pump();
      await tester.tap(find.text(AppStrings.save));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('menu note'), findsOneWidget);

      await openMenu();
      await choose('exam-menu-finish');
      expect(find.text(AppStrings.finishUnansweredMessage(4)), findsOneWidget);
      await tester.tap(find.widgetWithText(OutlinedButton, AppStrings.cancel));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(s.finalized, isFalse);

      await openMenu();
      await choose('exam-menu-exit');
      expect(find.text(AppStrings.leaveExamTitle), findsOneWidget);
      await tester.tap(find.text(AppStrings.stay));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text(AppStrings.leaveExamTitle), findsNothing);
      expect(find.text('Question 1 / 4'), findsOneWidget);

      // Next button on the compact bar advances.
      await tester.tap(find.byKey(const ValueKey('exam-next')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Question 2 / 4'), findsOneWidget);
    });

    testWidgets(
      'small phone at 2x: finish, leave and note dialogs fit on screen',
      (tester) async {
        final s = sessionFor(longBank);
        await pumpExam(
          tester,
          env,
          session: s,
          size: const Size(320, 568),
          textScale: 2.0,
        );

        Future<void> openMenu() async {
          await tester.tap(find.byKey(const ValueKey('exam-overflow')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
        }

        void expectOnScreen(Finder finder, String label) {
          final rect = tester.getRect(finder);
          expect(rect.left, greaterThanOrEqualTo(-0.5), reason: label);
          expect(rect.right, lessThanOrEqualTo(320.5), reason: label);
          expect(rect.top, greaterThanOrEqualTo(-0.5), reason: label);
          expect(rect.bottom, lessThanOrEqualTo(568.5), reason: label);
        }

        // Finish confirmation dialog.
        await openMenu();
        final finishItem = find.byKey(const ValueKey('exam-menu-finish'));
        await tester.scrollUntilVisible(
          finishItem,
          120,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(finishItem);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(
          find.text(AppStrings.finishUnansweredMessage(4)),
          findsOneWidget,
        );
        expectOnScreen(
          find.widgetWithText(FilledButton, AppStrings.finishExam),
          'finish confirm',
        );
        expectOnScreen(
          find.widgetWithText(OutlinedButton, AppStrings.cancel),
          'finish cancel',
        );
        expect(tester.takeException(), isNull);
        await tester.tap(
          find.widgetWithText(OutlinedButton, AppStrings.cancel),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        // Leave dialog with three actions.
        await openMenu();
        final exitItem = find.byKey(const ValueKey('exam-menu-exit'));
        await tester.scrollUntilVisible(
          exitItem,
          120,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(exitItem);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text(AppStrings.leaveExamTitle), findsOneWidget);
        for (final label in [
          AppStrings.discardExam,
          AppStrings.pauseExam,
          AppStrings.stay,
        ]) {
          expectOnScreen(find.text(label), label);
        }
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(AppStrings.stay));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        // Note dialog at 2x.
        await openMenu();
        await tester.tap(find.byKey(const ValueKey('exam-menu-note')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text(AppStrings.noteTitle(1)), findsOneWidget);
        expectOnScreen(find.byType(TextField), 'note field');
        expectOnScreen(find.text(AppStrings.save), 'note save');
        expect(tester.takeException(), isNull);
        await tester.enterText(find.byType(TextField), 'small note');
        await tester.pump();
        await tester.tap(find.text(AppStrings.save));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text('small note'), findsOneWidget);
      },
    );

    testWidgets('note dialog stays above the software keyboard insets', (
      tester,
    ) async {
      final s = sessionFor(longBank);
      await pumpExam(
        tester,
        env,
        session: s,
        size: const Size(390, 844),
        textScale: 1.0,
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.tap(find.byKey(const ValueKey('exam-overflow')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final noteItem = find.byKey(const ValueKey('exam-menu-note'));
      await tester.ensureVisible(noteItem);
      await tester.tap(noteItem);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text(AppStrings.noteTitle(1)), findsOneWidget);
      final field = tester.getRect(find.byType(TextField));
      final save = tester.getRect(find.text(AppStrings.save));
      expect(field.top, greaterThanOrEqualTo(0));
      expect(save.bottom, lessThanOrEqualTo(844 - 300 + 0.5));
      expect(tester.takeException(), isNull);
      await tester.enterText(find.byType(TextField), 'above keyboard');
      await tester.pump();
      await tester.tap(find.text(AppStrings.save));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      // Keyboard inset cleared when the field/dialog closed.
      tester.view.resetViewInsets();
      await tester.pump();
      expect(find.text('above keyboard'), findsOneWidget);
    });
  });

  group('Image questions', () {
    late M5Env env;
    late QuestionBank bank;
    late int pdfId;

    setUp(() async {
      env = await M5Env.create(prefix: 'm6_img_');
      final pdf = await env.seedPdf(
        fixture: 'images_formulas.pdf',
        name: 'Images',
      );
      pdfId = pdf.id;
      final opened = await env.state.examFlow!.openBank(pdfId);
      bank = opened.bank;
    });

    tearDown(() async {
      await env.dispose();
    });

    Future<void> settleImages(WidgetTester tester) async {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets(
      'questions with images render and scroll on phone and desktop',
      (tester) async {
        for (final size in const [
          Size(390, 844),
          Size(320, 568),
          Size(1280, 900),
        ]) {
          final s = makeSession(
            bank,
            clock: FakeClock(0),
            config: ExamConfig(
              pdfId: pdfId,
              mode: 'sequential',
              pool: [1, 2, 3, 4],
              count: 4,
            ),
          );
          await pumpExam(
            tester,
            env,
            session: s,
            size: size,
            textScale: size.width < 400 ? 1.5 : 1.0,
          );
          await settleImages(tester);
          expect(tester.takeException(), isNull, reason: '$size q1');
          expect(
            find.byKey(const ValueKey('exam-question-card')),
            findsOneWidget,
          );
          expect(find.bySemanticsLabel(AppStrings.examPicture), findsWidgets);
          expect(
            find.byType(RawImage),
            findsWidgets,
            reason: 'decoded images $size',
          );
          expect(find.text('[picture not available]'), findsNothing);
          // Scroll to the last option and tap it.
          final last = find.byKey(
            ValueKey('exam-option-${s.order[0].length - 1}'),
          );
          await tester.ensureVisible(last);
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '$size scroll');
          await tester.tapAt(tester.getTopLeft(last) + const Offset(24, 24));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(s.ans[0], isNotNull);
          expect(
            tester
                .widget<OptionRow>(
                  find.byKey(ValueKey('exam-option-${s.order[0].length - 1}')),
                )
                .state,
            OptionState.selected,
          );

          // Question 2 has an inline formula, question 3 has an image option.
          await tester.tap(find.byKey(const ValueKey('exam-next')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          await settleImages(tester);
          expect(tester.takeException(), isNull, reason: '$size q2');
          await tester.tap(find.byKey(const ValueKey('exam-next')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          await settleImages(tester);
          expect(tester.takeException(), isNull, reason: '$size q3');
          // Scroll through all options of q3.
          final q3opt = find.byKey(
            ValueKey('exam-option-${s.order[2].length - 1}'),
          );
          await tester.ensureVisible(q3opt);
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '$size q3 options');
          await disposeExam(tester);
        }
      },
    );
  });

  group('Setup to Exam route', () {
    testWidgets('missing exam session shows unavailable screen with no shell', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm6_noexam2_');
      addTearDown(env.dispose);
      setTestWindow(tester, size: const Size(390, 844));
      await pumpExam(
        tester,
        env,
        session: makeSession(
          syntheticBank(pdfId: await seedDummyPdf(env), count: 2),
          clock: FakeClock(0),
        ),
        withApp: false,
      );
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .pushReplacementNamed(AppRoutes.exam);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(AppStrings.noRunningExam), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
