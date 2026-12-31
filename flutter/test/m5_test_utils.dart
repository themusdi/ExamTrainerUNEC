import 'dart:io';
import 'dart:math';

import 'package:exam_trainer/app/app.dart';
import 'package:exam_trainer/app/app_state.dart';
import 'package:exam_trainer/data/database.dart';
import 'package:exam_trainer/data/models/db_models.dart';
import 'package:exam_trainer/data/models/exam_models.dart';
import 'package:exam_trainer/pdf/question_bank.dart';
import 'package:exam_trainer/services/file_save_service.dart';
import 'package:exam_trainer/services/import_service.dart';
import 'package:exam_trainer/services/library_service.dart';
import 'package:exam_trainer/services/platform_service.dart';
import 'package:exam_trainer/services/settings_service.dart';
import 'package:exam_trainer/services/stats_service.dart';
import 'package:exam_trainer/services/update_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'ui/m4_test_utils.dart';

/// Controllable file picker for Browse/Home empty-state tests.
class FakePdfFilePicker implements PdfFilePicker {
  final List<List<String>> queue = [];
  int calls = 0;
  Object? error;

  void enqueue(List<String> paths) => queue.add(paths);

  @override
  Future<List<String>> pickPdfPaths() async {
    calls++;
    final err = error;
    if (err != null) {
      error = null;
      throw err;
    }
    if (queue.isEmpty) return const [];
    return queue.removeAt(0);
  }
}

/// Per-test environment: temporary data folder, fresh DB, settings, library, state and picker.
class M5Env {
  M5Env._({
    required this.dir,
    required this.db,
    required this.settings,
    required this.library,
    required this.picker,
    required this.state,
  });

  final Directory dir;
  final AppDatabase db;
  final SettingsService settings;
  final LibraryService library;
  final FakePdfFilePicker picker;
  final AppState state;

  static String fixturePath(String name) =>
      p.normalize(p.absolute(p.join('test', 'fixtures', 'pdf', name)));

  static Future<M5Env> create({
    String prefix = 'm5_',
    String? theme,
    int? fontSize,
    Map<String, Object?> settingsOverrides = const {},
    FileSavePicker? fileSavePicker,
    PlatformService? platformService,
    DateTime Function()? statsToday,
    UpdateService? updates,
    String? rootDir,
  }) async {
    final Directory dir;
    if (rootDir != null) {
      dir = Directory(rootDir);
      if (dir.existsSync()) dir.deleteSync(recursive: true);
      dir.createSync(recursive: true);
    } else {
      dir = Directory.systemTemp.createTempSync(prefix);
    }
    final data = p.join(dir.path, 'data');
    final cache = Directory(p.join(data, 'cache'))..createSync(recursive: true);
    final backups = Directory(p.join(data, 'backups'))
      ..createSync(recursive: true);
    final db = await AppDatabase.open(
      File(p.join(data, 'exam_trainer.db')),
      backups,
      cutoverBackup: false,
    );
    final settings = await SettingsService.open(db);
    // Most UI tests should not get the first-run help dialog; M9 startup tests
    // pass `seen_help: false` explicitly.
    await settings.set('seen_help', true);
    for (final entry in settingsOverrides.entries) {
      await settings.set(entry.key, entry.value);
    }
    if (theme != null) await settings.set('theme', theme);
    if (fontSize != null) await settings.set('font_size', fontSize);
    final library = LibraryService(db, cache.path);
    final picker = FakePdfFilePicker();
    final state = AppState.fromSettings(
      settings,
      database: db,
      library: library,
      filePicker: picker,
      fileSavePicker: fileSavePicker,
      platformService: platformService,
      updates: updates,
      stats: statsToday == null ? null : StatsService(db, today: statsToday),
    );
    return M5Env._(
      dir: dir,
      db: db,
      settings: settings,
      library: library,
      picker: picker,
      state: state,
    );
  }

  /// Prepares a fixture PDF and registers it in the library.
  Future<PdfRow> seedPdf({
    String fixture = 'sample_40.pdf',
    String? name,
    String? categoryName,
    String? sourcePath,
  }) async {
    int? categoryId;
    if (categoryName != null) {
      categoryId = await db.categoriesDao.addCategory(categoryName);
    }
    final path = sourcePath ?? fixturePath(fixture);
    final data = library.prepare(path);
    final result = await library.register(
      data,
      name: name,
      categoryId: categoryId,
    );
    return (await db.pdfDao.getPdf(result.pdfId))!;
  }

