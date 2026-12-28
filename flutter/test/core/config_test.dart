import 'package:exam_trainer/core/config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('app identity matches the Python app', () {
    expect(AppConfig.appName, 'Exam Trainer');
    expect(AppConfig.appVersion, '2.0.0');
    expect(AppConfig.parserVersion, 1);
  });

  test('font size range matches config.FONT_SIZE_RANGE', () {
    expect(AppConfig.minFontSize, 9);
    expect(AppConfig.maxFontSize, 20);
    expect(AppConfig.defaultFontSize, 12);
  });

  test('default settings keys and values match config.DEFAULT_SETTINGS', () {
    expect(AppConfig.defaultSettings, <String, Object?>{
      'theme': 'light',
      'font_size': 12,
      'fullscreen_exams': false,
      'confirm_finish': true,
      'default_mode': 'standard',
      'default_count': 30,
      'default_shuffle': false,
      'autosave_sessions': true,
      'seen_help': false,
      'last_pdf_id': null,
      'last_range': '',
      'legacy_imported': false,
    });
  });
}
