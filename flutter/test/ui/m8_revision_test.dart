import 'package:exam_trainer/app/routes.dart';
import 'package:exam_trainer/ui/dialogs/question_viewer_dialog.dart';
import 'package:exam_trainer/ui/screens/bookmarks_screen.dart';
import 'package:exam_trainer/ui/screens/library_screen.dart';
import 'package:exam_trainer/ui/screens/question_list_screen.dart';
import 'package:exam_trainer/ui/screens/revision_screen.dart';
import 'package:exam_trainer/ui/screens/setup_screen.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../m5_test_utils.dart';
import '../m8_test_utils.dart';

class _Seeded {
  _Seeded(this.pdfId, this.rows);

  final int pdfId;
  final Map<int, String> rows;
}

Future<_Seeded> _seedFlags(M5Env env) async {
  final pdf = await env.seedPdf(name: 'Algebra');
  final bank = (await env.state.examFlow!.openBank(pdf.id)).bank;
  final fp = <int, String>{};
  for (final n in [1, 2, 3, 4]) {
    fp[n] = bank.fp(n);
  }
  await env.seedQstate(
    pdf.id,
    fp[1]!,
    1,
    mistakes: true,
    favorite: true,
    note: 'one note',
  );
  await env.seedQstate(pdf.id, fp[2]!, 2, skipped: true, marked: true);
  await env.seedQstate(
    pdf.id,
    fp[3]!,
    3,
    mistakes: true,
    difficult: true,
    note: 'line1\nline2',
  );
  await env.seedQstate(pdf.id, fp[4]!, 4, favorite: true);
  await env.db.execute(
    'UPDATE qstate SET times_wrong=4, times_correct=1 WHERE pdf_id=? AND qnum=3',
    [pdf.id],
  );
  await env.db.execute(
    'UPDATE qstate SET times_wrong=1, times_correct=2 WHERE pdf_id=? AND qnum=1',
    [pdf.id],
  );
  await env.db.execute(
    'UPDATE qstate SET times_wrong=1, times_correct=0 WHERE pdf_id=? AND qnum=2',
    [pdf.id],
  );
  return _Seeded(pdf.id, fp);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Revision screen', () {
    testWidgets('empty library points to the Library with add=true', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm8_rev_empty_');
      addTearDown(env.dispose);
      env.picker.enqueue([M5Env.fixturePath('sample_40.pdf')]);
      await pumpM8(tester, env, route: AppRoutes.revision);
      expect(find.byType(RevisionScreen), findsOneWidget);
      expect(find.text(AppStrings.noPdfInLibraryTitle), findsOneWidget);
      expect(find.text(AppStrings.addPdfFirst), findsOneWidget);
      await tapM8(tester, find.text(AppStrings.openPdfLibrary));
      await tester.pump(const Duration(milliseconds: 200));
      await waitForM8(
        tester,
        () => find.text(AppStrings.statusOk).evaluate().isNotEmpty,
        reason: 'library auto picker',
      );
      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(env.picker.calls, 1);
      expect((await env.db.pdfDao.listPdfs()).length, 1);
    });

    testWidgets(
      'shows defaults, count, flags, preview, note and most-missed order',
      (tester) async {
        final env = await M5Env.create(prefix: 'm8_rev_rows_');
        addTearDown(env.dispose);
        final seeded = await _seedFlags(env);
        await pumpM8(
          tester,
          env,
          route: AppRoutes.revision,
          arguments: {'pdf_id': seeded.pdfId},
        );
        expect(find.text(AppStrings.revisionSubtitle), findsOneWidget);
        expect(find.text('3 questions'), findsOneWidget);
        expect(find.text('★✘'), findsOneWidget);
        expect(find.text('🔥✘'), findsOneWidget);
        expect(find.text('⚑?'), findsOneWidget);
        expect(find.text('line1 line2'), findsOneWidget);
        expect(find.textContaining('one note'), findsOneWidget);
        // Most-missed first: q3, q1, q2.
        final y3 = tester.getTopLeft(find.text('🔥✘')).dy;
        final y1 = tester.getTopLeft(find.text('★✘')).dy;
        final y2 = tester.getTopLeft(find.text('⚑?')).dy;
        expect(y3, lessThan(y1));
        expect(y1, lessThan(y2));

        // Unticking sources updates count/rows; unticking all shows the prompt and empty text.
        await tapM8(
          tester,
          find.byKey(const ValueKey('revision-source-marked')),
        );
        expect(find.text('⚑?'), findsOneWidget);
        await tapM8(tester, find.byKey(const ValueKey('revision-missed')));
        // Plain order now q1 before q3 (both still in the list).
        final plainY1 = tester.getTopLeft(find.text('★✘')).dy;
        final plainY3 = tester.getTopLeft(find.text('🔥✘')).dy;
        expect(plainY1, lessThan(plainY3));

        await tapM8(
          tester,
          find.byKey(const ValueKey('revision-source-mistakes')),
        );
        await tapM8(
          tester,
          find.byKey(const ValueKey('revision-source-skipped')),
        );
        await tapM8(
          tester,
          find.byKey(const ValueKey('revision-source-marked')),
        );
        expect(find.text(AppStrings.tickAtLeastOne), findsOneWidget);
        expect(find.text(AppStrings.revisionEmptyMessage), findsOneWidget);
        final start = tester.widget<FilledButton>(
          find.byKey(const ValueKey('revision-start')),
        );
        expect(start.onPressed, isNull);
      },
    );

    testWidgets(
      'All PDFs shows placeholder text and refuses to start without a PDF',
      (tester) async {
        final env = await M5Env.create(prefix: 'm8_rev_allpdf_');
        addTearDown(env.dispose);
        final seeded = await _seedFlags(env);
        await pumpM8(
          tester,
          env,
          route: AppRoutes.revision,
          arguments: {'pdf_id': seeded.pdfId},
        );
        await tapM8(tester, find.byKey(const ValueKey('revision-pdf')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(AppStrings.allPdfs).last);
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.selectPdfToSeeText), findsNWidgets(3));
        await tapM8(tester, find.byKey(const ValueKey('revision-start')));
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.revision), findsWidgets);
        expect(find.text(AppStrings.chooseOnePdfMessage), findsOneWidget);
        await dismissMessageDialog(tester);
      },
    );

    testWidgets('start builds a revision preset and opens Setup', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm8_rev_start_');
      addTearDown(env.dispose);
      final seeded = await _seedFlags(env);
      await pumpM8(
        tester,
        env,
        route: AppRoutes.revision,
        arguments: {'pdf_id': seeded.pdfId},
      );
      await tapM8(tester, find.byKey(const ValueKey('revision-start')));
      await tester.pumpAndSettle();
      expect(find.byType(SetupScreen), findsOneWidget);
      expect(
        find.text('Active mistakes, Unanswered  -  3 questions'),
        findsOneWidget,
      );
    });

    testWidgets('selected rows limit the preset and add the selected suffix', (
      tester,
    ) async {
      final env = await M5Env.create(prefix: 'm8_rev_sel_');
      addTearDown(env.dispose);
      final seeded = await _seedFlags(env);
      await pumpM8(
        tester,
        env,
        route: AppRoutes.revision,
        arguments: {'pdf_id': seeded.pdfId},
      );
      // Tap the q1 row (flags cell '★✘') to select it only.
      await tapM8(tester, find.text('★✘'));
      await tapM8(tester, find.byKey(const ValueKey('revision-start')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Active mistakes, Unanswered (selected rows)  -  1 questions',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'view opens Question Viewer and toggles persist and refresh rows',
      (tester) async {
        final env = await M5Env.create(prefix: 'm8_rev_view_');
        addTearDown(env.dispose);
        final seeded = await _seedFlags(env);
        await pumpM8(
          tester,
          env,
          route: AppRoutes.revision,
          arguments: {'pdf_id': seeded.pdfId},
        );
        await tapM8(tester, find.byKey(const ValueKey('revision-view')));
        await waitForM8(
          tester,
          () => find.text('Question #3').evaluate().isNotEmpty,
          reason: 'question viewer',
        );
        final viewer = find.byType(QuestionViewerDialog);
        // q3 was difficult but not favourite.
        await tester.tap(
          find.descendant(
            of: viewer,
            matching: find.text(AppStrings.favourite),
          ),
        );
        await tester.pumpAndSettle();
        final q3 = await env.db.qStateDao.getQ(seeded.pdfId, seeded.rows[3]!);
        expect(q3!.favorite, 1);
        await tester.tap(
          find.descendant(
            of: viewer,
            matching: find.text(AppStrings.difficult),
          ),
        );
        await tester.pumpAndSettle();
        final q3b = await env.db.qStateDao.getQ(seeded.pdfId, seeded.rows[3]!);
        expect(q3b!.difficult, 0);
        await tester.tap(
          find.descendant(of: viewer, matching: find.text(AppStrings.close)),
        );
        await tester.pumpAndSettle();
        expect(find.byType(QuestionListScreen), findsOneWidget);
        // Rows refreshed: q3 now flags '★✘' and q1 also '★✘'.
        expect(find.text('★✘'), findsNWidgets(2));
      },
    );

    testWidgets(
      'clear mistakes needs a selection and confirm, keeps statistics',
      (tester) async {
        final env = await M5Env.create(prefix: 'm8_rev_clear_');
        addTearDown(env.dispose);
        final seeded = await _seedFlags(env);
        await pumpM8(
          tester,
          env,
          route: AppRoutes.revision,
          arguments: {'pdf_id': seeded.pdfId},
        );
        await tapM8(tester, find.byKey(const ValueKey('revision-clear')));
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.selectFirstMessage), findsOneWidget);
        await dismissMessageDialog(tester);

        await tapM8(tester, find.text('★✘'));
        await tapM8(tester, find.byKey(const ValueKey('revision-clear')));
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.clearMistakesConfirm(1)), findsOneWidget);
        await tester.tap(
          find.widgetWithText(OutlinedButton, AppStrings.remove).last,
        );
        await tester.pumpAndSettle();
        expect(find.text('★✘'), findsNothing);
        expect(find.text('2 questions'), findsOneWidget);
        final q1 = await env.db.qStateDao.getQ(seeded.pdfId, seeded.rows[1]!);
        expect(q1!.inMistakes, 0);
        expect(q1.timesWrong, 1);
        expect(q1.timesCorrect, 2);
        expect(q1.favorite, 1);
      },
    );
  });

  group('Bookmarks & notes screen', () {
    testWidgets(
      'defaults show favourites, difficult and notes; count and labels',
      (tester) async {
        final env = await M5Env.create(prefix: 'm8_bk_rows_');
        addTearDown(env.dispose);
        final seeded = await _seedFlags(env);
        await pumpM8(
          tester,
          env,
          route: AppRoutes.bookmarks,
          arguments: {'pdf_id': seeded.pdfId},
        );
        expect(find.byType(BookmarksScreen), findsOneWidget);
        expect(find.text(AppStrings.bookmarksTitle), findsWidgets);
        expect(find.text(AppStrings.bookmarksSubtitle), findsOneWidget);
        expect(find.text('3 questions'), findsOneWidget);
        expect(find.text('★✘'), findsOneWidget);
        expect(find.text('🔥✘'), findsOneWidget);
        expect(find.text('★'), findsOneWidget);
        // Marked/skipped rows without a bookmark flag are not listed by default.
        expect(find.text('⚑?'), findsNothing);
      },
    );

    testWidgets('empty bookmarks message when no flags', (tester) async {
      final env = await M5Env.create(prefix: 'm8_bk_empty_');
      addTearDown(env.dispose);
      final pdf = await env.seedPdf(name: 'Algebra');
      await pumpM8(
        tester,
        env,
        route: AppRoutes.bookmarks,
        arguments: {'pdf_id': pdf.id},
      );
      expect(find.text('0 questions'), findsOneWidget);
      expect(find.text(AppStrings.bookmarksEmptyMessage), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('bookmarks-start')))
            .onPressed,
        isNull,
      );
    });

    testWidgets(
      'unbookmark needs selection, keeps notes and removes only bookmark flags',
      (tester) async {
        final env = await M5Env.create(prefix: 'm8_bk_unmark_');
        addTearDown(env.dispose);
        final seeded = await _seedFlags(env);
        await pumpM8(
          tester,
          env,
          route: AppRoutes.bookmarks,
          arguments: {'pdf_id': seeded.pdfId},
        );
        await tapM8(tester, find.byKey(const ValueKey('bookmarks-clear')));
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.selectFirstMessage), findsOneWidget);
        await dismissMessageDialog(tester);

        // q4 has only the favourite flag (no note, not difficult).
        await tapM8(tester, find.text('★'));
        await tapM8(tester, find.byKey(const ValueKey('bookmarks-clear')));
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.unbookmarkConfirm(1)), findsOneWidget);
        await tester.tap(
          find.widgetWithText(OutlinedButton, AppStrings.remove).last,
        );
        await tester.pumpAndSettle();
        expect(find.text('★'), findsNothing);
        expect(find.text('2 questions'), findsOneWidget);
        final q4 = await env.db.qStateDao.getQ(seeded.pdfId, seeded.rows[4]!);
        expect(q4!.favorite, 0);
        expect(q4.difficult, 0);
        // q1 keeps its note so it stays listed after bookmark flags are removed.
        await tapM8(tester, find.text('★✘'));
        await tapM8(tester, find.byKey(const ValueKey('bookmarks-clear')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(OutlinedButton, AppStrings.remove).last,
        );
        await tester.pumpAndSettle();
        expect(find.text('one note'), findsOneWidget);
        expect(find.text('2 questions'), findsOneWidget);
        final q1 = await env.db.qStateDao.getQ(seeded.pdfId, seeded.rows[1]!);
        expect(q1!.favorite, 0);
        expect(q1.note, 'one note');
        expect(q1.inMistakes, 1);
      },
    );

    testWidgets('start preset is not revision and opens Setup', (tester) async {
      final env = await M5Env.create(prefix: 'm8_bk_start_');
      addTearDown(env.dispose);
      final seeded = await _seedFlags(env);
      await pumpM8(
        tester,
        env,
        route: AppRoutes.bookmarks,
        arguments: {'pdf_id': seeded.pdfId},
      );
      await tapM8(tester, find.byKey(const ValueKey('bookmarks-start')));
      await tester.pumpAndSettle();
      expect(find.byType(SetupScreen), findsOneWidget);
      expect(
        find.text('Favourites, Difficult, With notes  -  3 questions'),
        findsOneWidget,
      );
    });

    testWidgets(
      'viewer-created bookmark appears in Bookmarks and survives reopening',
      (tester) async {
        final env = await M5Env.create(prefix: 'm8_bk_persist_');
        addTearDown(env.dispose);
        final pdf = await env.seedPdf(name: 'Algebra');
        final bank = (await env.state.examFlow!.openBank(pdf.id)).bank;
        await env.seedQstate(pdf.id, bank.fp(5), 5, note: 'remember this');
        await pumpM8(
          tester,
          env,
          route: AppRoutes.bookmarks,
          arguments: {'pdf_id': pdf.id},
        );
        expect(find.text('remember this'), findsOneWidget);
        expect(find.text('1 question'), findsOneWidget);
        await tapM8(tester, find.byKey(const ValueKey('bookmarks-view')));
        await waitForM8(
          tester,
          () => find.text('Question #5').evaluate().isNotEmpty,
          reason: 'viewer open',
        );
        final viewer = find.byType(QuestionViewerDialog);
        await tester.tap(
          find.descendant(
            of: viewer,
            matching: find.text(AppStrings.favourite),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(of: viewer, matching: find.text(AppStrings.close)),
        );
        await tester.pumpAndSettle();
        // Re-pump the screen from scratch (same database): state is still there.
        await pumpM8(
          tester,
          env,
          route: AppRoutes.bookmarks,
          arguments: {'pdf_id': pdf.id},
        );
        expect(find.text('remember this'), findsOneWidget);
        expect(find.text('★'), findsOneWidget);
        final q = await env.db.qStateDao.getQ(pdf.id, bank.fp(5));
        expect(q!.favorite, 1);
        expect(q.note, 'remember this');
      },
    );
  });
}
