import 'dart:convert';
import 'dart:io';

import 'package:exam_trainer/app/routes.dart';
import 'package:exam_trainer/controllers/setup_controller.dart';
import 'package:exam_trainer/data/models/exam_models.dart';
import 'package:exam_trainer/ui/screens/setup_screen.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:exam_trainer/ui/widgets/mode_card.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../m5_test_utils.dart';

Future<void> pumpSetup(
  WidgetTester tester,
  M5Env env, {
  Size size = const Size(1280, 900),
  double textScale = 1.0,
  Object? arguments,
}) {
  return pumpM5App(
    tester,
    env,
    size: size,
    textScale: textScale,
    route: AppRoutes.setup,
    arguments: arguments,
  );
}

Future<void> tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  expect(finder, findsOneWidget, reason: key);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  final finder = find.text(text);
  expect(finder, findsOneWidget, reason: text);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> enterKey(WidgetTester tester, String key, String text) async {
  final finder = find.byKey(ValueKey(key));
  expect(finder, findsOneWidget, reason: key);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.enterText(finder, text);
  await tester.pump();
}

CheckboxListTile shuffleTile(WidgetTester tester) {
  return tester.widget<CheckboxListTile>(
    find.byKey(const ValueKey('setup-shuffle')),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Setup PDF selection and browsing', () {
    testWidgets(
      'empty library Browse imports, selects the PDF and loads the bank',
      (tester) async {
        final env = await M5Env.create(prefix: 'm5_setup_empty_');
        addTearDown(env.dispose);
        env.picker.enqueue([M5Env.fixturePath('sample_40.pdf')]);
        await pumpSetup(tester, env, size: const Size(390, 844));

        expect(find.text(AppStrings.setupTitle), findsWidgets);
        expect(find.text(AppStrings.noPdfTitle), findsOneWidget);
        expect(find.text(AppStrings.noPdfMessage), findsOneWidget);
        expect(find.text(AppStrings.browseForPdf), findsOneWidget);

        await tapText(tester, AppStrings.browseForPdf);

        expect(env.picker.calls, 1);
        expect((await env.db.pdfDao.listPdfs()).length, 1);
        expect(
          find.byKey(const ValueKey('setup-pdf-selector')),
          findsOneWidget,
        );
        expect(find.text('✔  40 questions  (#1 – #40)'), findsOneWidget);
        expect(find.text('Configure: Standard mode'), findsOneWidget);
        expect(find.textContaining('sample_40'), findsWidgets);
        expect(find.text(AppStrings.noPdfTitle), findsNothing);
      },
    );

    testWidgets(
      'Browse cancel, invalid file and a second PDF keep a valid selection',
      (tester) async {
        final env = await M5Env.create(prefix: 'm5_setup_browse_');
        addTearDown(env.dispose);
        final first = await env.seedPdf(name: 'Algebra');
        await env.settings.set('last_pdf_id', first.id);
        await pumpSetup(tester, env, size: const Size(390, 844));

        // Cancel the picker.
        env.picker.enqueue(const []);
        await tapKey(tester, 'setup-browse');
        expect(env.picker.calls, 1);
        expect(find.text('✔  40 questions  (#1 – #40)'), findsOneWidget);

        // Invalid file -> Import error dialog, selection unchanged.
        final bad = File(p.join(env.dir.path, 'broken.pdf'))
          ..writeAsStringSync('nope');
        env.picker.enqueue([bad.path]);
        await tapKey(tester, 'setup-browse');
        expect(find.text(AppStrings.importTitle), findsOneWidget);
        expect(find.textContaining('broken.pdf:'), findsOneWidget);
        await dismissMessageDialog(tester);
        expect(find.text('✔  40 questions  (#1 – #40)'), findsOneWidget);
        expect(find.textContaining('Algebra'), findsWidgets);

        // Valid second PDF -> imported, selected and opened.
        final extra = File(p.join(env.dir.path, 'Extra.pdf'))
          ..writeAsBytesSync(
            File(M5Env.fixturePath('azerbaijani.pdf')).readAsBytesSync(),
          );
        env.picker.enqueue([extra.path]);
        await tapKey(tester, 'setup-browse');
        expect(env.picker.calls, 3);
        expect((await env.db.pdfDao.listPdfs()).length, 2);
        expect(find.text('✔  4 questions  (#1 – #4)'), findsOneWidget);
        expect(find.textContaining('Extra'), findsWidgets);
        expect(find.textContaining('Algebra'), findsNothing);
      },
    );

    testWidgets('dropdown opens and switches the selected PDF and bank', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm5_setup_dropdown_');
      addTearDown(env.dispose);
      final algebra = await env.seedPdf(name: 'Algebra');
      final beta = await env.seedPdfCopy(
        fixture: 'azerbaijani.pdf',
        fileName: 'beta.pdf',
        name: 'Beta',
      );
      await env.settings.set('last_pdf_id', algebra.id);
      await pumpSetup(tester, env, size: const Size(1280, 900));

      expect(find.text('✔  40 questions  (#1 – #40)'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('setup-pdf-selector')));
      await tester.pumpAndSettle();
      final betaItem = find.text(SetupController.pdfLabel(beta));
      expect(betaItem, findsWidgets);
      await tester.tap(betaItem.last);
      await tester.pumpAndSettle();

      expect(find.text('✔  4 questions  (#1 – #4)'), findsOneWidget);
      expect(find.text(SetupController.pdfLabel(beta)), findsOneWidget);
    });

    testWidgets(
      'unreadable selected PDF shows the error dialog and error status',
      (tester) async {
        final env = await M5Env.create(prefix: 'm5_setup_unreadable_');
        addTearDown(env.dispose);
        final copy = File(p.join(env.dir.path, 'gone.pdf'))
          ..writeAsBytesSync(
            File(M5Env.fixturePath('sample_40.pdf')).readAsBytesSync(),
          );
        await env.seedPdf(sourcePath: copy.path, name: 'Algebra');
        copy.deleteSync();
        await pumpSetup(tester, env, size: const Size(1280, 900));

        expect(find.text('Cannot open "Algebra"'), findsOneWidget);
        await dismissMessageDialog(tester);
        expect(find.text(AppStrings.pdfOpenFailed), findsNWidgets(2));
        expect(find.text(AppStrings.waitingPdf), findsNothing);
        expect(find.text('Configure: Standard mode'), findsOneWidget);

        // Pressing Start without a loaded bank does nothing and shows no dialog.
        await tapKey(tester, 'setup-start');
        expect(await env.db.snapshotDao.loadState(), isNull);
        expect(find.text(AppStrings.unfinishedExamTitle), findsNothing);
      },
    );

    testWidgets(
      'long PDF name is ellipsized in the selector with its full tooltip',
      (tester) async {
        const name =
            'A Very Long Algebra and Discrete Mathematics PDF Name That Must Fit Inside The Selector '
            'On A Small Phone Without Overflowing Anything';
        final env = await M5Env.create(prefix: 'm5_setup_long_');
        addTearDown(env.dispose);
        await env.seedPdfCopy(fileName: 'longsetup.pdf', name: name);
        await pumpSetup(
          tester,
          env,
          size: const Size(320, 568),
          textScale: 2.0,
        );

        final label = find.text(
          SetupController.pdfLabel((await env.db.pdfDao.listPdfs()).single),
        );
        expect(label, findsOneWidget);
        final text = tester.widget<Text>(label);
        expect(text.maxLines, 1);
        expect(text.overflow, TextOverflow.ellipsis);
        expect(
          find.byTooltip(
            SetupController.pdfLabel((await env.db.pdfDao.listPdfs()).single),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Setup configuration', () {
    testWidgets(
      'saved defaults drive mode, range, count, shuffle and pool feedback',
      (tester) async {
        final env = await M5Env.create(prefix: 'm5_setup_defaults_');
        addTearDown(env.dispose);
        final pdf = await env.seedPdf(name: 'Algebra');
        await env.settings.set('last_pdf_id', pdf.id);
        await env.settings.set('default_mode', 'practice');
        await env.settings.set('default_count', 5);
        await env.settings.set('default_shuffle', true);
        await env.settings.set('last_range', '2-6');
        await pumpSetup(tester, env);

        expect(find.text('Configure: Practice mode'), findsOneWidget);
        expect(
          tester
              .widget<ModeCard>(find.byKey(const ValueKey('mode-practice')))
              .selected,
          isTrue,
        );
        expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('setup-range')))
              .controller!
              .text,
          '2-6',
        );
        expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('setup-count')))
              .controller!
              .text,
          '5',
        );
        expect(shuffleTile(tester).value, isTrue);
        expect(find.text('Pool: 5 questions'), findsOneWidget);
        expect(find.byKey(const ValueKey('setup-minutes')), findsNothing);
        expect(find.byKey(const ValueKey('setup-lives')), findsNothing);
      },
    );

    testWidgets('Start persists settings and builds the exam config', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm5_setup_start_');
      addTearDown(env.dispose);
      final pdf = await env.seedPdf(name: 'Algebra');
      await pumpSetup(tester, env);

      await enterKey(tester, 'setup-range', '2-5');
      await enterKey(tester, 'setup-count', '3');
      await tapKey(tester, 'setup-shuffle');
      expect(shuffleTile(tester).value, isTrue);
      expect(find.text('Pool: 4 questions'), findsOneWidget);

      await tapKey(tester, 'setup-start');

      expect(find.text(AppStrings.unfinishedExamTitle), findsNothing);
      final session = env.state.currentSession!;
      expect(session.config.pdfId, pdf.id);
      expect(session.config.mode, 'standard');
      expect(session.config.pool, [2, 3, 4, 5]);
      expect(session.config.count, 3);
      expect(session.config.shuffleOptions, isTrue);
      expect(session.ids.length, 3);
      expect(env.settings.get('last_pdf_id'), pdf.id);
      expect(env.settings.get('default_mode'), 'standard');
      expect(env.settings.get('default_count'), 3);
      expect(env.settings.get('default_shuffle'), isTrue);
      expect(env.settings.get('last_range'), '2-5');
      expect(await env.db.snapshotDao.loadState(), isNotNull);
    });

    testWidgets(
      'validation warnings block Start for empty pool and invalid count',
      (tester) async {
        final env = await M5Env.create(prefix: 'm5_setup_validate_');
        addTearDown(env.dispose);
        await env.seedPdf(name: 'Algebra');
        await pumpSetup(tester, env);

        await enterKey(tester, 'setup-range', '999');
        expect(find.textContaining('Pool: 0 questions'), findsOneWidget);
        await tapKey(tester, 'setup-start');
        expect(find.text(AppStrings.newExam), findsWidgets);
        expect(find.text(AppStrings.emptyPoolWarning), findsOneWidget);
        await dismissMessageDialog(tester);
        expect(env.state.currentSession, isNull);
        expect(await env.db.snapshotDao.loadState(), isNull);
        expect(env.settings.get('last_pdf_id'), isNull);

        await enterKey(tester, 'setup-range', '');
        await enterKey(tester, 'setup-count', 'abc');
        await tapKey(tester, 'setup-start');
        expect(find.text(AppStrings.invalidCountWarning), findsOneWidget);
        await dismissMessageDialog(tester);
        expect(env.state.currentSession, isNull);
      },
    );

    testWidgets('timed mode validates minutes and starts with the time limit', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm5_setup_timed_');
      addTearDown(env.dispose);
      await env.seedPdf(name: 'Algebra');
      await pumpSetup(tester, env);

      await tapKey(tester, 'mode-timed');
      expect(find.text('Configure: Timed mode'), findsOneWidget);
      expect(find.text(AppStrings.timeLimitMinutes), findsOneWidget);
      expect(find.text(AppStrings.timedNote), findsOneWidget);

      await enterKey(tester, 'setup-minutes', 'abc');
      await tapKey(tester, 'setup-start');
      expect(find.text(AppStrings.invalidMinutesWarning), findsOneWidget);
      await dismissMessageDialog(tester);
      expect(env.state.currentSession, isNull);

      await enterKey(tester, 'setup-minutes', '12,5');
      await tapKey(tester, 'setup-start');
      final session = env.state.currentSession!;
      expect(session.config.mode, 'timed');
      expect(session.config.timeLimitMin, 12.5);
    });

    testWidgets(
      'survival mode validates lives and starts with maximum questions',
      (tester) async {
        final env = await M5Env.create(prefix: 'm5_setup_survival_');
        addTearDown(env.dispose);
        await env.seedPdf(name: 'Algebra');
        await pumpSetup(tester, env);

        await tapKey(tester, 'mode-survival');
        expect(find.text('Configure: Survival mode'), findsOneWidget);
        expect(find.text(AppStrings.maximumQuestions), findsOneWidget);
        expect(find.text(AppStrings.lives), findsOneWidget);
        expect(find.text(AppStrings.survivalNote), findsOneWidget);

        await enterKey(tester, 'setup-lives', '0');
        await tapKey(tester, 'setup-start');
        expect(find.text(AppStrings.invalidLivesWarning), findsOneWidget);
        await dismissMessageDialog(tester);
        expect(env.state.currentSession, isNull);

        await enterKey(tester, 'setup-lives', '3');
        await tapKey(tester, 'setup-start');
        final session = env.state.currentSession!;
        expect(session.config.mode, 'survival');
        expect(session.config.lives, 3);
      },
    );

    testWidgets(
      'endless mode hides the count field and saves count 0 without overwriting default_count',
      (tester) async {
        final env = await M5Env.create(prefix: 'm5_setup_endless_');
        addTearDown(env.dispose);
        await env.seedPdf(name: 'Algebra');
        await pumpSetup(tester, env);

        await tapKey(tester, 'mode-endless');
        expect(find.text('Configure: Endless mode'), findsOneWidget);
        expect(find.byKey(const ValueKey('setup-count')), findsNothing);
        expect(find.byKey(const ValueKey('setup-all')), findsNothing);
        expect(find.text(AppStrings.endlessNote), findsOneWidget);

        await tapKey(tester, 'setup-start');
        final session = env.state.currentSession!;
        expect(session.config.mode, 'endless');
        expect(session.config.count, 0);
        expect(env.settings.get('default_count'), 30);
        expect(env.settings.get('default_mode'), 'endless');
      },
    );

    testWidgets('count larger than the pool shows info, then starts capped', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm5_setup_capped_');
      addTearDown(env.dispose);
      final pdf = await env.seedPdf(name: 'Algebra');
      await pumpSetup(tester, env);

      await enterKey(tester, 'setup-range', '1-2');
      await enterKey(tester, 'setup-count', '30');
      await tapKey(tester, 'setup-start');
      expect(find.text(AppStrings.poolTooSmallInfo(2)), findsOneWidget);
      expect(await env.db.snapshotDao.loadState(), isNull);
      expect(env.state.currentSession, isNull);

      await dismissMessageDialog(tester);
      final session = env.state.currentSession!;
      expect(session.config.pool, [1, 2]);
      expect(session.config.count, 2);
      expect(session.ids.length, 2);
      expect(env.settings.get('last_pdf_id'), pdf.id);
    });

    testWidgets(
      'preset route shows the fixed pool, hides range and starts revision from mistakes',
      (tester) async {
        final env = await M5Env.create(prefix: 'm5_setup_preset_');
        addTearDown(env.dispose);
        final pdf = await env.seedPdf(name: 'Algebra');
        await env.settings.set('default_count', 2);
        await env.settings.set('last_range', 'old-range');
        await pumpSetup(
          tester,
          env,
          arguments: {
            'pdf_id': pdf.id,
            'mode': 'sequential',
            'preset': {
              'pool': [1, 2, 3],
              'source': 'mistakes',
              'source_label': 'Active mistakes',
              'revision': true,
            },
          },
        );

        expect(find.text(AppStrings.questionPool), findsOneWidget);
        expect(find.text('Active mistakes  -  3 questions'), findsOneWidget);
        expect(find.byKey(const ValueKey('setup-range')), findsNothing);
        expect(find.text('Configure: Sequential mode'), findsOneWidget);
        expect(find.text(AppStrings.sequentialNote), findsOneWidget);

        await tapKey(tester, 'setup-start');
        final session = env.state.currentSession!;
        expect(session.config.mode, 'sequential');
        expect(session.config.pool, [1, 2, 3]);
        expect(session.config.count, 2);
        expect(session.config.source, 'mistakes');
        expect(session.config.sourceLabel, 'Active mistakes');
        expect(session.config.revision, isTrue);
        expect(env.settings.get('last_range'), 'old-range');
        expect(env.settings.get('default_count'), 2);
      },
    );
  });

  group('Setup mode cards and keyboard', () {
    testWidgets(
      'touch selects all six mode cards and shows their fields and notes',
      (tester) async {
        final env = await M5Env.create(prefix: 'm5_setup_modes_');
        addTearDown(env.dispose);
        await env.seedPdf(name: 'Algebra');
        await pumpSetup(tester, env);

        for (final m in modeOrder) {
          await tapKey(tester, 'mode-$m');
          final card = tester.widget<ModeCard>(find.byKey(ValueKey('mode-$m')));
          expect(card.selected, isTrue, reason: m);
          expect(
            find.text(AppStrings.configureMode(modes[m]!['label']!)),
            findsOneWidget,
            reason: m,
          );
          expect(
            find.byKey(const ValueKey('setup-count')),
            m == 'endless' ? findsNothing : findsOneWidget,
            reason: 'count $m',
          );
          expect(
            find.byKey(const ValueKey('setup-minutes')),
            m == 'timed' ? findsOneWidget : findsNothing,
            reason: 'minutes $m',
          );
          expect(
            find.byKey(const ValueKey('setup-lives')),
            m == 'survival' ? findsOneWidget : findsNothing,
            reason: 'lives $m',
          );
          final note = switch (m) {
            'sequential' => AppStrings.sequentialNote,
            'endless' => AppStrings.endlessNote,
            'survival' => AppStrings.survivalNote,
            'timed' => AppStrings.timedNote,
            _ => null,
          };
          if (note != null) {
            expect(find.text(note), findsOneWidget, reason: 'note $m');
          }
        }
      },
    );

    testWidgets(
      'mode cards are keyboard operable with Enter, Space and arrow keys',
      (tester) async {
        final env = await M5Env.create(prefix: 'm5_setup_keys_');
        addTearDown(env.dispose);
        await env.seedPdf(name: 'Algebra');
        await pumpSetup(tester, env);

        FocusNode nodeFor(String m) {
          final ink = tester.widget<InkWell>(
            find.descendant(
              of: find.byKey(ValueKey('mode-$m')),
              matching: find.byType(InkWell),
            ),
          );
          return ink.focusNode!;
        }

        bool selected(String m) =>
            tester.widget<ModeCard>(find.byKey(ValueKey('mode-$m'))).selected;

        // Focus a mode card and press Enter: it selects the card, it must not start an exam.
        nodeFor('timed').requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(selected('timed'), isTrue);
        expect(env.state.currentSession, isNull);
        expect(await env.db.snapshotDao.loadState(), isNull);

        // Space activates another focused card.
        nodeFor('practice').requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(selected('practice'), isTrue);

        // Arrow keys move selection and focus through modeOrder (with wrap-around).
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(selected('sequential'), isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(selected('endless'), isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
        expect(selected('sequential'), isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
        expect(selected('practice'), isTrue);
      },
    );

    testWidgets(
      'Enter starts when no control is focused, but not while editing a field',
      (tester) async {
        final env = await M5Env.create(prefix: 'm5_setup_enter_');
        addTearDown(env.dispose);
        await env.seedPdf(name: 'Algebra');
        await pumpSetup(tester, env);

        await tapKey(tester, 'setup-range');
        await tester.enterText(
          find.byKey(const ValueKey('setup-range')),
          '1-5',
        );
        await tester.enterText(find.byKey(const ValueKey('setup-count')), '5');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(env.state.currentSession, isNull);
        expect(await env.db.snapshotDao.loadState(), isNull);

        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(env.state.currentSession, isNotNull);
        expect(env.state.currentSession!.config.pool, [1, 2, 3, 4, 5]);
        expect(await env.db.snapshotDao.loadState(), isNotNull);
      },
    );
  });

  group('Setup unfinished exam guard', () {
    Future<M5Env> seedGuard(WidgetTester tester, {bool autosave = true}) async {
      final env = await M5Env.create(prefix: 'm5_setup_guard_');
      addTearDown(env.dispose);
      await env.settings.set('autosave_sessions', autosave);
      final pdf = await env.seedPdf(name: 'Algebra');
      await env.seedSnapshot(
        pdf.id,
        mode: 'sequential',
        count: 4,
        answerIndex: 0,
        optionIndex: 1,
      );
      return env;
    }

    testWidgets(
      'existing snapshot opens the guard; Cancel keeps snapshot and does not start',
      (tester) async {
        final env = await seedGuard(tester);
        final before = jsonEncode(await env.db.snapshotDao.loadState());
        await pumpSetup(tester, env, size: const Size(390, 844));

        await tapKey(tester, 'setup-start');
        expect(find.text(AppStrings.unfinishedExamTitle), findsOneWidget);
        expect(find.text(AppStrings.unfinishedExamMessage), findsOneWidget);
        expect(find.text(AppStrings.cancel), findsOneWidget);
        expect(find.text(AppStrings.discard), findsOneWidget);
        expect(find.text(AppStrings.resume), findsOneWidget);

        await tapText(tester, AppStrings.cancel);

        expect(find.text(AppStrings.unfinishedExamTitle), findsNothing);
        expect(env.state.currentSession, isNull);
        expect(jsonEncode(await env.db.snapshotDao.loadState()), before);
        // Settings are saved before the guard, as in Python.
        expect(env.settings.get('last_pdf_id'), isNotNull);
      },
    );

    testWidgets(
      'guard Resume restores the saved exam and ignores the new configuration',
      (tester) async {
        final env = await seedGuard(tester);
        final old = (await env.db.snapshotDao.loadState()) as Map;
        await pumpSetup(tester, env, size: const Size(390, 844));

        await tapKey(tester, 'mode-practice');
        await tapKey(tester, 'setup-start');
        await tapText(tester, AppStrings.resume);

        final session = env.state.currentSession!;
        expect(session.config.mode, 'sequential');
        expect(session.ids, old['ids']);
        expect(session.ans, old['ans']);
        // The exam screen autosaves its elapsed time, so compare the restored data.
        final saved = (await env.db.snapshotDao.loadState()) as Map;
        expect(saved['config'], old['config']);
        expect(saved['ids'], old['ids']);
        expect(saved['ans'], old['ans']);
        expect(
          find.byKey(const ValueKey('exam-question-counter')),
          findsOneWidget,
        );
      },
    );

    testWidgets('guard Discard starts the new exam and replaces the snapshot', (
      tester,
    ) async {
      final env = await seedGuard(tester);
      final before = jsonEncode(await env.db.snapshotDao.loadState());
      await pumpSetup(tester, env, size: const Size(390, 844));

      await tapKey(tester, 'setup-start');
      await tapText(tester, AppStrings.discard);

      final session = env.state.currentSession!;
      expect(session.config.mode, 'standard');
      expect(session.config.pool.length, 40);
      final after = jsonEncode(await env.db.snapshotDao.loadState());
      expect(after, isNot(before));
      expect((session.toState())['config'], isNotNull);
    });

    testWidgets('guard Escape cancels and keeps the snapshot', (tester) async {
      final env = await seedGuard(tester);
      final before = jsonEncode(await env.db.snapshotDao.loadState());
      await pumpSetup(tester, env, size: const Size(390, 844));

      await tapKey(tester, 'setup-start');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.unfinishedExamTitle), findsNothing);
      expect(env.state.currentSession, isNull);
      expect(jsonEncode(await env.db.snapshotDao.loadState()), before);
    });

    testWidgets(
      'autosave off still prompts; Cancel keeps snapshot and Discard clears it',
      (tester) async {
        final env = await seedGuard(tester, autosave: false);
        final before = jsonEncode(await env.db.snapshotDao.loadState());
        await pumpSetup(tester, env, size: const Size(390, 844));

        await tapKey(tester, 'setup-start');
        expect(find.text(AppStrings.unfinishedExamTitle), findsOneWidget);
        await tapText(tester, AppStrings.cancel);
        expect(jsonEncode(await env.db.snapshotDao.loadState()), before);

        await tapKey(tester, 'setup-start');
        expect(find.text(AppStrings.unfinishedExamTitle), findsOneWidget);
        await tapText(tester, AppStrings.discard);

        expect(env.state.currentSession, isNotNull);
        expect(await env.db.snapshotDao.loadState(), isNull);
      },
    );

    testWidgets('autosave off with no snapshot starts without saving one', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm5_setup_noautosave_');
      addTearDown(env.dispose);
      await env.settings.set('autosave_sessions', false);
      await env.seedPdf(name: 'Algebra');
      await pumpSetup(tester, env);

      await tapKey(tester, 'setup-start');
      expect(find.text(AppStrings.unfinishedExamTitle), findsNothing);
      expect(env.state.currentSession, isNotNull);
      expect(await env.db.snapshotDao.loadState(), isNull);
    });

    testWidgets(
      'guard dialog fits a small phone with large text and Cancel is reachable',
      (tester) async {
        final env = await seedGuard(tester);
        final before = jsonEncode(await env.db.snapshotDao.loadState());
        await pumpSetup(
          tester,
          env,
          size: const Size(320, 568),
          textScale: 2.0,
        );

        await tapKey(tester, 'setup-start');
        expect(find.text(AppStrings.unfinishedExamTitle), findsOneWidget);
        for (final label in [
          AppStrings.cancel,
          AppStrings.discard,
          AppStrings.resume,
        ]) {
          final finder = find.text(label);
          expect(finder, findsOneWidget, reason: label);
          final rect = tester.getRect(finder);
          expect(rect.left, greaterThanOrEqualTo(0), reason: label);
          expect(rect.top, greaterThanOrEqualTo(0), reason: label);
          expect(rect.right, lessThanOrEqualTo(320), reason: label);
          expect(rect.bottom, lessThanOrEqualTo(568), reason: label);
        }
        await tapText(tester, AppStrings.cancel);
        expect(jsonEncode(await env.db.snapshotDao.loadState()), before);
      },
    );
  });

  group('Setup responsive, keyboard insets and dark theme', () {
    testWidgets(
      'no overflow and key controls reachable across sizes and scales',
      (tester) async {
        final env = await M5Env.create(prefix: 'm5_setup_resp_');
        addTearDown(env.dispose);
        const longName =
            'Advanced Algebra and Discrete Mathematics Final Revision Collection 2026 Edition '
            'With A Very Long PDF Name';
        await env.seedPdfCopy(
          fileName: 'setup-long.pdf',
          name: longName,
          categoryName: 'Mathematics and Physics Exam Preparation',
        );

        const sizes = <Size>[
          Size(320, 568),
          Size(430, 932),
          Size(640, 360),
          Size(768, 1024),
          Size(1024, 768),
          Size(1440, 900),
        ];
        for (final size in sizes) {
          for (final scale in const [1.0, 2.0]) {
            await pumpSetup(tester, env, size: size, textScale: scale);
            final tag = '$size @ $scale';

            for (final m in modeOrder) {
              final card = find.byKey(ValueKey('mode-$m'));
              expect(card, findsOneWidget, reason: 'card $m $tag');
              await tester.ensureVisible(card);
              await tester.pumpAndSettle();
              final rect = tester.getRect(card);
              expect(
                rect.left,
                greaterThanOrEqualTo(-0.5),
                reason: 'card $m $tag',
              );
              expect(
                rect.right,
                lessThanOrEqualTo(size.width + 0.5),
                reason: 'card $m $tag',
              );
            }

            // Exercise the densest and most field-heavy layouts at every size.
            for (final m in ['timed', 'survival', 'standard']) {
              await tapKey(tester, 'mode-$m');
              expect(tester.takeException(), isNull, reason: 'mode $m $tag');
              for (final key in ['setup-pdf-selector', 'setup-browse']) {
                final finder = find.byKey(ValueKey(key));
                expect(finder, findsOneWidget, reason: '$key $tag');
                await tester.ensureVisible(finder);
                await tester.pumpAndSettle();
                final rect = tester.getRect(finder);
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
            }

            final start = find.byKey(const ValueKey('setup-start'));
            expect(start, findsOneWidget, reason: 'start $tag');
            await tester.ensureVisible(start);
            await tester.pumpAndSettle();
            final startRect = tester.getRect(start);
            expect(startRect.width, greaterThan(0), reason: 'start $tag');
            expect(
              startRect.left,
              greaterThanOrEqualTo(-0.5),
              reason: 'start $tag',
            );
            expect(
              startRect.right,
              lessThanOrEqualTo(size.width + 0.5),
              reason: 'start $tag',
            );
            expect(tester.takeException(), isNull, reason: 'end $tag');
          }
        }
      },
    );

    testWidgets(
      'keyboard insets keep the focused field and Start reachable on a phone',
      (tester) async {
        addTearDown(tester.view.resetViewInsets);
        final env = await M5Env.create(prefix: 'm5_setup_keyboard_');
        addTearDown(env.dispose);
        await env.seedPdf(name: 'Algebra');
        await pumpSetup(tester, env, size: const Size(390, 844));

        const keyboard = 300.0;
        tester.view.viewInsets = const FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();

        final range = find.byKey(const ValueKey('setup-range'));
        await tester.ensureVisible(range);
        await tester.tap(range);
        await tester.pumpAndSettle();
        final rangeRect = tester.getRect(range);
        expect(rangeRect.top, greaterThanOrEqualTo(0));
        expect(rangeRect.bottom, lessThanOrEqualTo(844 - keyboard + 1));

        final start = find.byKey(const ValueKey('setup-start'));
        await tester.ensureVisible(start);
        await tester.pumpAndSettle();
        final startRect = tester.getRect(start);
        expect(startRect.top, greaterThanOrEqualTo(0));
        expect(startRect.bottom, lessThanOrEqualTo(844 - keyboard + 1));
        expect(startRect.left, greaterThanOrEqualTo(0));
        expect(startRect.right, lessThanOrEqualTo(390));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('dark theme renders Setup and applies dark brightness', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm5_setup_dark_', theme: 'dark');
      addTearDown(env.dispose);
      await env.seedPdf(name: 'Algebra', categoryName: 'Math');
      await pumpSetup(tester, env, size: const Size(390, 844), textScale: 1.5);

      final context = tester.element(find.byType(SetupScreen));
      expect(Theme.of(context).brightness, Brightness.dark);
      expect(find.text(AppStrings.setupTitle), findsWidgets);
      expect(find.byKey(const ValueKey('setup-pdf-selector')), findsOneWidget);
      expect(find.byKey(const ValueKey('mode-standard')), findsOneWidget);
      expect(find.byKey(const ValueKey('setup-start')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
