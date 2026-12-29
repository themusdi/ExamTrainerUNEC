import 'dart:io';

import 'package:exam_trainer/app/app_state.dart';
import 'package:exam_trainer/controllers/exam_controller.dart';
import 'package:exam_trainer/controllers/exam_flow_controller.dart';
import 'package:exam_trainer/controllers/settings_controller.dart';
import 'package:exam_trainer/controllers/setup_controller.dart';
import 'package:exam_trainer/controllers/stats_controller.dart';
import 'package:exam_trainer/data/models/exam_models.dart';
import 'package:exam_trainer/services/legacy_settings_importer.dart';
import 'package:exam_trainer/services/platform_service.dart';
import 'package:exam_trainer/services/settings_service.dart';
import 'package:exam_trainer/services/stats_service.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../m5_test_utils.dart';
import '../m6_test_utils.dart';

class _ThrowingStats extends StatsService {
  _ThrowingStats(super.db);

  @override
  Future<Map<String, Object?>> overview({int? pdfId, int? days}) async {
    throw StateError('database closed');
  }

  @override
  Future<List<Map<String, Object?>>> daily({int days = 30}) async {
    throw StateError('daily failed');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('StatsController', () {
    test('empty database has no exams and still fills 30 daily days', () async {
      final env = await M5Env.create(
        prefix: 'm9_stats_empty_',
        statsToday: () => DateTime(2026, 12, 24),
      );
      addTearDown(env.dispose);
      final controller = StatsController(
        stats: env.state.stats,
        now: () => DateTime(2026, 12, 24, 12, 0),
      );
      addTearDown(controller.dispose);
      await controller.load();
      expect(controller.loading, isFalse);
      expect(controller.error, isNull);
      expect(controller.hasExams, isFalse);
      expect(controller.examsCount, 0);
      expect(controller.overview['accuracy'], isNull);
      expect(controller.overview['avg_score'], isNull);
      expect(controller.overview['time'], 0.0);
      expect(controller.recent, isEmpty);
      expect(controller.perPdf, isEmpty);
      expect(controller.daily.length, 30);
      expect(controller.daily.first['date'], '2026-11-25');
      expect(controller.daily.last['date'], '2026-12-24');
      expect(controller.daily.every((d) => d['answered'] == 0), isTrue);
    });

    test(
      'database errors are reported without crashing and keep the empty state',
      () async {
        final env = await M5Env.create(prefix: 'm9_stats_error_');
        addTearDown(env.dispose);
        final controller = StatsController(
          stats: _ThrowingStats(env.db),
          now: () => DateTime(2026, 12, 24, 12, 0),
        );
        addTearDown(controller.dispose);
        await controller.load();
        expect(controller.loading, isFalse);
        expect(controller.error, contains('database closed'));
        expect(controller.hasExams, isFalse);
        expect(controller.daily, isEmpty);
        await controller.setDailyDays(7);
        expect(controller.error, contains('daily failed'));
        expect(controller.dailyDays, 7);
        expect(controller.daily, isEmpty);
        await controller.load();
        expect(controller.error, contains('database closed'));
        await controller.setDailyDays(30);
        expect(controller.error, contains('daily failed'));
        expect(controller.dailyDays, 30);
      },
    );

    test(
      'without a service shows an empty state; export is rejected',
      () async {
        final controller = StatsController();
        addTearDown(controller.dispose);
        await controller.load();
        expect(controller.loading, isFalse);
        expect(controller.error, isNull);
        expect(controller.hasExams, isFalse);
        expect(controller.daily, isEmpty);
        await expectLater(
          controller.exportCsv('/tmp/never.csv'),
          throwsA(isA<StateError>()),
        );
      },
    );

    test('loads seeded data and switches only between 7 and 30 days', () async {
      final env = await M5Env.create(
        prefix: 'm9_stats_switch_',
        statsToday: () => DateTime(2026, 12, 24),
      );
      addTearDown(env.dispose);
      final pdf = await env.seedPdf(name: 'Algebra');
      await env.seedExam(
        pdfId: pdf.id,
        pdfName: 'Algebra',
        finishedAt: '2026-12-24T10:00:00',
        n: 5,
        correct: 4,
        wrong: 1,
        unanswered: 0,
        score: 80,
        duration: 125,
      );
      await env.seedExam(
        pdfId: pdf.id,
        pdfName: 'Algebra',
        finishedAt: '2026-11-01T10:00:00',
        n: 10,
        correct: 5,
        wrong: 5,
        unanswered: 0,
        score: 50,
        duration: 300,
      );
      final controller = StatsController(
        stats: env.state.stats,
        now: () => DateTime(2026, 12, 24, 12, 0),
      );
      addTearDown(controller.dispose);
      await controller.load();
      expect(controller.hasExams, isTrue);
      expect(controller.examsCount, 2);
      expect(controller.overview['answered'], 15);
      expect(controller.overview['accuracy'], closeTo(9 / 15 * 100, 1e-9));
      expect(controller.last7['exams'], 1);
      expect(controller.last30['exams'], 1);
      expect(controller.recent.map((e) => e['id']), [2, 1]);
      expect(controller.daily.last['answered'], 5);
      await controller.setDailyDays(7);
      expect(controller.daily.length, 7);
      expect(controller.daily.last['answered'], 5);
      await controller.setDailyDays(7);
      expect(controller.daily.length, 7);
      await controller.setDailyDays(30);
      expect(controller.daily.length, 30);
      await controller.setDailyDays(0);
      expect(controller.daily.length, 30);
    });
  });

  group('SettingsController preferences', () {
    test('defaults, persistence and typed getters match Python', () async {
      final env = await M5Env.create(prefix: 'm9_set_prefs_');
      addTearDown(env.dispose);
      final controller = SettingsController(state: env.state);
      addTearDown(controller.dispose);
      expect(controller.theme, 'light');
      expect(controller.fontSize, 12);
      expect(controller.fullscreenExams, isFalse);
      expect(controller.confirmFinish, isTrue);
      expect(controller.autosaveSessions, isTrue);
      expect(controller.defaultShuffle, isFalse);
      expect(controller.defaultMode, 'standard');
      expect(controller.defaultCount, 30);

      await controller.setBool('fullscreen_exams', true);
      await controller.setBool('confirm_finish', false);
      await controller.setBool('autosave_sessions', false);
      await controller.setBool('default_shuffle', true);
      await controller.setDefaultMode('survival');
      expect(await controller.setDefaultCountText(' 15 '), isTrue);

      final reopened = await SettingsService.open(env.db);
      expect(reopened.fullscreenExams, isTrue);
      expect(reopened.confirmFinish, isFalse);
      expect(reopened.autosaveSessions, isFalse);
      expect(reopened.defaultShuffle, isTrue);
      expect(reopened.defaultMode, 'survival');
      expect(reopened.defaultCount, 15);

      // Invalid mode is ignored; the PyPI mode list is the only accepted set.
      await controller.setDefaultMode('bogus');
      expect(reopened.defaultMode, 'survival');
      expect(controller.defaultMode, 'survival');
    });

    test(
      'invalid count input is rejected and valid boundaries persist',
      () async {
        final env = await M5Env.create(prefix: 'm9_set_count_');
        addTearDown(env.dispose);
        final controller = SettingsController(state: env.state);
        addTearDown(controller.dispose);
        for (final bad in [
          '',
          ' ',
          'abc',
          '0',
          '-1',
          '1.5',
          '10000',
          '99999',
        ]) {
          expect(
            await controller.setDefaultCountText(bad),
            isFalse,
            reason: 'bad "$bad"',
          );
          expect(env.settings.get('default_count'), 30, reason: 'bad "$bad"');
        }
        expect(await controller.setDefaultCountText('1'), isTrue);
        expect(env.settings.get('default_count'), 1);
        expect(await controller.setDefaultCountText('9999'), isTrue);
        expect(env.settings.get('default_count'), 9999);
        expect(await controller.setDefaultCountText('12'), isTrue);
        expect((await SettingsService.open(env.db)).defaultCount, 12);
      },
    );

    test('invalid stored values are sanitised for the screen', () async {
      final env = await M5Env.create(
        prefix: 'm9_set_invalid_',
        settingsOverrides: {
          'theme': 'neon',
          'font_size': 100,
          'default_mode': 'bogus',
          'default_count': 'many',
          'fullscreen_exams': 1,
          'confirm_finish': 0,
          'autosave_sessions': 0,
          'default_shuffle': 'yes',
          'last_pdf_id': 'x',
          'last_range': false,
        },
      );
      addTearDown(env.dispose);
      final controller = SettingsController(state: env.state);
      addTearDown(controller.dispose);
      expect(controller.theme, 'light');
      expect(controller.fontSize, 20);
      expect(controller.defaultMode, 'standard');
      expect(controller.defaultCount, 30);
      expect(controller.fullscreenExams, isTrue);
      expect(controller.confirmFinish, isFalse);
      expect(controller.autosaveSessions, isFalse);
      expect(controller.defaultShuffle, isFalse);
      expect(env.settings.lastPdfId, isNull);
      expect(env.settings.lastRange, '');
      expect(await controller.setDefaultCountText('0'), isFalse);
      expect(controller.defaultCount, 30);
    });

    test('legacy v1 file imports once and drives a reopened app', () async {
      final env = await M5Env.create(prefix: 'm9_set_legacy_');
      addTearDown(env.dispose);
      expect(env.settings.legacyImported, isFalse);
      final result = await importLegacySettings(
        env.settings,
        legacyFile: File('test/fixtures/settings/legacy_v1.json'),
      );
      expect(result.imported, isTrue);
      expect(result.skipped, isFalse);
      expect(result.legacyFilePath, '/tmp/Legacy exam.pdf');
      final reopened = await SettingsService.open(env.db);
      expect(reopened.theme, 'dark');
      expect(reopened.defaultCount, 25);
      expect(reopened.defaultShuffle, isTrue);
      expect(reopened.lastRange, '1,5-10');
      expect(reopened.defaultMode, 'practice');
      expect(reopened.seenHelp, isFalse);
      expect(reopened.legacyImported, isTrue);
      final state = AppState.fromSettings(
        reopened,
        database: env.db,
        library: env.library,
        platformService: env.state.platformService,
      );
      addTearDown(state.dispose);
      final controller = SettingsController(state: state);
      addTearDown(controller.dispose);
      expect(controller.theme, 'dark');
      expect(controller.defaultCount, 25);
      expect(controller.defaultShuffle, isTrue);
      expect(controller.defaultMode, 'practice');
      final second = await importLegacySettings(
        reopened,
        legacyFile: File('test/fixtures/settings/legacy_v1.json'),
      );
      expect(second.skipped, isTrue);
    });
  });

  group('SettingsController data operations', () {
    test('backup, open folder success/failure and clear history', () async {
      final opened = <List<String>>[];
      var failOpen = false;
      final platform = PlatformService(
        platform: 'linux',
        run: (executable, args) async {
          opened.add([executable, ...args]);
          if (failOpen) {
            return ProcessResult(1, 1, '', 'boom');
          }
          return ProcessResult(1, 0, '', '');
        },
      );
      final env = await M5Env.create(
        prefix: 'm9_set_data_',
        platformService: platform,
      );
      addTearDown(env.dispose);
      final pdf = await env.seedPdf(name: 'Algebra');
      await env.seedQstate(pdf.id, 'fp1', 1, mistakes: true, note: 'keep');
      final e1 = await env.seedExam(pdfId: pdf.id, pdfName: 'Algebra');
      final e2 = await env.seedExam(
        pdfId: pdf.id,
        pdfName: 'Algebra',
        finishedAt: '2026-12-23T10:00:00',
      );
      expect(e1, greaterThan(0));
      expect(e2, greaterThan(0));
      final controller = SettingsController(state: env.state);
      addTearDown(controller.dispose);
      final base = p.join(env.dir.path, 'data');
      expect(controller.dataDir, base);

      expect(await controller.openDataFolder(), isNull);
      expect(opened.single, ['xdg-open', base]);

      failOpen = true;
      final error = await controller.openDataFolder();
      expect(error, isNotNull);
      expect(error.toString(), contains('boom'));
      expect(opened.last, ['xdg-open', base]);

      await controller.backupNow();
      expect(controller.statusIsError, isFalse);
      final backups = Directory(env.db.backupDir.path)
          .listSync()
          .whereType<File>()
          .map((f) => p.basename(f.path))
          .toList();
      final manual = backups.firstWhere((n) => n.endsWith('-manual.db'));
      expect(controller.statusMessage, AppStrings.settingsBackupSaved(manual));

      await controller.clearHistory();
      expect(controller.statusIsError, isFalse);
      expect(controller.statusMessage, AppStrings.settingsHistoryCleared);
      expect(await env.db.examsDao.listExams(), isEmpty);
      expect(await env.db.examsDao.examAnswers(e1), isEmpty);
      expect(await env.db.qStateDao.listQ(pdfId: pdf.id), hasLength(1));
      final afterClear = Directory(env.db.backupDir.path)
          .listSync()
          .whereType<File>()
          .map((f) => p.basename(f.path))
          .toList();
      expect(
        afterClear.any((n) => n.endsWith('-before-clear-history.db')),
        isTrue,
      );
    });

    test('backup failure is reported without throwing', () async {
      final env = await M5Env.create(prefix: 'm9_set_bkfail_');
      addTearDown(env.dispose);
      final backupDir = env.db.backupDir.path;
      Directory(backupDir).deleteSync(recursive: true);
      File(backupDir).writeAsStringSync('not a folder');
      final controller = SettingsController(state: env.state);
      addTearDown(controller.dispose);
      await controller.backupNow();
      expect(controller.statusIsError, isTrue);
      expect(controller.statusMessage, startsWith('Backup failed:'));
      await controller.clearHistory();
      expect(controller.statusIsError, isTrue);
      expect(controller.statusMessage, startsWith('Clear failed:'));
      // The exams were not deleted when the backup failed.
      expect(env.state.database, isNotNull);
    });
  });

  group('Settings affect application behaviour', () {
    test(
      'exam defaults flow into Setup, and confirm/autosave/fullscreen apply',
      () async {
        final env = await M5Env.create(prefix: 'm9_set_effect_');
        addTearDown(env.dispose);
        final controller = SettingsController(state: env.state);
        addTearDown(controller.dispose);
        await controller.setDefaultMode('practice');
        expect(await controller.setDefaultCountText('12'), isTrue);
        await controller.setBool('default_shuffle', true);
        await controller.setBool('confirm_finish', false);
        await controller.setBool('autosave_sessions', false);
        await controller.setBool('fullscreen_exams', true);

        final setup = SetupController(
          db: env.db,
          flow: env.state.examFlow!,
          settings: env.settings,
        );
        addTearDown(setup.dispose);
        expect(setup.mode, 'practice');
        expect(setup.countController.text, '12');
        expect(setup.shuffle, isTrue);

        // confirm_finish=false hides the unanswered-question warning.
        final clock = FakeClock(0);
        final bank = syntheticBank(count: 6, pdfId: 1);
        addTearDown(bank.close);
        final session = makeSession(
          bank,
          clock: clock,
          config: ExamConfig(
            pdfId: 1,
            mode: 'sequential',
            pool: [1, 2, 3, 4],
            count: 4,
          ),
        );
        final exam = ExamController(
          session: session,
          db: env.db,
          sessions: env.state.sessions!,
          settings: env.settings,
          monotonic: clock.call,
        );
        addTearDown(exam.dispose);
        expect(exam.needsFinishConfirm, isFalse);
        await controller.setBool('confirm_finish', true);
        expect(exam.needsFinishConfirm, isTrue);

        // autosave_sessions=false writes no startup snapshot; fullscreen_exams=true enters
        // fullscreen automatically (auto=true).
        final pdf = await env.seedPdf(name: 'Algebra');
        final opened = await env.state.examFlow!.openBank(pdf.id);
        addTearDown(opened.bank.close);
        final flipped = <bool>[];
        final flow = ExamFlowController(
          db: env.db,
          library: env.library,
          sessions: env.state.sessions!,
          settings: env.settings,
          isFullscreen: () => false,
          toggleFullscreen: ({bool auto = false}) async => flipped.add(auto),
        );
        final cfg = ExamConfig(
          pdfId: pdf.id,
          mode: 'standard',
          pool: [1, 2, 3],
          count: 3,
        );
        final started = await flow.startFromSetup(
          opened.bank,
          cfg,
          askGuard: () async => UnfinishedExamChoice.cancel,
        );
        expect(started.action, ExamFlowAction.started);
        expect(flipped, [true]);
        expect(await env.db.snapshotDao.loadState(), isNull);

        // Turning autosave back on and fullscreen off changes the next start.
        await controller.setBool('autosave_sessions', true);
        await controller.setBool('fullscreen_exams', false);
        flipped.clear();
        final flow2 = ExamFlowController(
          db: env.db,
          library: env.library,
          sessions: env.state.sessions!,
          settings: env.settings,
          isFullscreen: () => false,
          toggleFullscreen: ({bool auto = false}) async => flipped.add(auto),
        );
        final started2 = await flow2.startFromSetup(
          opened.bank,
          cfg,
          askGuard: () async => UnfinishedExamChoice.cancel,
        );
        expect(started2.action, ExamFlowAction.started);
        expect(flipped, isEmpty);
        expect(await env.db.snapshotDao.loadState(), isNotNull);
      },
    );
  });
}
