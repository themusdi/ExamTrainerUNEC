import 'dart:convert';
import 'dart:io';

import 'package:exam_trainer/app/routes.dart';
import 'package:exam_trainer/services/platform_service.dart';
import 'package:exam_trainer/services/settings_service.dart';
import 'package:exam_trainer/services/update_service.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../m5_test_utils.dart';
import '../m8_test_utils.dart';

String statusText(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const ValueKey('settings-data-status')))
    .data!;

void main() {
  testWidgets('settings screen shows Python sections, values and controls', (
    tester,
  ) async {
    final env = await M5Env.create(prefix: 'm9_ui_set_defaults_');
    addTearDown(env.dispose);
    await pumpM8(tester, env, route: AppRoutes.settings);
    expect(find.text(AppStrings.settings), findsWidgets);
    expect(find.text('Exam Trainer 3.0.0'), findsOneWidget);
    for (final label in [
      AppStrings.settingsAppearance,
      AppStrings.settingsExams,
      AppStrings.settingsYourData,
      AppStrings.settingsLight,
      AppStrings.settingsDark,
      AppStrings.settingsFontSize,
      AppStrings.settingsFontHint,
      AppStrings.settingsFullscreenExams,
      AppStrings.settingsConfirmFinish,
      AppStrings.settingsAutosaveSessions,
      AppStrings.settingsDefaultShuffle,
      AppStrings.settingsDefaultMode,
      AppStrings.settingsDefaultCount,
      AppStrings.settingsDataExplanation,
      AppStrings.settingsBackupNow,
      AppStrings.settingsOpenFolder,
      AppStrings.settingsClearHistory,
    ]) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    expect(find.text('12 pt'), findsOneWidget);
    expect(find.text('Standard'), findsWidgets);
    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(const ValueKey('settings-theme-light')),
          )
          .selected,
      isTrue,
    );
    expect(
      tester
          .widget<ChoiceChip>(find.byKey(const ValueKey('settings-theme-dark')))
          .selected,
      isFalse,
    );
    for (final entry in {
      'settings-fullscreen-exams': false,
      'settings-confirm-finish': true,
      'settings-autosave-sessions': true,
      'settings-default-shuffle': false,
    }.entries) {
      final tile = tester.widget<CheckboxListTile>(
        find.byKey(ValueKey(entry.key)),
      );
      expect(tile.value, entry.value, reason: entry.key);
    }
    final count = tester.widget<TextField>(
      find.byKey(const ValueKey('settings-default-count')),
    );
    expect(count.controller!.text, '30');
    final dataPath = p.join(env.dir.path, 'data');
    expect(find.text(AppStrings.settingsStoredIn(dataPath)), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-data-status')), findsNothing);
  });

  testWidgets(
    'theme and font size change the app and persist across restarts',
    (tester) async {
      final env = await M5Env.create(prefix: 'm9_ui_set_theme_');
      addTearDown(env.dispose);
      await pumpM8(tester, env, route: AppRoutes.settings);
      await tester.tap(find.byKey(const ValueKey('settings-theme-dark')));
      await tester.pumpAndSettle();
      expect(env.state.isDark, isTrue);
      var reopened = await SettingsService.open(env.db);
      expect(reopened.theme, 'dark');

      await tester.tap(find.byKey(const ValueKey('settings-font-inc')));
      await tester.pumpAndSettle();
      expect(find.text('13 pt'), findsOneWidget);
      expect(env.state.fontSize, 13);
      reopened = await SettingsService.open(env.db);
      expect(reopened.fontSize, 13);

      await tester.tap(find.byKey(const ValueKey('settings-font-dec')));
      await tester.pumpAndSettle();
      expect(find.text('12 pt'), findsOneWidget);
      expect((await SettingsService.open(env.db)).fontSize, 12);

      // A fresh app over the same database keeps the dark theme.
      await tester.tap(find.byKey(const ValueKey('settings-theme-dark')));
      await tester.pumpAndSettle();
      await pumpM8(tester, env, route: AppRoutes.settings);
      expect(env.state.isDark, isTrue);
      expect(
        tester
            .widget<ChoiceChip>(
              find.byKey(const ValueKey('settings-theme-dark')),
            )
            .selected,
        isTrue,
      );
      expect(find.text(AppStrings.settingsLight), findsOneWidget);
    },
  );

  testWidgets('font buttons disable at the 9..20 bounds', (tester) async {
    final low = await M5Env.create(prefix: 'm9_ui_set_font_low_', fontSize: 9);
    addTearDown(low.dispose);
    await pumpM8(tester, low, route: AppRoutes.settings);
    expect(find.text('9 pt'), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(
            find.byKey(const ValueKey('settings-font-dec')),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<OutlinedButton>(
            find.byKey(const ValueKey('settings-font-inc')),
          )
          .onPressed,
      isNotNull,
    );

    final high = await M5Env.create(
      prefix: 'm9_ui_set_font_high_',
      fontSize: 20,
    );
    addTearDown(high.dispose);
    await pumpM8(tester, high, route: AppRoutes.settings);
    expect(find.text('20 pt'), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(
            find.byKey(const ValueKey('settings-font-inc')),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<OutlinedButton>(
            find.byKey(const ValueKey('settings-font-dec')),
          )
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('exam checkboxes, mode and count persist and validate', (
    tester,
  ) async {
    final env = await M5Env.create(prefix: 'm9_ui_set_exams_');
    addTearDown(env.dispose);
    await pumpM8(tester, env, route: AppRoutes.settings);

    for (final key in [
      'settings-fullscreen-exams',
      'settings-confirm-finish',
      'settings-autosave-sessions',
      'settings-default-shuffle',
    ]) {
      await tapM8(tester, find.byKey(ValueKey(key)));
    }
    expect(env.settings.fullscreenExams, isTrue);
    expect(env.settings.confirmFinish, isFalse);
    expect(env.settings.autosaveSessions, isFalse);
    expect(env.settings.defaultShuffle, isTrue);

    await tapM8(
      tester,
      find.byKey(const ValueKey('settings-default-mode-standard')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Survival').last);
    await tester.pumpAndSettle();
    expect(env.settings.defaultMode, 'survival');
    expect(
      find.byKey(const ValueKey('settings-default-mode-survival')),
      findsOneWidget,
    );

    final count = find.byKey(const ValueKey('settings-default-count'));
    await tester.enterText(count, '17');
    // Focus loss commits a valid value.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(env.settings.defaultCount, 17);
    expect(tester.widget<TextField>(count).controller!.text, '17');

    // Invalid input on focus loss reverts the field and keeps the stored value.
    await tester.enterText(count, 'abc');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(env.settings.defaultCount, 17);
    expect(tester.widget<TextField>(count).controller!.text, '17');

    // Invalid input on submit (Done) also reverts.
    await tester.enterText(count, '0');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(env.settings.defaultCount, 17);
    expect(tester.widget<TextField>(count).controller!.text, '17');

    await tester.enterText(count, '10000');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(env.settings.defaultCount, 17);

    // Valid submit persists and survives reopening the service.
    await tester.enterText(count, '9999');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(env.settings.defaultCount, 9999);
    final reopened = await SettingsService.open(env.db);
    expect(reopened.fullscreenExams, isTrue);
    expect(reopened.confirmFinish, isFalse);
    expect(reopened.autosaveSessions, isFalse);
    expect(reopened.defaultShuffle, isTrue);
    expect(reopened.defaultMode, 'survival');
    expect(reopened.defaultCount, 9999);
  });

  testWidgets('update card checks stable releases and opens the download', (
    tester,
  ) async {
    final opened = <Uri>[];
    final updates = UpdateService(
      fetch: (_) async => jsonEncode([
        {
          'tag_name': 'v3.1.0',
          'name': 'Exam Trainer 3.1.0',
          'body': '- Faster PDF import',
          'draft': false,
          'prerelease': false,
          'html_url':
              'https://github.com/themusdi/ExamTrainerUNEC/releases/tag/v3.1.0',
          'assets': [
            {
              'name': 'exam-trainer-3.1.0-linux-x86_64.AppImage',
              'browser_download_url': 'https://example.test/exam-trainer-3.1.0-linux-x86_64.AppImage',
              'size': 1,
            },
          ],
        },
        {
          'tag_name': 'v3.0.0-rc1',
          'name': 'RC1',
          'body': 'prerelease',
          'draft': false,
          'prerelease': true,
          'html_url': 'https://example.test/rc1',
          'assets': [],
        },
      ]),
      now: () => DateTime.utc(2026, 12, 31),
      platform: const UpdatePlatform('linux', 'x64'),
      urlOpener: (uri) async {
        opened.add(uri);
        return true;
      },
    );
    final env = await M5Env.create(prefix: 'm9_ui_updates_', updates: updates);
    addTearDown(env.dispose);
    await pumpM8(tester, env, route: AppRoutes.settings);
    expect(find.byKey(const ValueKey('settings-updates-card')), findsOneWidget);
    expect(find.text('Current version: 3.0.0'), findsOneWidget);
    final button = find.byKey(const ValueKey('settings-check-updates'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await waitForM8(
      tester,
      () => find
          .byKey(const ValueKey('settings-update-status'))
          .evaluate()
          .isNotEmpty,
      reason: 'update status shown',
    );
    expect(find.textContaining('Version 3.1.0 is available'), findsOneWidget);
    expect(find.text('Available version: 3.1.0'), findsOneWidget);
    expect(find.textContaining('Faster PDF import'), findsOneWidget);
    final openButton = find.byKey(const ValueKey('settings-open-update'));
    await tester.ensureVisible(openButton);
    await tester.tap(openButton);
    await waitForM8(tester, () => opened.isNotEmpty, reason: 'download opened');
    expect(
      opened.single.toString(),
      'https://example.test/exam-trainer-3.1.0-linux-x86_64.AppImage',
    );
  });

  testWidgets('invalid stored settings are shown with safe defaults', (
    tester,
  ) async {
    final env = await M5Env.create(
      prefix: 'm9_ui_set_invalid_',
      settingsOverrides: {
        'theme': 'neon',
        'font_size': 100,
        'default_mode': 'bogus',
        'default_count': 'many',
        'fullscreen_exams': 1,
        'confirm_finish': 0,
        'autosave_sessions': 0,
        'default_shuffle': 'yes',
      },
    );
    addTearDown(env.dispose);
    await pumpM8(tester, env, route: AppRoutes.settings);
    expect(find.text('20 pt'), findsOneWidget);
    expect(find.text('Standard'), findsWidgets);
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('settings-default-count')),
          )
          .controller!
          .text,
      '30',
    );
    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(const ValueKey('settings-theme-light')),
          )
          .selected,
      isTrue,
    );
    expect(
      tester
          .widget<CheckboxListTile>(
            find.byKey(const ValueKey('settings-fullscreen-exams')),
          )
          .value,
      isTrue,
    );
    expect(
      tester
          .widget<CheckboxListTile>(
            find.byKey(const ValueKey('settings-confirm-finish')),
          )
          .value,
      isFalse,
    );
    expect(
      tester
          .widget<CheckboxListTile>(
            find.byKey(const ValueKey('settings-autosave-sessions')),
          )
          .value,
      isFalse,
    );
    expect(
      tester
          .widget<CheckboxListTile>(
            find.byKey(const ValueKey('settings-default-shuffle')),
          )
          .value,
      isFalse,
    );
    await tapM8(tester, find.byKey(const ValueKey('settings-backup')));
    await waitForM8(
      tester,
      () => find
          .byKey(const ValueKey('settings-data-status'))
          .evaluate()
          .isNotEmpty,
      reason: 'backup status after invalid settings',
    );
    expect(statusText(tester), startsWith('Backup saved: '));
  });

  testWidgets('back up, open folder success/failure and double-confirm clear', (
    tester,
  ) async {
    final opened = <List<String>>[];
    var failOpen = false;
    final platform = PlatformService(
      platform: 'linux',
      run: (executable, args) async {
        opened.add([executable, ...args]);
        if (failOpen) return ProcessResult(1, 1, '', 'boom');
        return ProcessResult(1, 0, '', '');
      },
    );
    final env = await M5Env.create(
      prefix: 'm9_ui_set_data_',
      platformService: platform,
    );
    addTearDown(env.dispose);
    final pdf = await env.seedPdf(name: 'Algebra');
    await env.seedQstate(pdf.id, 'fp1', 1, mistakes: true, note: 'keep me');
    final e1 = await env.seedExam(pdfId: pdf.id, pdfName: 'Algebra');
    final e2 = await env.seedExam(
      pdfId: pdf.id,
      pdfName: 'Algebra',
      finishedAt: '2026-12-23T10:00:00',
    );
    await pumpM8(tester, env, route: AppRoutes.settings);

    final base = p.join(env.dir.path, 'data');

    // Open data folder success.
    await tapM8(tester, find.byKey(const ValueKey('settings-open-folder')));
    await waitForM8(tester, () => opened.length == 1, reason: 'open folder');
    expect(opened.single, ['xdg-open', base]);

    // Failure shows Python's Data folder dialog with the path and error.
    failOpen = true;
    await tapM8(tester, find.byKey(const ValueKey('settings-open-folder')));
    await waitForM8(
      tester,
      () => find.text(AppStrings.settingsFolderTitle).evaluate().isNotEmpty,
      reason: 'folder error dialog',
    );
    expect(find.textContaining(base), findsWidgets);
    expect(find.textContaining('(ProcessException'), findsOneWidget);
    expect(find.textContaining('boom'), findsOneWidget);
    await tester.tap(find.text(AppStrings.ok));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.settingsFolderTitle), findsNothing);

    // Backup now writes a manual backup and shows the basename.
    await tapM8(tester, find.byKey(const ValueKey('settings-backup')));
    await waitForM8(
      tester,
      () => find
          .byKey(const ValueKey('settings-data-status'))
          .evaluate()
          .isNotEmpty,
      reason: 'backup status',
    );
    final status = statusText(tester);
    expect(status, startsWith('Backup saved: '));
    final savedName = status.substring('Backup saved: '.length);
    expect(savedName, endsWith('-manual.db'));
    expect(File(p.join(env.db.backupDir.path, savedName)).existsSync(), isTrue);

    // First confirmation: No keeps the history.
    await tapM8(tester, find.byKey(const ValueKey('settings-clear-history')));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.settingsClearHistoryTitle), findsOneWidget);
    expect(find.text(AppStrings.settingsClearHistoryMessage), findsOneWidget);
    await tester.tap(find.text(AppStrings.no));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.settingsClearHistoryTitle), findsNothing);
    expect(await env.db.examsDao.listExams(), hasLength(2));

    // Second confirmation: No keeps the history too.
    await tapM8(tester, find.byKey(const ValueKey('settings-clear-history')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.yes));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.settingsClearHistoryConfirm), findsOneWidget);
    await tester.tap(find.text(AppStrings.no));
    await tester.pumpAndSettle();
    expect(await env.db.examsDao.listExams(), hasLength(2));

    // Both Yes: clears exams/answers, backs up first, keeps qstate notes.
    await tapM8(tester, find.byKey(const ValueKey('settings-clear-history')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.yes));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.yes));
    await waitForM8(
      tester,
      () =>
          find
              .byKey(const ValueKey('settings-data-status'))
              .evaluate()
              .isNotEmpty &&
          statusText(tester) == AppStrings.settingsHistoryCleared,
      reason: 'history cleared status',
    );
    expect(await env.db.examsDao.listExams(), isEmpty);
    expect(await env.db.examsDao.examAnswers(e1), isEmpty);
    expect(await env.db.examsDao.examAnswers(e2), isEmpty);
    expect(await env.db.qStateDao.listQ(pdfId: pdf.id), hasLength(1));
    expect(
      Directory(env.db.backupDir.path)
          .listSync()
          .whereType<File>()
          .any((f) => f.path.endsWith('-before-clear-history.db')),
      isTrue,
    );
  });
}
