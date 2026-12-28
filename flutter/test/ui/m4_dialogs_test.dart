import 'dart:async';

import 'package:exam_trainer/core/result.dart';
import 'package:exam_trainer/ui/dialogs/adaptive_dialog.dart';
import 'package:exam_trainer/ui/dialogs/category_dialog.dart';
import 'package:exam_trainer/ui/dialogs/confirm_dialogs.dart';
import 'package:exam_trainer/ui/dialogs/help_dialog.dart';
import 'package:exam_trainer/ui/dialogs/note_dialog.dart';
import 'package:exam_trainer/ui/dialogs/overview_dialog.dart';
import 'package:exam_trainer/ui/dialogs/question_viewer_dialog.dart';
import 'package:exam_trainer/ui/dialogs/text_prompt_dialog.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:exam_trainer/ui/theme/app_theme.dart';
import 'package:exam_trainer/ui/widgets/question_content.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'm4_test_utils.dart';

/// Host app whose single button calls [onOpen] and stores the awaited result in [result].
Widget dialogTestHost({
  required Future<Object?> Function(BuildContext context) onOpen,
  void Function(Object? result)? record,
  Brightness brightness = Brightness.light,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(brightness: brightness, fontBaseSize: 12),
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: Builder(
            builder: (inner) => FilledButton(
              onPressed: () async {
                final value = await onOpen(inner);
                record?.call(value);
              },
              child: const Text('Launch dialog'),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> openDialog(WidgetTester tester) async {
  await tester.tap(find.text('Launch dialog'));
  await tester.pumpAndSettle();
}

bool focusInside(Type ancestorType) {
  final primary = FocusManager.instance.primaryFocus;
  final context = primary?.context;
  if (context == null) return false;
  var inside = false;
  if (context.widget.runtimeType == ancestorType) inside = true;
  context.visitAncestorElements((element) {
    if (element.widget.runtimeType == ancestorType) {
      inside = true;
      return false;
    }
    return true;
  });
  return inside;
}

void main() {
  group('message and confirmation dialogs', () {
    testWidgets('message dialog shows title, message and OK', (tester) async {
      await tester.pumpWidget(
        dialogTestHost(
          onOpen: (context) => showAppMessageDialog(
            context,
            title: 'Export',
            message: 'The file could not be written:\nDenied',
            kind: AppMessageKind.error,
          ),
        ),
      );
      await openDialog(tester);
      expect(find.text('Export'), findsOneWidget);
      expect(
        find.textContaining('The file could not be written'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Export'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'confirm dialog returns true for confirm and false for cancel/Esc',
      (tester) async {
        final results = <bool>[];
        await tester.pumpWidget(
          dialogTestHost(
            onOpen: (context) => showAppConfirmDialog(
              context,
              title: 'Remove from library',
              message: 'Remove "Algebra" from the library?',
              confirmLabel: 'Remove',
              destructive: true,
            ),
            record: (value) => results.add(value as bool),
          ),
        );
        await openDialog(tester);
        expect(find.text('Remove from library'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(results.last, isFalse);

        await openDialog(tester);
        await tester.tap(find.text('Remove'));
        await tester.pumpAndSettle();
        expect(results.last, isTrue);

        await openDialog(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(results.last, isFalse);
        expect(find.text('Remove from library'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('unfinished exam guard returns resume, discard or cancel', (
      tester,
    ) async {
      final results = <UnfinishedExamChoice>[];
      await tester.pumpWidget(
        dialogTestHost(
          onOpen: (context) async =>
              (await showUnfinishedExamGuardDialog(context)).name,
          record: (value) =>
              results.add(UnfinishedExamChoice.values.byName(value as String)),
        ),
      );
      await openDialog(tester);
      expect(find.text(AppStrings.unfinishedExamTitle), findsOneWidget);
      expect(find.text(AppStrings.unfinishedExamMessage), findsOneWidget);
      expect(find.text('Resume'), findsOneWidget);
      expect(find.text('Discard'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      await tester.tap(find.text('Resume'));
      await tester.pumpAndSettle();
      expect(results.last, UnfinishedExamChoice.resume);

      await openDialog(tester);
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(results.last, UnfinishedExamChoice.discard);

      await openDialog(tester);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(results.last, UnfinishedExamChoice.cancel);

      await openDialog(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(results.last, UnfinishedExamChoice.cancel);
      expect(tester.takeException(), isNull);
    });

    testWidgets('leave exam dialog returns pause, discard or stay', (
      tester,
    ) async {
      final results = <LeaveExamChoice>[];
      await tester.pumpWidget(
        dialogTestHost(
          onOpen: (context) async => (await showLeaveExamDialog(context)).name,
          record: (value) =>
              results.add(LeaveExamChoice.values.byName(value as String)),
        ),
      );
      await openDialog(tester);
      expect(find.text(AppStrings.leaveExamTitle), findsOneWidget);
      expect(find.text(AppStrings.leaveExamMessage), findsOneWidget);
      await tester.tap(find.text('Pause exam'));
      await tester.pumpAndSettle();
      expect(results.last, LeaveExamChoice.pause);

      await openDialog(tester);
      await tester.tap(find.text('Discard exam'));
      await tester.pumpAndSettle();
      expect(results.last, LeaveExamChoice.discard);

      await openDialog(tester);
      await tester.tap(find.text('Stay'));
      await tester.pumpAndSettle();
      expect(results.last, LeaveExamChoice.stay);

      await openDialog(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(results.last, LeaveExamChoice.stay);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'finish with unanswered questions asks the exact Python question',
      (tester) async {
        final results = <bool>[];
        await tester.pumpWidget(
          dialogTestHost(
            onOpen: (context) => showFinishUnansweredDialog(context, left: 3),
            record: (value) => results.add(value as bool),
          ),
        );
        await openDialog(tester);
        expect(find.text(AppStrings.finishExamTitle), findsWidgets);
        expect(
          find.text('3 question(s) are unanswered.\nFinish anyway?'),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(results.last, isFalse);

        await openDialog(tester);
        await tester.tap(find.widgetWithText(FilledButton, 'Finish exam'));
        await tester.pumpAndSettle();
        expect(results.last, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('confirm dialog fills the screen only in H1 landscape', (
      tester,
    ) async {
      setTestWindow(tester, size: const Size(360, 640));
      await tester.pumpWidget(
        dialogTestHost(
          onOpen: (context) => showAppConfirmDialog(
            context,
            title: 'Title',
            message: 'Message',
            confirmLabel: 'Yes',
          ),
        ),
      );
      await openDialog(tester);
      final portraitDialog = tester.getSize(find.byType(Dialog));
      expect(portraitDialog.width, lessThanOrEqualTo(360));
      expect(find.text('Yes'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      setTestWindow(tester, size: const Size(640, 360));
      await tester.pumpWidget(
        dialogTestHost(
          onOpen: (context) => showAppConfirmDialog(
            context,
            title: 'Title',
            message: 'Message',
            confirmLabel: 'Yes',
          ),
        ),
      );
      await openDialog(tester);
      final landscapeSize = tester.getSize(find.byType(Dialog));
      expect(landscapeSize.width, 640);
      expect(landscapeSize.height, 360);
      expect(tester.takeException(), isNull);
    });
  });

  group('text prompt and rename PDF dialog', () {
    testWidgets('Enter submits, Cancel returns null, Esc returns null', (
      tester,
    ) async {
      final results = <Object?>[];
      await tester.pumpWidget(
        dialogTestHost(
          onOpen: (context) => showTextPromptDialog(
            context,
            title: AppStrings.newCategoryTitle,
            label: AppStrings.newCategoryPrompt,
          ),
          record: results.add,
        ),
      );
      await openDialog(tester);
      expect(find.text(AppStrings.newCategoryTitle), findsOneWidget);
      expect(find.text(AppStrings.newCategoryPrompt), findsWidgets);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      await tester.enterText(find.byType(TextField), 'Physics');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(results.last, 'Physics');

      await openDialog(tester);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(results.last, isNull);

      await openDialog(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(results.last, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('validator shows an inline error and keeps the dialog open', (
      tester,
    ) async {
      var submitted = 0;
      await tester.pumpWidget(
        dialogTestHost(
          onOpen: (context) => showTextPromptDialog(
            context,
            title: 'Title',
            label: 'Name:',
            validator: (value) =>
                value.trim().isEmpty ? 'Name cannot be empty.' : null,
          ),
          record: (_) => submitted++,
        ),
      );
      await openDialog(tester);
      await tester.enterText(find.byType(TextField), '   ');
      await tester.enterText(find.byType(TextField), '   ');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Name cannot be empty.'), findsOneWidget);
      expect(find.text('Title'), findsOneWidget);
      expect(submitted, 0);
      await tester.enterText(find.byType(TextField), 'Valid');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(submitted, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'rename PDF trims, rejects empty and truncates to 120 characters',
      (tester) async {
        final results = <String?>[];
        await tester.pumpWidget(
          dialogTestHost(
            onOpen: (context) =>
                showRenamePdfDialog(context, currentName: 'Old name'),
            record: (value) => results.add(value as String?),
          ),
        );
        await openDialog(tester);
        expect(find.text(AppStrings.renamePdfTitle), findsOneWidget);
        expect(find.text('Old name'), findsOneWidget);
        await tester.enterText(find.byType(TextField), '   ');
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.renamePdfEmptyError), findsOneWidget);
        expect(results, isEmpty);
        final longName = 'A' * 150;
        await tester.enterText(find.byType(TextField), '  $longName  ');
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(results.single, 'A' * 120);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('prompt layout fits 320 px at 2x text without overflow', (
      tester,
    ) async {
      setTestWindow(tester, size: const Size(320, 568), textScale: 2.0);
      await tester.pumpWidget(
        dialogTestHost(
          onOpen: (context) => showTextPromptDialog(
            context,
            title: 'A rather long dialog title for a small phone',
            label: 'A long prompt label that wraps over lines:',
          ),
        ),
      );
      await openDialog(tester);
      expect(tester.takeException(), isNull);
      final dialogSize = tester.getSize(find.byType(Dialog));
      expect(dialogSize.width, lessThanOrEqualTo(320));
      expect(dialogSize.height, lessThanOrEqualTo(568));
    });
  });

  group('NoteDialog', () {
    testWidgets(
      'saves trimmed text, cancels with null and deletes with empty string',
      (tester) async {
        final results = <String?>[];
        await tester.pumpWidget(
          dialogTestHost(
            onOpen: (context) =>
                showNoteDialog(context, title: 'Note for question #5'),
            record: (value) => results.add(value as String?),
          ),
        );
        await openDialog(tester);
        expect(find.text(AppStrings.notePrompt), findsOneWidget);
        expect(find.text(AppStrings.deleteNote), findsNothing);
        await tester.enterText(find.byType(TextField), '  remember this  ');
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(results.last, 'remember this');

        await tester.pumpWidget(
          dialogTestHost(
            onOpen: (context) => showNoteDialog(context, text: 'old note'),
            record: (value) => results.add(value as String?),
          ),
        );
        await openDialog(tester);
        expect(find.text(AppStrings.deleteNote), findsOneWidget);
        expect(find.text('old note'), findsOneWidget);
        await tester.tap(find.text(AppStrings.deleteNote));
        await tester.pumpAndSettle();
        expect(results.last, '');

        await tester.pumpWidget(
          dialogTestHost(
            onOpen: (context) => showNoteDialog(context, text: 'old note'),
            record: (value) => results.add(value as String?),
          ),
        );
        await openDialog(tester);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(results.last, isNull);

        await openDialog(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(results.last, isNull);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('keeps the draft when the window size changes (rotation)', (
      tester,
    ) async {
      setTestWindow(tester, size: const Size(360, 640));
      await tester.pumpWidget(
        dialogTestHost(
          onOpen: (context) => showNoteDialog(context, text: 'start'),
        ),
      );
      await openDialog(tester);
      await tester.enterText(find.byType(TextField), 'draft text');
      await tester.pump();
      tester.view.physicalSize = const Size(640, 360);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpAndSettle();
      expect(find.text('draft text'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('no overflow at 320 px 2x text and landscape phone', (
      tester,
    ) async {
      setTestWindow(tester, size: const Size(320, 568), textScale: 2.0);
      await tester.pumpWidget(
        dialogTestHost(
          onOpen: (context) => showNoteDialog(context, text: 'A long note'),
        ),
      );
      await openDialog(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('Save'), findsOneWidget);
      expect(find.text('Delete note'), findsOneWidget);
      final size = tester.getSize(find.byType(Dialog));
      expect(size.width, lessThanOrEqualTo(320));
      expect(size.height, lessThanOrEqualTo(568));

      setTestWindow(tester, size: const Size(568, 320), textScale: 1.5);
      await tester.pumpWidget(
        dialogTestHost(
          onOpen: (context) => showNoteDialog(context, text: 'A long note'),
        ),
      );
      await openDialog(tester);
      final landscape = tester.getSize(find.byType(Dialog));
      expect(landscape.width, 568);
      expect(landscape.height, 320);
      expect(tester.takeException(), isNull);
    });
  });

  group('CategoryDialog', () {
    late List<CategoryItem> categories;
    late List<int?> pdfCategoryIds;
    late int nextId;

    void resetStore() {
      categories = [
        const CategoryItem(id: 1, name: 'Math', count: 2),
        const CategoryItem(id: 2, name: 'Physics', count: 0),
      ];
      pdfCategoryIds = [1, 1, null];
      nextId = 3;
    }

    Future<void> pumpDialog(
      WidgetTester tester, {
      Size size = const Size(800, 900),
      double textScale = 1.0,
      VoidCallback? onChanged,
    }) async {
      resetStore();
      setTestWindow(tester, size: size, textScale: textScale);
      await tester.pumpWidget(
        dialogTestHost(
          onOpen: (context) => showAppDialog<void>(
            context: context,
            builder: (_) => CategoryDialog(
              load: () => List<CategoryItem>.of(categories),
              add: (name) {
                final trimmed = name.trim();
                if (trimmed.isEmpty) {
                  throw const ValueError('The category name cannot be empty.');
                }
                if (trimmed.length > 60) {
                  throw const ValueError(
                    'The category name is too long (60 characters max).',
                  );
                }
                final existing = categories
                    .where((c) => c.name.toLowerCase() == trimmed.toLowerCase())
                    .toList();
                if (existing.isEmpty) {
                  categories.add(
                    CategoryItem(id: nextId++, name: trimmed, count: 0),
                  );
                }
              },
              rename: (id, name) {
                final trimmed = name.trim();
                if (trimmed.isEmpty) {
                  throw const ValueError('The category name cannot be empty.');
                }
                if (categories.any(
                  (c) =>
                      c.id != id &&
                      c.name.toLowerCase() == trimmed.toLowerCase(),
                )) {
                  throw const ValueError(
                    'A category with this name already exists.',
                  );
                }
                final index = categories.indexWhere((c) => c.id == id);
                final old = categories[index];
                categories[index] = CategoryItem(
                  id: old.id,
                  name: trimmed,
                  count: old.count,
                );
              },
              delete: (id) {
                categories.removeWhere((c) => c.id == id);
                for (var i = 0; i < pdfCategoryIds.length; i++) {
                  if (pdfCategoryIds[i] == id) pdfCategoryIds[i] = null;
                }
              },
              onChanged: onChanged,
            ),
          ),
        ),
      );
      await openDialog(tester);
    }

    testWidgets('lists categories, selects rows and enables Rename/Delete', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpDialog(tester);
      expect(find.text(AppStrings.categoriesTitle), findsOneWidget);
      expect(find.text('Math'), findsOneWidget);
      expect(find.text('Physics'), findsOneWidget);
      final rename = find.widgetWithText(OutlinedButton, 'Rename…');
      final delete = find.widgetWithText(OutlinedButton, 'Delete');
      expect(tester.widget<OutlinedButton>(rename).onPressed, isNull);
      expect(tester.widget<OutlinedButton>(delete).onPressed, isNull);
      await tester.tap(find.text('Math'));
      await tester.pump();
      expect(tester.widget<OutlinedButton>(rename).onPressed, isNotNull);
      expect(tester.widget<OutlinedButton>(delete).onPressed, isNotNull);
      expect(find.bySemanticsLabel('Math, 2 PDFs'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.categoriesTitle), findsNothing);
      handle.dispose();
      expect(tester.takeException(), isNull);
    });

    testWidgets('creates a category through the text prompt', (tester) async {
      await pumpDialog(tester);
      await tester.tap(find.text('New…'));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.newCategoryTitle), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Chemistry');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Chemistry'), findsOneWidget);
      expect(categories.any((c) => c.name == 'Chemistry'), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows validation errors for empty and duplicate names', (
      tester,
    ) async {
      await pumpDialog(tester);
      await tester.tap(find.text('New…'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '   ');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Category'), findsWidgets);
      expect(find.text('The category name cannot be empty.'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('The category name cannot be empty.'), findsNothing);

      await tester.tap(find.text('Physics'));
      await tester.pump();
      await tester.tap(find.text('Rename…'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'math');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Category'), findsWidgets);
      expect(
        find.text('A category with this name already exists.'),
        findsOneWidget,
      );
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Physics'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'renames and deletes a category after confirmation; PDFs keep existing',
      (tester) async {
        await pumpDialog(tester);
        await tester.tap(find.text('Math'));
        await tester.pump();
        await tester.tap(find.text('Rename…'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Mathematics');
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(find.text('Mathematics'), findsOneWidget);
        expect(categories.first.name, 'Mathematics');

        await tester.tap(find.text('Mathematics'));
        await tester.pump();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.deleteCategoryMessage), findsOneWidget);
        // Cancel keeps it.
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.text('Mathematics'), findsOneWidget);

        await tester.tap(find.text('Mathematics'));
        await tester.pump();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(OutlinedButton, 'Delete').last);
        await tester.pumpAndSettle();
        expect(find.text('Mathematics'), findsNothing);
        expect(pdfCategoryIds, [null, null, null]);
        expect(categories.length, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('is full screen on a phone and fits 320 px at 2x text', (
      tester,
    ) async {
      await pumpDialog(tester, size: const Size(360, 640));
      final size = tester.getSize(find.byType(Dialog));
      expect(size.width, 360);
      expect(size.height, 640);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      await pumpDialog(tester, size: const Size(320, 568), textScale: 2.0);
      expect(tester.takeException(), isNull);
      final contentSize = tester.getSize(find.byType(Dialog));
      expect(contentSize.width, 320);
      expect(contentSize.height, 568);
    });
  });

  group('QuestionViewerDialog', () {
    QuestionViewerData sampleData() => const QuestionViewerData(
      num: 7,
      stem: [QuestionTextBlock('What is the capital of Azerbaijan?')],
      options: [
        QuestionOptionData(
          correct: false,
          blocks: [QuestionTextBlock('Ganja')],
        ),
        QuestionOptionData(correct: true, blocks: [QuestionTextBlock('Baku')]),
        QuestionOptionData(
          correct: false,
          blocks: [QuestionTextBlock('Sumqayit')],
        ),
      ],
      favorite: false,
      difficult: true,
      note: 'Existing note',
    );

    testWidgets(
      'shows stem, note, options with correct marked and toggles flags',
      (tester) async {
        final toggledFav = <bool>[];
        final toggledHard = <bool>[];
        var changed = 0;
        await tester.pumpWidget(
          dialogTestHost(
            onOpen: (context) => showQuestionViewerDialog(
              context,
              num: 7,
              data: sampleData(),
              onToggleFavorite: toggledFav.add,
              onToggleDifficult: toggledHard.add,
              onChanged: () => changed++,
            ),
          ),
        );
        await openDialog(tester);
        expect(find.text('Question #7'), findsOneWidget);
        expect(find.text('What is the capital of Azerbaijan?'), findsOneWidget);
        expect(find.text('Baku'), findsOneWidget);
        expect(find.byIcon(Icons.check_circle), findsOneWidget);
        expect(find.text('Existing note'), findsOneWidget);
        expect(find.text('Edit note'), findsOneWidget);
        final favButton = find.widgetWithText(OutlinedButton, 'Favourite');
        final hardButton = find.widgetWithText(OutlinedButton, 'Difficult');
        expect(
          find.descendant(
            of: favButton,
            matching: find.byIcon(Icons.star_border),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: hardButton,
            matching: find.byIcon(Icons.local_fire_department),
          ),
          findsOneWidget,
        );
        await tester.tap(favButton);
        await tester.pumpAndSettle();
        expect(toggledFav, [true]);
        expect(changed, 1);
        expect(
          find.descendant(of: favButton, matching: find.byIcon(Icons.star)),
          findsOneWidget,
        );
        await tester.tap(hardButton);
        await tester.pumpAndSettle();
        expect(toggledHard, [false]);
        expect(changed, 2);
        expect(
          find.descendant(
            of: hardButton,
            matching: find.byIcon(Icons.local_fire_department_outlined),
          ),
          findsOneWidget,
        );
        await tester.tap(find.text('Close').last);
        await tester.pumpAndSettle();
        expect(find.text('Question #7'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('edits and deletes a note and reports the new text', (
      tester,
    ) async {
      final notes = <String>[];
      await tester.pumpWidget(
        dialogTestHost(
          onOpen: (context) => showQuestionViewerDialog(
            context,
            num: 7,
            data: sampleData(),
            onSaveNote: notes.add,
          ),
        ),
      );
      await openDialog(tester);
      await tester.tap(find.text('Edit note'));
      await tester.pumpAndSettle();
      expect(find.text('Note for question #7'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'New note');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(notes, ['New note']);
      expect(find.text('New note'), findsOneWidget);
      expect(find.text('Existing note'), findsNothing);
      await tester.tap(find.text('Edit note'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete note'));
      await tester.pumpAndSettle();
      expect(notes, ['New note', '']);
      expect(find.text('New note'), findsNothing);
      expect(find.text('Add note'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows a missing-question state and closes with Escape', (
      tester,
    ) async {
      await tester.pumpWidget(
        dialogTestHost(
          onOpen: (context) =>
              showQuestionViewerDialog(context, num: 9, data: null),
        ),
      );
      await openDialog(tester);
      expect(find.text(AppStrings.questionNotFound), findsOneWidget);
      expect(find.text('Question #9'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.questionNotFound), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows an error dialog when a toggle callback fails', (
      tester,
    ) async {
      await tester.pumpWidget(
        dialogTestHost(
          onOpen: (context) => showQuestionViewerDialog(
            context,
            num: 7,
            data: sampleData(),
            onToggleFavorite: (value) =>
                throw const DatabaseError('Disk is full'),
          ),
        ),
      );
      await openDialog(tester);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Favourite'));
      await tester.pumpAndSettle();
      expect(find.text('Disk is full'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.widgetWithText(OutlinedButton, 'Favourite'),
          matching: find.byIcon(Icons.star_border),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('is full screen on a phone and no overflow at 320 px 2x text', (
      tester,
    ) async {
      setTestWindow(tester, size: const Size(360, 640));
      await tester.pumpWidget(
        dialogTestHost(
          onOpen: (context) =>
              showQuestionViewerDialog(context, num: 7, data: sampleData()),
        ),
      );
      await openDialog(tester);
      final size = tester.getSize(find.byType(Dialog));
      expect(size.width, 360);
      expect(size.height, 640);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      setTestWindow(tester, size: const Size(320, 568), textScale: 2.0);
      await tester.pumpWidget(
        dialogTestHost(
          onOpen: (context) =>
              showQuestionViewerDialog(context, num: 7, data: sampleData()),
        ),
      );
      await openDialog(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('Favourite'), findsOneWidget);
    });
  });

  group('ExamOverviewDialog', () {
    Future<void> pumpOverview(
      WidgetTester tester, {
      required List<int> jumps,
      int count = 12,
      int current = 2,
      Set<int> answered = const {0, 2},
      Set<int> marked = const {1, 2},
      Size size = const Size(1280, 800),
      double textScale = 1.0,
    }) async {
      setTestWindow(tester, size: size, textScale: textScale);
      await tester.pumpWidget(
        dialogTestHost(
          onOpen: (context) => showExamOverviewDialog(
            context,
            count: count,
            current: current,
            answered: answered,
            marked: marked,
            onJump: jumps.add,
          ),
        ),
      );
      await openDialog(tester);
    }

    testWidgets('shows legend, highlights current and marked, jumps on tap', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final jumps = <int>[];
      await pumpOverview(tester, jumps: jumps);
      expect(find.text(AppStrings.overviewTitle), findsOneWidget);
      expect(find.text('answered'), findsOneWidget);
      expect(find.text('marked'), findsOneWidget);
      expect(find.text('open'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Question 3, marked, answered, current'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Question 2, marked'), findsOneWidget);
      expect(find.bySemanticsLabel('Question 1, answered'), findsOneWidget);
      expect(find.byIcon(Icons.flag), findsNWidgets(3)); // legend + 2 marked
      await tester.tap(find.text('5'));
      await tester.pumpAndSettle();
      expect(jumps, [4]);
      expect(find.text(AppStrings.overviewTitle), findsNothing);
      handle.dispose();
      expect(tester.takeException(), isNull);
    });

    testWidgets('arrow keys move focus and Enter jumps; O and Esc close', (
      tester,
    ) async {
      final jumps = <int>[];
      await pumpOverview(tester, jumps: jumps);
      expect(focusInside(ExamOverviewDialog), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(jumps, [3]);

      await openDialog(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyO);
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.overviewTitle), findsNothing);
      expect(jumps, [3]);

      await openDialog(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.overviewTitle), findsNothing);
      expect(jumps, [3]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('is single-instance while open and can reopen after closing', (
      tester,
    ) async {
      final jumps = <int>[];
      final navigatorKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigatorKey,
          theme: buildAppTheme(brightness: Brightness.light, fontBaseSize: 12),
          home: const Scaffold(body: SizedBox.expand()),
        ),
      );
      final context = navigatorKey.currentContext!;
      unawaited(
        showExamOverviewDialog(
          context,
          count: 5,
          current: 0,
          answered: const {},
          marked: const {},
          onJump: jumps.add,
        ),
      );
      await tester.pumpAndSettle();
      unawaited(
        showExamOverviewDialog(
          context,
          count: 5,
          current: 1,
          answered: const {},
          marked: const {},
          onJump: jumps.add,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.overviewTitle), findsOneWidget);
      await tester.tap(find.text('4'));
      await tester.pumpAndSettle();
      expect(jumps, [3]);
      unawaited(
        showExamOverviewDialog(
          context,
          count: 5,
          current: 0,
          answered: const {},
          marked: const {},
          onJump: jumps.add,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.overviewTitle), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('tiles are at least 48 dp and no overflow at 320 px 2x text', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final jumps = <int>[];
      await pumpOverview(
        tester,
        jumps: jumps,
        count: 30,
        current: 0,
        size: const Size(320, 568),
        textScale: 2.0,
      );
      expect(tester.takeException(), isNull);
      final size = tester.getSize(find.byType(Dialog));
      expect(size.width, 320);
      expect(size.height, 568);
      final tile = find.bySemanticsLabel(RegExp('^Question 1,'));
      expect(tile, findsOneWidget);
      final tileSize = tester.getSize(tile);
      expect(tileSize.width, greaterThanOrEqualTo(48));
      expect(tileSize.height, greaterThanOrEqualTo(48));
      handle.dispose();
    });

    testWidgets('large banks scroll vertically and horizontally when needed', (
      tester,
    ) async {
      final jumps = <int>[];
      await pumpOverview(
        tester,
        jumps: jumps,
        count: 300,
        current: 0,
        answered: {for (var i = 0; i < 300; i += 2) i},
        marked: {1, 3, 5},
        size: const Size(1280, 800),
      );
      expect(find.text('300'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is SingleChildScrollView && w.scrollDirection == Axis.vertical,
        ),
        findsWidgets,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(jumps, [10]);
      expect(tester.takeException(), isNull);

      // At 320 px with 2x text the minimum tile width does not fit 5 columns,
      // so the grid becomes horizontally scrollable as well.
      await pumpOverview(
        tester,
        jumps: jumps,
        count: 300,
        current: 0,
        size: const Size(320, 568),
        textScale: 2.0,
      );
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is SingleChildScrollView &&
              w.scrollDirection == Axis.horizontal,
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    });

    testWidgets('tablet and desktop dialog caps match the responsive spec', (
      tester,
    ) async {
      final jumps = <int>[];
      await pumpOverview(tester, jumps: jumps, size: const Size(800, 900));
      var size = tester.getSize(find.byKey(AppDialogFrame.panelKey));
      expect(size.width, lessThanOrEqualTo(720));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      await pumpOverview(tester, jumps: jumps, size: const Size(1280, 800));
      size = tester.getSize(find.byKey(AppDialogFrame.panelKey));
      expect(size.width, lessThanOrEqualTo(900));
      expect(size.height, lessThanOrEqualTo(800));
      expect(tester.takeException(), isNull);
    });
  });

  group('HelpDialog infrastructure', () {
    testWidgets('opens once, focuses inside, and closes with Escape', (
      tester,
    ) async {
      setTestWindow(tester, size: const Size(360, 640));
      await tester.pumpWidget(
        dialogTestHost(
          onOpen: (context) {
            unawaited(showHelpDialog(context));
            unawaited(showHelpDialog(context));
            return Future<void>.value();
          },
        ),
      );
      await openDialog(tester);
      expect(find.text(AppStrings.helpTitle), findsOneWidget);
      expect(focusInside(HelpDialog), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.helpTitle), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'desktop dialog is clamped to the work area and tabs scroll at 320 2x',
      (tester) async {
        setTestWindow(tester, size: const Size(800, 600));
        await tester.pumpWidget(
          dialogTestHost(
            onOpen: (context) {
              unawaited(showHelpDialog(context));
              return Future<void>.value();
            },
          ),
        );
        await openDialog(tester);
        final size = tester.getSize(find.byKey(AppDialogFrame.panelKey));
        expect(size.width, lessThanOrEqualTo(760));
        expect(size.height, lessThanOrEqualTo(600));
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();

        setTestWindow(tester, size: const Size(320, 568), textScale: 2.0);
        await tester.pumpWidget(
          dialogTestHost(
            onOpen: (context) {
              unawaited(showHelpDialog(context));
              return Future<void>.value();
            },
          ),
        );
        await openDialog(tester);
        final tabs = tester.getSize(find.byType(TabBar));
        expect(tabs.width, lessThanOrEqualTo(320));
        expect(tester.getSize(find.byType(Dialog)).width, 320);
        await tester.ensureVisible(find.text('Keyboard & mouse'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Keyboard & mouse'));
        await tester.pumpAndSettle();
        expect(find.text('During the exam'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
