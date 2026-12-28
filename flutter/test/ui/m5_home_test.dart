import 'dart:convert';
import 'dart:io';

import 'package:exam_trainer/controllers/exam_flow_controller.dart';
import 'package:exam_trainer/data/models/exam_models.dart';
import 'package:exam_trainer/ui/screens/home_screen.dart';
import 'package:exam_trainer/ui/screens/revision_screen.dart';
import 'package:exam_trainer/ui/screens/setup_screen.dart';
import 'package:exam_trainer/ui/screens/stats_screen.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../m5_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Home empty library', () {
    testWidgets('first-time empty state shows welcome and Add your first PDF', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm5_home_empty_');
      addTearDown(env.dispose);
      await pumpM5App(tester, env, size: const Size(1280, 800));

      expect(find.text(AppStrings.welcomeFirstTime), findsOneWidget);
      expect(find.text(AppStrings.homeSubtitle), findsOneWidget);
      expect(find.text(AppStrings.emptyLibraryTitle), findsOneWidget);
      expect(find.text(AppStrings.emptyLibraryMessage), findsOneWidget);
      expect(find.text(AppStrings.addFirstPdf), findsOneWidget);
      expect(find.text(AppStrings.examsCompleted), findsNothing);
      expect(find.text(AppStrings.recentPdfs), findsNothing);
      expect(find.text(AppStrings.quickActions), findsNothing);
    });

    testWidgets('Add first PDF with a cancelled picker does nothing', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm5_home_cancelpick_');
      addTearDown(env.dispose);
      env.picker.enqueue(const []);
      await pumpM5App(tester, env);

      await tester.tap(find.text(AppStrings.addFirstPdf));
      await tester.pumpAndSettle();

      expect(env.picker.calls, 1);
      expect(find.text(AppStrings.emptyLibraryTitle), findsOneWidget);
      expect(await env.db.pdfDao.listPdfs(), isEmpty);
    });

    testWidgets(
      'Add first PDF imports, reloads Home and shows populated state',
      (tester) async {
        final env = await M5Env.create(prefix: 'm5_home_add_');
        addTearDown(env.dispose);
        env.picker.enqueue([M5Env.fixturePath('sample_40.pdf')]);
        await pumpM5App(tester, env);

        await tester.tap(find.text(AppStrings.addFirstPdf));
        await tester.pumpAndSettle();

        expect(env.picker.calls, 1);
        final pdfs = await env.db.pdfDao.listPdfs();
        expect(pdfs.length, 1);
        expect(pdfs.single.name, 'sample_40');
        // No exam has been finished yet, so the first-time welcome heading stays.
        expect(find.text(AppStrings.welcomeFirstTime), findsOneWidget);
        expect(find.text(AppStrings.emptyLibraryTitle), findsNothing);
        expect(find.text(AppStrings.recentPdfs), findsOneWidget);
        expect(find.text('sample_40'), findsOneWidget);
        expect(find.text(AppStrings.addFirstPdf), findsNothing);
      },
    );

    testWidgets(
      'Add first PDF with two files shows Import finished and lists both',
      (tester) async {
        final env = await M5Env.create(prefix: 'm5_home_add2_');
        addTearDown(env.dispose);
        env.picker.enqueue([
          M5Env.fixturePath('sample_40.pdf'),
          M5Env.fixturePath('azerbaijani.pdf'),
        ]);
        await pumpM5App(tester, env, size: const Size(390, 844));

        await tester.ensureVisible(find.text(AppStrings.addFirstPdf));
        await tester.tap(find.text(AppStrings.addFirstPdf));
        await tester.pumpAndSettle();

        expect(find.text(AppStrings.importFinishedTitle), findsOneWidget);
        expect(
          find.textContaining('"sample_40" added - 40 questions found.'),
          findsOneWidget,
        );
        expect(find.textContaining('"azerbaijani" added - '), findsOneWidget);
        await dismissMessageDialog(tester);

        expect((await env.db.pdfDao.listPdfs()).length, 2);
        expect(find.text(AppStrings.welcomeFirstTime), findsOneWidget);
        expect(find.text('sample_40'), findsOneWidget);
        expect(find.text('azerbaijani'), findsOneWidget);
      },
    );

    testWidgets(
      'Add first PDF with an invalid file shows the Import error dialog and stays empty',
      (tester) async {
        final env = await M5Env.create(prefix: 'm5_home_bad_');
        addTearDown(env.dispose);
        final bad = File(p.join(env.dir.path, 'broken.pdf'))
          ..writeAsStringSync('not a pdf');
        env.picker.enqueue([bad.path]);
        await pumpM5App(
          tester,
          env,
          size: const Size(320, 568),
          textScale: 1.5,
        );

        await tester.ensureVisible(find.text(AppStrings.addFirstPdf));
        await tester.tap(find.text(AppStrings.addFirstPdf));
        await tester.pumpAndSettle();

        expect(find.text(AppStrings.importTitle), findsOneWidget);
        expect(find.textContaining('broken.pdf:'), findsOneWidget);
        // Dialog actions stay reachable on a small phone with large text.
        final ok = find.widgetWithText(FilledButton, AppStrings.ok);
        expect(ok, findsOneWidget);
        final rect = tester.getRect(ok);
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.top, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(320));
        expect(rect.bottom, lessThanOrEqualTo(568));
        await dismissMessageDialog(tester);

        expect(await env.db.pdfDao.listPdfs(), isEmpty);
        expect(find.text(AppStrings.emptyLibraryTitle), findsOneWidget);
      },
    );

    testWidgets('Add first PDF handles a picker failure with a dialog', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm5_home_pickerr_');
      addTearDown(env.dispose);
      env.picker.error = const FileSystemException('No file dialog');
      await pumpM5App(tester, env);

      await tester.tap(find.text(AppStrings.addFirstPdf));
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.importTitle), findsOneWidget);
      expect(find.textContaining('No file dialog'), findsOneWidget);
      await dismissMessageDialog(tester);
      expect(find.text(AppStrings.emptyLibraryTitle), findsOneWidget);
    });
  });

  group('Home populated', () {
    testWidgets(
      'returning user sees stats, quick actions, recent PDFs and last exam',
      (tester) async {
        final env = await M5Env.create(prefix: 'm5_home_pop_');
        addTearDown(env.dispose);
        final pdf = await env.seedPdf(name: 'Algebra', categoryName: 'Math');
        await env.seedQstate(pdf.id, 'fp-1', 1, mistakes: true);
        await env.seedQstate(pdf.id, 'fp-2', 2, skipped: true, mistakes: true);
        await env.seedExam(
          pdfId: pdf.id,
          pdfName: 'Algebra',
          mode: 'standard',
          finishedAt: '2026-12-24T10:30:00',
          n: 10,
          correct: 8,
          wrong: 1,
          unanswered: 1,
          score: 80,
          duration: 125,
        );
        await pumpM5App(tester, env, size: const Size(1280, 900));

        expect(find.text(AppStrings.welcomeBack), findsOneWidget);
        expect(find.text(AppStrings.examsCompleted), findsOneWidget);
        expect(find.text('1'), findsWidgets);
        expect(find.text('88.9%'), findsOneWidget);
        expect(find.text(AppStrings.overallAccuracy), findsOneWidget);
        expect(find.text(AppStrings.activeMistakes), findsOneWidget);
        expect(find.text('2'), findsWidgets);
        expect(find.text(AppStrings.studyTime), findsOneWidget);
        expect(find.text('2m 05s'), findsOneWidget);
        expect(find.text(AppStrings.quickActions), findsOneWidget);
        expect(find.text(AppStrings.newExam), findsWidgets);
        expect(find.text('Revise mistakes (3)'), findsOneWidget);
        expect(find.text(AppStrings.statistics), findsWidgets);
        expect(find.text(AppStrings.recentPdfs), findsOneWidget);
        expect(find.text('Algebra'), findsWidgets);
        expect(find.text('40 questions  ·  Math'), findsOneWidget);
        expect(find.byKey(ValueKey('home-start-${pdf.id}')), findsOneWidget);
        expect(find.text(AppStrings.lastExam), findsOneWidget);
        expect(
          find.textContaining('Algebra  ·  Standard  ·  8/10 correct (80%)'),
          findsOneWidget,
        );
      },
    );

    testWidgets('quick actions navigate to Setup, Revision and Statistics', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm5_home_nav_');
      addTearDown(env.dispose);
      await env.seedPdf(name: 'Algebra');
      await pumpM5App(tester, env, size: const Size(1280, 900));

      await tester.tap(find.widgetWithText(FilledButton, AppStrings.newExam));
      await tester.pumpAndSettle();
      expect(find.byType(SetupScreen), findsOneWidget);
      expect(
        tester.widget<SetupScreen>(find.byType(SetupScreen)).pdfId,
        isNull,
      );

      await pumpM5App(tester, env, size: const Size(1280, 900));
      await tester.tap(find.text('Revision'));
      await tester.pumpAndSettle();
      expect(find.byType(RevisionScreen), findsOneWidget);

      await pumpM5App(tester, env, size: const Size(1280, 900));
      await tester.tap(find.text(AppStrings.statistics).last);
      await tester.pumpAndSettle();
      expect(find.byType(StatsScreen), findsOneWidget);
    });

    testWidgets('recent PDF Start opens Setup with that PDF selected', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm5_home_start_');
      addTearDown(env.dispose);
      final first = await env.seedPdfCopy(fileName: 'a.pdf', name: 'Alpha');
      final second = await env.seedPdfCopy(
        fileName: 'b.pdf',
        name: 'Beta',
        fixture: 'azerbaijani.pdf',
      );
      // Make Alpha the most recent row.
      await env.db.pdfDao.updatePdf(
        first.id,
        lastOpened: '2026-12-24T11:00:00',
      );
      await env.db.pdfDao.updatePdf(
        second.id,
        lastOpened: '2026-12-24T10:00:00',
      );
      await pumpM5App(tester, env, size: const Size(1280, 900));

      final start = find.byKey(ValueKey('home-start-${first.id}'));
      await tester.ensureVisible(start);
      await tester.tap(start);
      await tester.pumpAndSettle();

      final setup = tester.widget<SetupScreen>(find.byType(SetupScreen));
      expect(setup.pdfId, first.id);
      expect(find.byKey(const ValueKey('setup-load-status')), findsOneWidget);
      expect(find.text('✔  40 questions  (#1 – #40)'), findsOneWidget);
      expect(find.textContaining('Alpha'), findsWidgets);
    });
  });

  group('Home unfinished exam banner', () {
    Future<M5Env> seedBanner(
      WidgetTester tester, {
      String mode = 'practice',
    }) async {
      final env = await M5Env.create(prefix: 'm5_home_banner_');
      addTearDown(env.dispose);
      final pdf = await env.seedPdf(name: 'Algebra');
      await env.seedSnapshot(pdf.id, mode: mode, count: 4, answerIndex: 0);
      return env;
    }

    testWidgets(
      'shows Resume and Discard; Discard asks for confirmation and Cancel preserves the snapshot',
      (tester) async {
        final env = await seedBanner(tester);
        final before = jsonEncode(await env.db.snapshotDao.loadState());
        await pumpM5App(tester, env, size: const Size(1280, 800));

        expect(find.text(AppStrings.unfinishedBannerTitle), findsOneWidget);
        expect(
          find.text(
            AppStrings.unfinishedBannerSummary(modeLabel('practice'), 1, 4),
          ),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('home-resume')), findsOneWidget);
        expect(find.byKey(const ValueKey('home-discard')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('home-discard')));
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.discardExamTitle), findsOneWidget);
        expect(find.text(AppStrings.discardExamMessage), findsOneWidget);

        await tester.tap(
          find.widgetWithText(OutlinedButton, AppStrings.cancel),
        );
        await tester.pumpAndSettle();

        expect(find.text(AppStrings.unfinishedBannerTitle), findsOneWidget);
        expect(jsonEncode(await env.db.snapshotDao.loadState()), before);
      },
    );

    testWidgets('Discard confirm clears the snapshot and hides the banner', (
      tester,
    ) async {
      final env = await seedBanner(tester);
      await pumpM5App(tester, env, size: const Size(1280, 800));

      await tester.tap(find.byKey(const ValueKey('home-discard')));
      await tester.pumpAndSettle();
      // Two Discard labels exist behind the dialog; tap the dialog action.
      await tester.tap(
        find.widgetWithText(OutlinedButton, AppStrings.discard).last,
      );
      await tester.pumpAndSettle();

      expect(await env.db.snapshotDao.loadState(), isNull);
      expect(find.text(AppStrings.unfinishedBannerTitle), findsNothing);
      expect(find.byKey(const ValueKey('home-resume')), findsNothing);
      expect(find.text(AppStrings.welcomeFirstTime), findsOneWidget);
    });

    testWidgets('Discard confirmation can be cancelled with Escape', (
      tester,
    ) async {
      final env = await seedBanner(tester);
      final before = await env.db.snapshotDao.loadState();
      await pumpM5App(tester, env, size: const Size(1280, 800));

      await tester.tap(find.byKey(const ValueKey('home-discard')));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.discardExamTitle), findsNothing);
      expect(await env.db.snapshotDao.loadState(), before);
    });

    testWidgets(
      'Resume restores the saved exam and keeps the preserved snapshot',
      (tester) async {
        final env = await seedBanner(tester);
        final old = (await env.db.snapshotDao.loadState()) as Map;
        await pumpM5App(tester, env, size: const Size(1280, 800));

        await tester.tap(find.byKey(const ValueKey('home-resume')));
        await tester.pumpAndSettle();

        final session = env.state.currentSession!;
        expect(session.ids, old['ids']);
        expect(session.ans, old['ans']);
        // The exam screen is open; the snapshot is still present mid-exam.
        expect(
          find.byKey(const ValueKey('exam-question-counter')),
          findsOneWidget,
        );
        expect(find.text(AppStrings.unfinishedBannerTitle), findsNothing);
        expect(isSnapshotPresent(await env.db.snapshotDao.loadState()), isTrue);
      },
    );

    testWidgets(
      'Resume with an invalid snapshot shows the Resume exam warning and clears it',
      (tester) async {
        final env = await M5Env.create(prefix: 'm5_home_badresume_');
        addTearDown(env.dispose);
        final pdf = await env.seedPdf(name: 'Algebra');
        await env.db.snapshotDao.saveState({
          'pdf_id': pdf.id,
          'config': {'mode': 'standard', 'pdf_id': pdf.id},
          'ids': [999999],
          'order': [
            [0, 1],
          ],
          'ans': [null],
          'flags': <int>[],
          'remaining': <int>[],
          'elapsed': 0,
        });
        await pumpM5App(tester, env, size: const Size(390, 844));

        await tester.ensureVisible(find.byKey(const ValueKey('home-resume')));
        await tester.tap(find.byKey(const ValueKey('home-resume')));
        await tester.pumpAndSettle();

        expect(find.text(AppStrings.resumeExamTitle), findsOneWidget);
        expect(
          find.textContaining('The interrupted exam could not be restored:'),
          findsOneWidget,
        );
        await dismissMessageDialog(tester);

        expect(await env.db.snapshotDao.loadState(), isNull);
        expect(find.text(AppStrings.unfinishedBannerTitle), findsNothing);
        expect(env.state.currentSession, isNull);
      },
    );

    testWidgets(
      'Resume when the PDF is gone shows the toast and clears the snapshot',
      (tester) async {
        final env = await M5Env.create(prefix: 'm5_home_missingpdf_');
        addTearDown(env.dispose);
        await env.db.snapshotDao.saveState({
          'pdf_id': 12345,
          'config': {'mode': 'standard'},
          'ids': [1],
          'order': [
            [0, 1],
          ],
          'ans': [null],
          'flags': <int>[],
          'remaining': <int>[],
          'elapsed': 0,
        });
        await pumpM5App(tester, env, size: const Size(390, 844));

        await tester.ensureVisible(find.byKey(const ValueKey('home-resume')));
        await tester.tap(find.byKey(const ValueKey('home-resume')));
        await tester.pumpAndSettle();

        expect(find.text(AppStrings.interruptedPdfMissing), findsOneWidget);
        expect(await env.db.snapshotDao.loadState(), isNull);
        expect(find.text(AppStrings.unfinishedBannerTitle), findsNothing);
      },
    );
  });

  group('Home responsive and themes', () {
    testWidgets(
      'no overflow and all actions reachable across sizes and text scales',
      (tester) async {
        final env = await M5Env.create(prefix: 'm5_home_resp_');
        addTearDown(env.dispose);
        const longName =
            'Advanced Algebra and Discrete Mathematics Final Revision Collection 2026 Edition '
            'With Very Long File Name That Must Ellipsize';
        final pdf = await env.seedPdfCopy(
          fileName: 'long.pdf',
          name: longName,
          categoryName: 'Mathematics and Physics Exam Preparation',
        );
        await env.seedQstate(pdf.id, 'fp-1', 1, mistakes: true);
        await env.seedSnapshot(
          pdf.id,
          mode: 'sequential',
          count: 4,
          answerIndex: 0,
        );
        await env.seedExam(
          pdfId: pdf.id,
          pdfName: longName,
          mode: 'sequential',
          finishedAt: '2026-12-24T10:30:00',
          n: 10,
          correct: 8,
          wrong: 1,
          unanswered: 1,
          score: 80,
        );

        const sizes = <Size>[
          Size(320, 568), // small phone
          Size(430, 932), // large phone
          Size(640, 360), // phone landscape / short window
          Size(768, 1024), // tablet portrait
          Size(1024, 768), // tablet landscape
          Size(1440, 900), // desktop
        ];
        for (final size in sizes) {
          for (final scale in const [1.0, 2.0]) {
            await pumpM5App(tester, env, size: size, textScale: scale);
            final tag = '$size @ $scale';

            // Banner actions are reachable.
            for (final key in ['home-resume', 'home-discard']) {
              final finder = find.byKey(ValueKey(key));
              expect(finder, findsOneWidget, reason: '$key $tag');
              await tester.ensureVisible(finder);
              await tester.pumpAndSettle();
              final rect = tester.getRect(finder);
              expect(rect.width, greaterThan(0), reason: '$key $tag');
              expect(
                rect.left,
                greaterThanOrEqualTo(-0.5),
                reason: '$key $tag',
              );
              expect(
                rect.right,
                lessThanOrEqualTo(size.width + 0.5),
                reason: '$key $tag',
              );
            }

            // Quick actions remain present and reachable.
            for (final label in [AppStrings.newExam, AppStrings.statistics]) {
              final finder = find.text(label).last;
              expect(finder, findsOneWidget, reason: '$label $tag');
              await tester.ensureVisible(finder);
              await tester.pumpAndSettle();
              final rect = tester.getRect(finder);
              expect(rect.width, greaterThan(0), reason: '$label $tag');
              expect(
                rect.left,
                greaterThanOrEqualTo(-0.5),
                reason: '$label $tag',
              );
              expect(
                rect.right,
                lessThanOrEqualTo(size.width + 0.5),
                reason: '$label $tag',
              );
            }

            // Recent PDF Start is reachable and long names are present.
            final start = find.byKey(ValueKey('home-start-${pdf.id}'));
            expect(start, findsOneWidget, reason: 'start $tag');
            await tester.ensureVisible(start);
            await tester.pumpAndSettle();
            final rect = tester.getRect(start);
            expect(rect.width, greaterThan(0), reason: 'start $tag');
            expect(
              rect.right,
              lessThanOrEqualTo(size.width + 0.5),
              reason: 'start $tag',
            );
            expect(
              find.text(longName),
              findsOneWidget,
              reason: 'long name $tag',
            );

            // Primary navigation chrome is present for the width.
            if (size.width < 600 || (size.width < 840 && size.height < 480)) {
              expect(
                find.byType(NavigationBar),
                findsOneWidget,
                reason: 'bar $tag',
              );
            } else if (size.width >= 1200) {
              expect(
                find.text('Settings'),
                findsOneWidget,
                reason: 'sidebar $tag',
              );
            } else {
              expect(
                find.text('Settings'),
                findsOneWidget,
                reason: 'rail $tag',
              );
            }
          }
        }
      },
    );

    testWidgets('dark theme renders Home and applies dark brightness', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm5_home_dark_', theme: 'dark');
      addTearDown(env.dispose);
      final pdf = await env.seedPdf(name: 'Algebra', categoryName: 'Math');
      await env.seedSnapshot(pdf.id, mode: 'practice', count: 4);
      await env.seedExam(pdfId: pdf.id, pdfName: 'Algebra', mode: 'standard');
      await pumpM5App(tester, env, size: const Size(390, 844), textScale: 1.5);

      final context = tester.element(find.byType(HomeScreen));
      expect(Theme.of(context).brightness, Brightness.dark);
      expect(find.text(AppStrings.welcomeBack), findsOneWidget);
      expect(find.byKey(const ValueKey('home-resume')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-discard')), findsOneWidget);
    });

    testWidgets(
      'long PDF name is ellipsized on narrow phones and shown in a tooltip',
      (tester) async {
        final env = await M5Env.create(prefix: 'm5_home_long_');
        addTearDown(env.dispose);
        const name =
            'A Very Long PDF File Name That Keeps Going And Going Beyond The Width Of A Small Phone Screen '
            'So That It Must Not Overflow Or Push Buttons Off Screen';
        final pdf = await env.seedPdfCopy(fileName: 'long2.pdf', name: name);
        await pumpM5App(
          tester,
          env,
          size: const Size(320, 568),
          textScale: 2.0,
        );

        final nameFinder = find.text(name);
        await tester.ensureVisible(nameFinder);
        await tester.pumpAndSettle();
        final textWidget = tester.widget<Text>(nameFinder);
        expect(textWidget.maxLines, 1);
        expect(textWidget.overflow, TextOverflow.ellipsis);
        expect(find.byTooltip(name), findsOneWidget);

        final start = find.byKey(ValueKey('home-start-${pdf.id}'));
        await tester.ensureVisible(start);
        await tester.pumpAndSettle();
        expect(tester.getRect(start).right, lessThanOrEqualTo(320.5));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
