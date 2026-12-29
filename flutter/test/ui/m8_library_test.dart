import 'dart:convert';
import 'dart:io';

import 'package:exam_trainer/app/routes.dart';
import 'package:exam_trainer/controllers/library_controller.dart';
import 'package:exam_trainer/ui/screens/library_screen.dart';
import 'package:exam_trainer/ui/screens/setup_screen.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../m5_test_utils.dart';
import '../m7_test_utils.dart';
import '../m8_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Library empty state and import', () {
    testWidgets('empty library shows the Python empty state and Add action', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm8_lib_empty_');
      addTearDown(env.dispose);
      await pumpM8(tester, env, route: AppRoutes.library);
      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(find.text(AppStrings.pdfLibraryTitle), findsWidgets);
      expect(find.text(AppStrings.librarySubtitle), findsOneWidget);
      expect(find.text(AppStrings.emptyLibraryTitle), findsOneWidget);
      expect(find.text(AppStrings.libraryEmptyMessage), findsOneWidget);
      expect(find.text(AppStrings.addPdfs), findsNWidgets(2));
      expect(find.text(AppStrings.categoriesEllipsis), findsOneWidget);
    });

    testWidgets(
      'Add PDF(s) picks and imports a file, updates rows and recent',
      (tester) async {
        final env = await M5Env.create(prefix: 'm8_lib_add_');
        addTearDown(env.dispose);
        env.picker.enqueue([M5Env.fixturePath('sample_40.pdf')]);
        await pumpM8(tester, env, route: AppRoutes.library);
        await tester.tap(find.byKey(const ValueKey('library-add')));
        await tester.pumpAndSettle();
        expect(env.picker.calls, 1);
        expect((await env.db.pdfDao.listPdfs()).length, 1);
        expect(find.byKey(const ValueKey('library-row-1')), findsOneWidget);
        expect(find.text('sample_40'), findsOneWidget);
        expect(find.textContaining('40 questions   ·'), findsOneWidget);
        expect(find.textContaining('last opened: never'), findsOneWidget);
        expect(find.text(AppStrings.statusOk), findsOneWidget);
        expect(find.text(AppStrings.emptyLibraryTitle), findsNothing);
      },
    );

    testWidgets('LibraryArgs(add: true) opens the picker and imports', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm8_lib_addarg_');
      addTearDown(env.dispose);
      env.picker.enqueue([M5Env.fixturePath('azerbaijani.pdf')]);
      await pumpM8(
        tester,
        env,
        route: AppRoutes.library,
        arguments: const LibraryArgs(add: true),
        settle: false,
      );
      await tester.pump(const Duration(milliseconds: 200));
      await waitForM8(
        tester,
        () => find.text(AppStrings.statusOk).evaluate().isNotEmpty,
        reason: 'auto add import',
      );
      expect(env.picker.calls, 1);
      expect((await env.db.pdfDao.listPdfs()).length, 1);
    });

    testWidgets('cancelled picker leaves the library empty', (tester) async {
      final env = await M5Env.create(prefix: 'm8_lib_cancel_');
      addTearDown(env.dispose);
      env.picker.enqueue(const []);
      await pumpM8(tester, env, route: AppRoutes.library);
      await tester.tap(find.byKey(const ValueKey('library-add')));
      await tester.pumpAndSettle();
      expect(env.picker.calls, 1);
      expect(find.text(AppStrings.emptyLibraryTitle), findsOneWidget);
      expect(await env.db.pdfDao.listPdfs(), isEmpty);
    });

    testWidgets(
      'recently opened card shows last opened PDFs and starts Setup',
      (tester) async {
        final env = await M5Env.create(prefix: 'm8_lib_recent_');
        addTearDown(env.dispose);
        final pdf = await env.seedPdf(name: 'Algebra');
        await env.state.examFlow!.openBank(pdf.id);
        await pumpM8(tester, env, route: AppRoutes.library);
        expect(find.text(AppStrings.recentlyOpened), findsOneWidget);
        final recent = find.byKey(ValueKey('library-recent-${pdf.id}'));
        expect(recent, findsOneWidget);
        expect(
          find.text(AppStrings.recentPdfButton('Algebra')),
          findsOneWidget,
        );
        await tapM8(tester, recent);
        await tester.pumpAndSettle();
        expect(find.byType(SetupScreen), findsOneWidget);
        expect(find.byType(LibraryScreen), findsNothing);
      },
    );
  });

  group('Library search and filtering', () {
    testWidgets('search waits 250 ms, filters rows and shows Nothing matches', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm8_lib_search_');
      addTearDown(env.dispose);
      await env.seedPdf(name: 'Algebra', categoryName: 'Maths');
      await env.seedPdfCopy(
        fixture: 'azerbaijani.pdf',
        fileName: 'second.pdf',
        name: 'Beta',
      );
      await pumpM8(tester, env, route: AppRoutes.library);
      expect(find.text('Algebra'), findsOneWidget);
      expect(find.text('Beta'), findsOneWidget);

      final search = find.descendant(
        of: find.byKey(const ValueKey('library-search')),
        matching: find.byType(TextField),
      );
      await tester.enterText(search, 'alg');
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Beta'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(find.text('Algebra'), findsOneWidget);
      expect(find.text('Beta'), findsNothing);

      await tester.enterText(search, 'zzz');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(find.text(AppStrings.nothingMatchesTitle), findsOneWidget);
      expect(find.text(AppStrings.nothingMatchesMessage), findsOneWidget);
      expect(find.text(AppStrings.emptyLibraryTitle), findsNothing);

      await tester.tap(find.byTooltip(AppStrings.clearSearch));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(find.text('Algebra'), findsOneWidget);
      expect(find.text('Beta'), findsOneWidget);
    });

    testWidgets('category dropdown filters by category and uncategorised', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm8_lib_cat_');
      addTearDown(env.dispose);
      await env.seedPdf(name: 'Algebra', categoryName: 'Maths');
      await env.seedPdfCopy(
        fixture: 'azerbaijani.pdf',
        fileName: 'second.pdf',
        name: 'Beta',
      );
      await pumpM8(tester, env, route: AppRoutes.library);
      await tester.tap(find.byKey(const ValueKey('library-category')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Maths').last);
      await tester.pumpAndSettle();
      expect(find.text('Algebra'), findsOneWidget);
      expect(find.text('Beta'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('library-category')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.uncategorised).last);
      await tester.pumpAndSettle();
      expect(find.text('Algebra'), findsNothing);
      expect(find.text('Beta'), findsOneWidget);
    });
  });

  group('Library row actions', () {
    testWidgets('rename validates empty and updates the row', (tester) async {
      final env = await M5Env.create(prefix: 'm8_lib_rename_');
      addTearDown(env.dispose);
      final pdf = await env.seedPdf(name: 'Old name');
      await pumpM8(tester, env, route: AppRoutes.library);
      await tapM8(tester, find.byKey(ValueKey('library-rename-${pdf.id}')));
      expect(find.text(AppStrings.renamePdfTitle), findsOneWidget);
      final field = find.byType(TextField).last;
      await tester.enterText(field, '   ');
      await tester.tap(find.widgetWithText(FilledButton, AppStrings.ok));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.renamePdfEmptyError), findsOneWidget);
      await tester.enterText(field, '  New name  ');
      await tester.tap(find.widgetWithText(FilledButton, AppStrings.ok));
      await tester.pumpAndSettle();
      expect(find.text('New name'), findsOneWidget);
      expect((await env.db.pdfDao.getPdf(pdf.id))!.name, 'New name');
    });

    testWidgets('category menu sets no category, existing and new category', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm8_lib_catmenu_');
      addTearDown(env.dispose);
      await env.db.categoriesDao.addCategory('Maths');
      final pdf = await env.seedPdf(name: 'Algebra');
      await pumpM8(tester, env, route: AppRoutes.library);

      Future<void> pick(String label) async {
        await tapM8(
          tester,
          find.byKey(ValueKey('library-category-menu-${pdf.id}')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
      }

      await pick('Maths');
      expect((await env.db.pdfDao.getPdf(pdf.id))!.category, 'Maths');
      expect(find.text('Maths'), findsWidgets);

      await pick(AppStrings.noCategory);
      expect((await env.db.pdfDao.getPdf(pdf.id))!.category, isNull);

      await tapM8(
        tester,
        find.byKey(ValueKey('library-category-menu-${pdf.id}')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.newCategoryMenu));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.newCategoryTitle), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'Physics');
      await tester.tap(find.widgetWithText(FilledButton, AppStrings.ok));
      await tester.pumpAndSettle();
      expect((await env.db.pdfDao.getPdf(pdf.id))!.category, 'Physics');
    });

    testWidgets('Categories dialog adds, renames and deletes a category', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm8_lib_cats_');
      addTearDown(env.dispose);
      final pdf = await env.seedPdf(name: 'Algebra', categoryName: 'Maths');
      await pumpM8(tester, env, route: AppRoutes.library);
      await tapM8(tester, find.byKey(const ValueKey('library-categories')));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.categoriesTitle), findsOneWidget);
      expect(find.text('Maths'), findsWidgets);

      await tester.tap(find.text(AppStrings.newCategoryEllipsis));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Physics');
      await tester.tap(find.widgetWithText(FilledButton, AppStrings.ok));
      await tester.pumpAndSettle();
      expect(find.text('Physics'), findsWidgets);
      expect(
        (await env.db.categoriesDao.listCategories()).map((c) => c.name),
        containsAll(['Maths', 'Physics']),
      );

      // Select row and delete it: PDFs keep existing and become uncategorised.
      await tester.tap(find.text('Maths').last);
      await tester.pump();
      await tester.tap(
        find.widgetWithText(OutlinedButton, AppStrings.deleteLabel),
      );
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.deleteCategoryTitle), findsOneWidget);
      await tester.tap(
        find.widgetWithText(OutlinedButton, AppStrings.deleteLabel).last,
      );
      await tester.pumpAndSettle();
      expect((await env.db.pdfDao.getPdf(pdf.id))!.categoryId, isNull);
      await tester.tap(find.widgetWithText(FilledButton, AppStrings.close));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryScreen), findsOneWidget);
    });

    testWidgets(
      'missing PDF shows missing status, disabled New exam and Locate succeeds',
      (tester) async {
        final env = await M5Env.create(prefix: 'm8_lib_missing_');
        addTearDown(env.dispose);
        final copy = copyFixture(env, 'sample_40.pdf', 'gone.pdf');
        final pdf = await env.seedPdf(name: 'Moved file', sourcePath: copy);
        File(copy).deleteSync();
        await pumpM8(tester, env, route: AppRoutes.library);
        expect(find.text(AppStrings.statusMissing), findsOneWidget);
        final start = tester.widget<FilledButton>(
          find.byKey(ValueKey('library-start-${pdf.id}')),
        );
        expect(start.onPressed, isNull);
        expect(find.byKey(ValueKey('library-reread-${pdf.id}')), findsNothing);
        expect(
          find.byKey(ValueKey('library-locate-${pdf.id}')),
          findsOneWidget,
        );

        // Relocate to a copy at a new path.
        final moved = copyFixture(env, 'sample_40.pdf', 'found.pdf');
        env.picker.enqueue([moved]);
        await tapM8(tester, find.byKey(ValueKey('library-locate-${pdf.id}')));
        await waitForM8(
          tester,
          () => find.text(AppStrings.locateFoundAgain).evaluate().isNotEmpty,
          reason: 'locate relink dialog',
        );
        expect(find.text('Moved file'), findsWidgets);
        await dismissMessageDialog(tester);
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.statusOk), findsOneWidget);
        final row = await env.db.pdfDao.getPdf(pdf.id);
        expect(row!.path, p.absolute(moved));
        expect(find.text(AppStrings.statusOk), findsOneWidget);
      },
    );

    testWidgets('locate clash shows Locate file warning', (tester) async {
      final env = await M5Env.create(prefix: 'm8_lib_clash_');
      addTearDown(env.dispose);
      final other = await env.seedPdfCopy(
        fixture: 'azerbaijani.pdf',
        fileName: 'other.pdf',
        name: 'Other',
      );
      final copy = copyFixture(env, 'sample_40.pdf', 'gone.pdf');
      final pdf = await env.seedPdf(name: 'Moved file', sourcePath: copy);
      File(copy).deleteSync();
      await pumpM8(tester, env, route: AppRoutes.library);
      env.picker.enqueue([other.path]);
      await tapM8(tester, find.byKey(ValueKey('library-locate-${pdf.id}')));
      await waitForM8(
        tester,
        () => find.text(AppStrings.locateFileTitle).evaluate().isNotEmpty,
        reason: 'clash warning',
      );
      expect(
        find.text('That file is already in the library as "Other".'),
        findsOneWidget,
      );
      await dismissMessageDialog(tester);
    });

    testWidgets('modified PDF shows changed status and Re-read reports Done', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm8_lib_reread_');
      addTearDown(env.dispose);
      final copy = copyFixture(env, 'sample_40.pdf', 'modified.pdf');
      final pdf = await env.seedPdf(name: 'Changed', sourcePath: copy);
      final st = File(copy).statSync();
      File(copy)
          .setLastModifiedSync(st.modified.add(const Duration(seconds: 10)));
      await pumpM8(tester, env, route: AppRoutes.library);
      expect(find.text(AppStrings.statusModified), findsOneWidget);
      await tapM8(tester, find.byKey(ValueKey('library-reread-${pdf.id}')));
      await waitForM8(
        tester,
        () => find.text(AppStrings.rereadDone(40)).evaluate().isNotEmpty,
        reason: 'reread dialog',
      );
      expect(find.text('Changed'), findsWidgets);
      await dismissMessageDialog(tester);
    });

    testWidgets('re-read of a broken file shows Re-read failed', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm8_lib_reread_err_');
      addTearDown(env.dispose);
      final copy = copyFixture(env, 'sample_40.pdf', 'broken.pdf');
      final pdf = await env.seedPdf(name: 'Broken', sourcePath: copy);
      File(copy).writeAsStringSync('not a pdf');
      await pumpM8(tester, env, route: AppRoutes.library);
      expect(find.text(AppStrings.statusModified), findsOneWidget);
      await tapM8(tester, find.byKey(ValueKey('library-reread-${pdf.id}')));
      await waitForM8(
        tester,
        () => find.text(AppStrings.rereadFailed).evaluate().isNotEmpty,
        reason: 'reread error',
      );
      expect(find.text('This file is not a PDF document.'), findsOneWidget);
      await dismissMessageDialog(tester);
    });

    testWidgets('Export JSON writes the Python format and shows the toast', (
      tester,
    ) async {
      final save = FakeFileSavePicker();
      final env = await M5Env.create(
        prefix: 'm8_lib_export_',
        fileSavePicker: save,
      );
      addTearDown(env.dispose);
      final pdf = await env.seedPdf(name: 'Bank/Name');
      final bank = (await env.state.examFlow!.openBank(pdf.id)).bank;
      await env.seedQstate(pdf.id, bank.fp(1), 1, note: 'saved note');
      final out = p.join(env.dir.path, 'bank.json');
      save.enqueue(out);
      await pumpM8(tester, env, route: AppRoutes.library);
      await tapM8(tester, find.byKey(ValueKey('library-export-${pdf.id}')));
      await waitForM8(
        tester,
        () =>
            File(out).existsSync() &&
            find
                .text(AppStrings.exportedQuestions(40, 'bank.json'))
                .evaluate()
                .isNotEmpty,
        reason: 'JSON export toast',
      );
      expect(save.calls.single['suggestedName'], 'Bank-Name.json');
      expect(save.calls.single['typeLabel'], AppStrings.exportJsonType);
      final data = jsonDecode(File(out).readAsStringSync()) as Map;
      expect(data['source'], 'Bank/Name');
      expect(data['question_count'], 40);
      final q1 = (data['questions'] as List).first as Map;
      expect(q1['user']['note'], 'saved note');
      expect(
        find.text(AppStrings.exportedQuestions(40, 'bank.json')),
        findsOneWidget,
      );
    });

    testWidgets('Export JSON cancel and write error', (tester) async {
      final save = FakeFileSavePicker();
      final env = await M5Env.create(
        prefix: 'm8_lib_export_err_',
        fileSavePicker: save,
      );
      addTearDown(env.dispose);
      final pdf = await env.seedPdf(name: 'Bank');
      save.enqueue(null);
      await pumpM8(tester, env, route: AppRoutes.library);
      await tapM8(tester, find.byKey(ValueKey('library-export-${pdf.id}')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Exported'), findsNothing);

      // A directory path cannot be written as a file.
      final dirPath = p.join(env.dir.path, 'a-directory');
      Directory(dirPath).createSync();
      save.enqueue(dirPath);
      await tapM8(tester, find.byKey(ValueKey('library-export-${pdf.id}')));
      await waitForM8(
        tester,
        () => find.text(AppStrings.exportTitle).evaluate().isNotEmpty,
        reason: 'export error dialog',
      );
      expect(
        find.textContaining('The file could not be written:'),
        findsOneWidget,
      );
      await dismissMessageDialog(tester);
    });

    testWidgets('Remove confirms, keeps the file and re-add restores the PDF', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm8_lib_remove_');
      addTearDown(env.dispose);
      final copy = copyFixture(env, 'sample_40.pdf', 'remove.pdf');
      final pdf = await env.seedPdf(name: 'Keep me', sourcePath: copy);
      final bank = (await env.state.examFlow!.openBank(pdf.id)).bank;
      await env.seedQstate(pdf.id, bank.fp(2), 2, note: 'kept note');
      await env.seedExam(pdfId: pdf.id, pdfName: 'Keep me');
      await pumpM8(tester, env, route: AppRoutes.library);
      await tapM8(tester, find.byKey(ValueKey('library-remove-${pdf.id}')));
      expect(find.text(AppStrings.removeFromLibraryTitle), findsOneWidget);
      expect(
        find.text(AppStrings.removeFromLibraryMessage('Keep me')),
        findsOneWidget,
      );
      // Cancel keeps it.
      await tester.tap(find.widgetWithText(OutlinedButton, AppStrings.cancel));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('library-row-${pdf.id}')), findsOneWidget);

      await tapM8(tester, find.byKey(ValueKey('library-remove-${pdf.id}')));
      await tester.tap(
        find.widgetWithText(OutlinedButton, AppStrings.remove).last,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('library-row-${pdf.id}')), findsNothing);
      expect(find.text(AppStrings.emptyLibraryTitle), findsOneWidget);
      expect(File(copy).existsSync(), isTrue);
      expect(await env.db.pdfDao.getPdf(pdf.id), isNotNull);
      final exams = await env.db.examsDao.listExams();
      expect(exams.length, 1);
      expect(
        (await env.db.qStateDao.getQ(pdf.id, bank.fp(2)))!.note,
        'kept note',
      );

      // Add the same file again through the picker: restored with history.
      env.picker.enqueue([copy]);
      await tester.tap(find.byKey(const ValueKey('library-add')));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('library-row-${pdf.id}')), findsOneWidget);
      expect(
        (await env.db.qStateDao.getQ(pdf.id, bank.fp(2)))!.note,
        'kept note',
      );
      expect((await env.db.examsDao.listExams()).length, 1);
    });
  });
}
