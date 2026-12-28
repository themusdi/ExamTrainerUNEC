import 'dart:io';

import 'package:exam_trainer/services/settings_service.dart';
import 'package:exam_trainer/ui/dialogs/help_content.dart';
import 'package:exam_trainer/ui/dialogs/help_dialog.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../m5_test_utils.dart';
import '../m8_test_utils.dart';

/// Waits on frames + the real event loop until [check] returns true.
Future<void> waitUntil(
  WidgetTester tester,
  Future<bool> Function() check, {
  Duration timeout = const Duration(seconds: 15),
  String reason = 'condition',
}) async {
  final end = DateTime.now().add(timeout);
  while (true) {
    final ok = await tester.runAsync(check) ?? false;
    if (ok) break;
    if (DateTime.now().isAfter(end)) fail('Timed out waiting for $reason');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 30));
  }
  await tester.pump();
}

Finder inHelp(Finder finder) =>
    find.descendant(of: find.byType(HelpDialog), matching: finder);

void main() {
  testWidgets(
    'first-run help opens after 500 ms, writes seen_help and opens once',
    (tester) async {
      final env = await M5Env.create(
        prefix: 'm9_ui_help_first_',
        settingsOverrides: {'seen_help': false},
      );
      addTearDown(env.dispose);
      await pumpM8(tester, env, settle: false);
      // Python writes seen_help before the 500 ms timer fires.
      expect(env.settings.seenHelp, isTrue);
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.text(AppStrings.helpTitle), findsNothing);
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.helpTitle), findsOneWidget);
      expect((await SettingsService.open(env.db)).seenHelp, isTrue);

      await tester.tap(find.byKey(const ValueKey('help-got-it')));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.helpTitle), findsNothing);

      // Next launch over the same settings has no first-run dialog.
      await pumpM8(tester, env, settle: false);
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.helpTitle), findsNothing);
    },
  );

  testWidgets(
    'help dialog shows all three tabs with Python content and Got it',
    (tester) async {
      final env = await M5Env.create(prefix: 'm9_ui_help_content_');
      addTearDown(env.dispose);
      await pumpM8(tester, env);
      // Open through the desktop header button.
      await tester.tap(find.text(AppStrings.helpDesktopLabel));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.helpTitle), findsOneWidget);
      expect(find.byType(Tab), findsNWidgets(3));
      expect(inHelp(find.text(AppStrings.gettingStarted)), findsOneWidget);
      expect(inHelp(find.text(AppStrings.keyboardAndMouse)), findsOneWidget);
      expect(inHelp(find.text(AppStrings.tips)), findsOneWidget);

      // Getting started: every Python step is present in the scrollable list.
      for (final step in helpSteps) {
        final title = inHelp(find.text(step.title));
        await tester.ensureVisible(title.first);
        await tester.pump();
        expect(title, findsOneWidget, reason: step.title);
      }

      await tester.tap(inHelp(find.text(AppStrings.keyboardAndMouse)));
      await tester.pumpAndSettle();
      for (final section in helpKeySections) {
        final heading = inHelp(find.text(section.title));
        await tester.ensureVisible(heading.first);
        await tester.pump();
        expect(heading, findsOneWidget, reason: section.title);
        final first = section.rows.first;
        expect(inHelp(find.text(first.description)), findsOneWidget);
      }

      await tester.tap(inHelp(find.text(AppStrings.tips)));
      await tester.pumpAndSettle();
      for (final tip in helpTips) {
        final text = inHelp(find.text(tip));
        await tester.ensureVisible(text.first);
        await tester.pump();
        expect(text, findsOneWidget, reason: tip);
      }

      await tester.tap(find.byKey(const ValueKey('help-got-it')));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.helpTitle), findsNothing);
    },
  );

  testWidgets('F1 and Esc open/close help and keep a single instance', (
    tester,
  ) async {
    final env = await M5Env.create(prefix: 'm9_ui_help_keys_');
    addTearDown(env.dispose);
    await pumpM8(tester, env);
    await tester.sendKeyEvent(LogicalKeyboardKey.f1);
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.helpTitle), findsOneWidget);
    expect(find.byType(Dialog), findsOneWidget);
    // A second F1 must not stack another dialog.
    await tester.sendKeyEvent(LogicalKeyboardKey.f1);
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.helpTitle), findsOneWidget);
    expect(find.byType(Dialog), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.helpTitle), findsNothing);
  });

  testWidgets('help works on a narrow phone and keeps its content', (
    tester,
  ) async {
    final env = await M5Env.create(prefix: 'm9_ui_help_phone_', theme: 'dark');
    addTearDown(env.dispose);
    await pumpM8(tester, env, size: const Size(320, 568), textScale: 2.0);
    // Use the phone overflow menu entry.
    await tester.tap(find.byTooltip('More actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.helpMenuLabel));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.helpTitle), findsOneWidget);
    expect(inHelp(find.text(AppStrings.gotIt)), findsOneWidget);
    final tipsTab = inHelp(find.text(AppStrings.tips));
    await tester.ensureVisible(tipsTab.first);
    await tester.pumpAndSettle();
    await tester.tap(tipsTab.first);
    await tester.pumpAndSettle();
    expect(inHelp(find.text(helpTips.first)), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('help-got-it')));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.helpTitle), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'legacy PDF from v1 settings imports automatically after 900 ms',
    (tester) async {
      final env = await M5Env.create(prefix: 'm9_ui_help_legacy_');
      addTearDown(env.dispose);
      final legacy = copyFixture(env, 'sample_40.pdf', 'Legacy exam.pdf');
      final before = File(legacy).readAsBytesSync();
      await pumpM8(tester, env, legacyFilePath: legacy, settle: false);
      await tester.pump(const Duration(milliseconds: 850));
      expect(await env.db.pdfDao.listPdfs(), isEmpty);
      await tester.pump(const Duration(milliseconds: 120));
      await waitUntil(
        tester,
        () async => (await env.db.pdfDao.listPdfs()).isNotEmpty,
        reason: 'legacy PDF imported',
      );
      final rows = await env.db.pdfDao.listPdfs();
      expect(rows, hasLength(1));
      expect(rows.single.name, 'Legacy exam');
      expect(rows.single.qCount, 40);
      expect(File(legacy).readAsBytesSync(), before);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('missing legacy file is ignored silently at startup', (
    tester,
  ) async {
    final env = await M5Env.create(prefix: 'm9_ui_help_legacy_missing_');
    addTearDown(env.dispose);
    final missing = p.join(env.dir.path, 'gone.pdf');
    await pumpM8(tester, env, legacyFilePath: missing, settle: false);
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pumpAndSettle();
    expect(await env.db.pdfDao.listPdfs(), isEmpty);
    expect(find.text(AppStrings.somethingWentWrong), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
