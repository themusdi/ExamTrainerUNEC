import 'package:exam_trainer/core/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('fmtDuration (exam_stats.py)', () {
    test('matches the Python outputs', () {
      expect(fmtDuration(null), '0s');
      expect(fmtDuration(0), '0s');
      expect(fmtDuration(7), '7s');
      expect(fmtDuration(59), '59s');
      expect(fmtDuration(60), '1m 00s');
      expect(fmtDuration(63), '1m 03s');
      expect(fmtDuration(3599), '59m 59s');
      expect(fmtDuration(3600), '1h 00m');
      expect(fmtDuration(3661), '1h 01m');
      expect(fmtDuration(7200), '2h 00m');
    });
  });

  group('fmtClock (exam_stats.py)', () {
    test('matches the Python outputs', () {
      expect(fmtClock(0), '00:00');
      expect(fmtClock(9), '00:09');
      expect(fmtClock(65), '01:05');
      expect(fmtClock(599), '09:59');
      expect(fmtClock(600), '10:00');
      expect(fmtClock(3600), '1:00:00');
      expect(fmtClock(3661), '1:01:01');
      expect(fmtClock(null), '00:00');
      expect(fmtClock(59.9), '00:59');
    });
  });

  group('fmtPct (exam_stats.py)', () {
    test('formats values and the missing marker', () {
      expect(fmtPct(null), '–');
      expect(fmtPct(0), '0.0%');
      expect(fmtPct(87.5), '87.5%');
      expect(fmtPct(100), '100.0%');
      expect(fmtPct(66.67, digits: 1), '66.7%');
      expect(fmtPct(66.67, digits: 0), '67%');
    });
  });

  group('defaultFilename (export.py)', () {
    test('uses local YYYYMMDD-HHMM', () {
      expect(
        defaultFilename(
          'exam-results',
          'pdf',
          now: DateTime(2026, 12, 24, 3, 7, 59),
        ),
        'exam-results-20261224-0307.pdf',
      );
      expect(
        defaultFilename(
          'exam-history',
          'csv',
          now: DateTime(2026, 1, 2, 13, 4),
        ),
        'exam-history-20260102-1304.csv',
      );
    });
  });

  group('ISO helpers', () {
    test('isoLocalSeconds matches Python isoformat(timespec=seconds)', () {
      expect(
        isoLocalSeconds(DateTime(2026, 12, 24, 3, 7, 9)),
        '2026-12-24T03:07:09',
      );
      expect(
        isoLocalSeconds(DateTime(2025, 1, 2, 13, 4, 5)),
        '2025-01-02T13:04:05',
      );
    });

    test('displayTimestamp replaces T and truncates to 16 characters', () {
      expect(displayTimestamp('2026-12-24T03:07:09'), '2026-12-24 03:07');
      expect(displayTimestamp('2026-12-24T03:07:09', length: 10), '2026-12-24');
      expect(displayTimestamp(null), '');
    });
  });
}