  /// Copies a fixture to the temp folder under a chosen file name and registers it.
  Future<PdfRow> seedPdfCopy({
    String fixture = 'sample_40.pdf',
    required String fileName,
    required String name,
    String? categoryName,
  }) {
    final copy = File(p.join(dir.path, fileName))
      ..writeAsBytesSync(File(fixturePath(fixture)).readAsBytesSync());
    return seedPdf(
      sourcePath: copy.path,
      name: name,
      categoryName: categoryName,
    );
  }

  Future<void> updatePdfCategory(int pdfId, String categoryName) async {
    final cid = await db.categoriesDao.addCategory(categoryName);
    await db.pdfDao.updatePdf(pdfId, categoryId: cid);
  }

  Future<int> seedExam({
    int? pdfId,
    String pdfName = 'Algebra',
    String mode = 'standard',
    String finishedAt = '2026-12-24T10:30:00',
    int n = 10,
    int correct = 8,
    int wrong = 1,
    int unanswered = 1,
    double score = 80.0,
    double duration = 125.0,
  }) {
    return db.examsDao.saveExam({
      'pdf_id': pdfId,
      'pdf_name': pdfName,
      'mode': mode,
      'kind': 'exam',
      'source': 'pool',
      'started_at': '2026-12-24T10:00:00',
      'finished_at': finishedAt,
      'n_questions': n,
      'correct': correct,
      'wrong': wrong,
      'unanswered': unanswered,
      'score': score,
      'duration': duration,
      'config': '{}',
    }, const []);
  }

  /// Adds a non-stale qstate row with the requested mistake/skip flags.
  Future<void> seedQstate(
    int pdfId,
    String fp,
    int qnum, {
    bool mistakes = false,
    bool skipped = false,
    bool marked = false,
    bool favorite = false,
    bool difficult = false,
    String note = '',
  }) async {
    await db.execute(
      'INSERT OR IGNORE INTO qstate(pdf_id,fp,qnum,updated_at) '
      'VALUES(?,?,?,?)',
      [pdfId, fp, qnum, db.now()],
    );
    await db.execute(
      'UPDATE qstate SET in_mistakes=?, in_skipped=?, marked=?, '
      'favorite=?, difficult=?, note=? WHERE pdf_id=? AND fp=?',
      [
        mistakes ? 1 : 0,
        skipped ? 1 : 0,
        marked ? 1 : 0,
        favorite ? 1 : 0,
        difficult ? 1 : 0,
        note,
        pdfId,
        fp,
      ],
    );
  }

  /// Creates a real session over [pdfId], answers question 0 and saves its snapshot.
  Future<Session> seedSnapshot(
    int pdfId, {
    String mode = 'sequential',
    int count = 4,
    int answerIndex = 0,
    int optionIndex = 0,
    List<int>? pool,
  }) async {
    final opened = await state.examFlow!.openBank(pdfId);
    final QuestionBank bank = opened.bank;
    final cfg = ExamConfig(
      pdfId: pdfId,
      mode: mode,
      pool: pool ?? bank.numbers.take(count).toList(),
      count: pool != null ? pool.length : count,
    );
    final session = Session.create(
      bank,
      cfg,
      rng: Random(7),
      clock: (() => DateTime(2026, 12, 24, 10, 0, 0)),
    );
    if (session.answer(answerIndex, optionIndex)) {
      // answer() only returns false when no answers are allowed.
    }
    await db.snapshotDao.saveState(session.toState());
    return session;
  }

  Future<void> dispose() async {
    state.dispose();
    await db.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  }
}

/// Pumps the real app with [env] at a logical window size and optional route.
Future<void> pumpM5App(
  WidgetTester tester,
  M5Env env, {
  Size size = const Size(1280, 800),
  double textScale = 1.0,
  String? route,
  Object? arguments,
  bool settle = true,
}) async {
  setTestWindow(tester, size: size, textScale: textScale);
  await tester.pumpWidget(ExamTrainerApp(state: env.state));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  if (route != null) {
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .pushReplacementNamed(route, arguments: arguments);
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }
}

/// Dismisses the visible adaptive message/warning dialog by tapping its OK button.
Future<void> dismissMessageDialog(WidgetTester tester) async {
  expect(find.text('OK'), findsWidgets);
  await tester.tap(find.text('OK').last);
  await tester.pumpAndSettle();
}
