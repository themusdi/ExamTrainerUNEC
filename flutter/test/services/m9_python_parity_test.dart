import 'dart:convert';
import 'dart:io';

import 'package:exam_trainer/controllers/stats_controller.dart';
import 'package:exam_trainer/core/config.dart';
import 'package:exam_trainer/core/formatters.dart';
import 'package:exam_trainer/data/models/exam_models.dart';
import 'package:exam_trainer/services/stats_service.dart';
import 'package:exam_trainer/ui/dialogs/help_content.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../m3_test_utils.dart';

/// Compares M9 constants, help content, stats blocks and CSV bytes with fixtures generated from
/// the unmodified Python app (`tool/m9/make_m9_reference.py` and `tool/m3/make_reference_data.py`).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Map<String, dynamic> ref;

  setUpAll(() {
    ref = jsonDecode(
      File('test/fixtures/m9/m9_reference.json').readAsStringSync(),
    ) as Map<String, dynamic>;
  });

  test('help guide text and keyboard sections match the Python HelpWindow', () {
    final help = ref['help'] as Map<String, dynamic>;
    expect(AppStrings.helpTitle, help['title']);
    expect(AppStrings.gettingStarted, (help['tabs'] as List)[0]);
    expect(AppStrings.keyboardAndMouse, (help['tabs'] as List)[1]);
    expect(AppStrings.tips, (help['tabs'] as List)[2]);
    expect(AppStrings.gotIt, help['close_button']);
    final steps = help['steps'] as List;
    expect(helpSteps.length, steps.length);
    for (var i = 0; i < steps.length; i++) {
      final step = steps[i] as List;
      expect(helpSteps[i].title, step[0], reason: 'step $i title');
      expect(helpSteps[i].text, step[1], reason: 'step $i text');
    }
    final sections = help['key_sections'] as List;
    expect(helpKeySections.length, sections.length);
    for (var s = 0; s < sections.length; s++) {
      final section = sections[s] as List;
      expect(helpKeySections[s].title, section[0], reason: 'section $s title');
      final rows = section[1] as List;
      expect(
        helpKeySections[s].rows.length,
        rows.length,
        reason: 'section $s row count',
      );
      for (var r = 0; r < rows.length; r++) {
        final row = rows[r] as List;
        expect(
          helpKeySections[s].rows[r].keys,
          (row[0] as List<dynamic>).cast<String>(),
          reason: 'section $s row $r keys',
        );
        expect(
          helpKeySections[s].rows[r].description,
          row[1],
          reason: 'section $s row $r description',
        );
      }
    }
    final tips = help['tips'] as List;
    expect(helpTips, tips.cast<String>());
  });

  test('settings defaults, font range and mode labels match Python config', () {
    final settings = ref['settings'] as Map<String, dynamic>;
    expect(AppStrings.settings, settings['title']);
    expect(
      '${AppConfig.appName} ${AppConfig.appVersion}',
      settings['subtitle'],
    );
    expect(
      deepJsonEquals(AppConfig.defaultSettings, settings['defaults']),
      isTrue,
      reason: '${AppConfig.defaultSettings} vs ${settings['defaults']}',
    );
    expect(AppConfig.minFontSize, (settings['font_range'] as List)[0]);
    expect(AppConfig.maxFontSize, (settings['font_range'] as List)[1]);
    final modes = (settings['modes'] as List<dynamic>).cast<List<dynamic>>();
    expect(modeOrder, [for (final m in modes) m[0]]);
    expect(
      [for (final m in modeOrder) modeLabel(m)],
      [for (final m in modes) m[1]],
    );
  });

  test('statistics strings and formatting cases match Python helpers', () {
    final stats = ref['stats'] as Map<String, dynamic>;
    expect(AppStrings.statistics, stats['title']);
    expect(AppStrings.statsSubtitle, stats['subtitle']);
    for (final entry in (stats['duration_cases'] as Map).entries) {
      expect(
        fmtDuration(int.parse(entry.key as String)),
        entry.value,
        reason: 'duration ${entry.key}',
      );
    }
    for (final entry in (stats['clock_cases'] as Map).entries) {
      expect(
        fmtClock(int.parse(entry.key as String)),
        entry.value,
        reason: 'clock ${entry.key}',
      );
    }
    final pct = stats['pct_cases'] as Map<String, dynamic>;
    expect(fmtPct(null), pct['none']);
    expect(fmtPct(0), pct['zero']);
    expect(fmtPct(69.23076923076923), pct['exact']);
    expect(fmtPct(12.5), pct['half']);
    expect(fmtPct(63.332499999999996), pct['avg']);
  });

  test('StatsController blocks and exported CSV match the Python statistics fixture', () async {
    final env = M3Env.create('m9_parity_stats_');
    addTearDown(env.dispose);
    final db = await env.openFixture('legacy_v1.db', clock: fixedClock);
    addTearDown(db.close);
    final expected = readJson('test/fixtures/export/stats_expected.json');
    final controller = StatsController(
      stats: StatsService(db, today: () => DateTime(2026, 12, 24)),
      now: () => DateTime(2026, 12, 24, 12, 0),
    );
    addTearDown(controller.dispose);
    await controller.load();
    expect(controller.loading, isFalse);
    expect(controller.error, isNull);
    expect(controller.hasExams, isTrue);
    expect(deepJsonEquals(controller.overview, expected['overview']), isTrue);
    expect(deepJsonEquals(controller.last7, expected['last7']), isTrue);
    expect(deepJsonEquals(controller.last30, expected['last30']), isTrue);
    expect(deepJsonEquals(controller.perPdf, expected['per_pdf']), isTrue);
    expect(deepJsonEquals(controller.daily, expected['daily']), isTrue);
    expect(deepJsonEquals(controller.recent, expected['recent']), isTrue);
    expect(controller.dailyDays, 30);

    await controller.setDailyDays(7);
    expect(controller.dailyDays, 7);
    expect(controller.daily.length, 7);
    expect(
      deepJsonEquals(controller.daily, (expected['daily'] as List).sublist(23)),
      isTrue,
    );
    await controller.setDailyDays(15); // ignored, like only 30/7 radios
    expect(controller.dailyDays, 7);

    final out = p.join(env.tempDir.path, 'stats_controller.csv');
    await controller.exportCsv(out);
    final actual = File(out).readAsBytesSync();
    final fixture = File('test/fixtures/export/stats.csv').readAsBytesSync();
    expect(actual, fixture);
    expect(actual.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
    expect(utf8.decode(actual.skip(3).toList()), contains('Per PDF'));
  });
}
