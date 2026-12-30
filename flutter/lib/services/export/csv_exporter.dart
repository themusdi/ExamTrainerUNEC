/// CSV exports matching Python's `csv.writer` (UTF-8 BOM, CRLF, minimal
/// quoting), ported from `export.py`.
library;

import 'dart:convert';
import 'dart:io';

import '../../core/formatters.dart';
import '../../data/models/db_models.dart';
import '../../data/models/exam_models.dart';

class CsvExporter {
  /// Quoting rule of Python's excel dialect: quote only when needed, double
  /// embedded quotes.
  static String field(Object? value) {
    // Neutralise spreadsheet formula injection in text cells.
    if (value is String && value.isNotEmpty) {
      final stripped = value.replaceFirst(RegExp(r'^[ \t\r\n]+'), '');
      final first = value.codeUnitAt(0);
      if (first == 0x09 ||
          first == 0x0D ||
          (stripped.isNotEmpty && '=+-@'.contains(stripped[0]))) {
        return _quote("'$value");
      }
    }
    final text = value?.toString() ?? '';
    return _quote(text);
  }

  static String _quote(String text) {
    if (text.contains(',') ||
        text.contains('"') ||
        text.contains('\n') ||
        text.contains('\r')) {
      return '"${text.replaceAll('"', '""')}"';
    }
    return text;
  }

  static String _csvText(List<List<Object?>> rows) =>
      '${rows.map((r) => r.map(field).join(',')).join('\r\n')}\r\n';

  /// UTF-8 with BOM bytes; Excel opens these correctly, like `utf-8-sig`.
  static List<int> csvBytes(List<List<Object?>> rows) => [
    0xEF,
    0xBB,
    0xBF,
    ...utf8.encode(_csvText(rows)),
  ];

  static Future<void> _write(String path, List<List<Object?>> rows) async {
    await File(path).writeAsBytes(csvBytes(rows), flush: true);
  }

  static List<List<Object?>> historyRows(List<ExamRow> exams) {
    final rows = <List<Object?>>[
      [
        'Date',
        'PDF',
        'Mode',
        'Kind',
        'Questions',
        'Correct',
        'Wrong',
        'Unanswered',
        'Score %',
        'Time (seconds)',
        'Time',
      ],
    ];
    for (final e in exams) {
      rows.add([
        (e.finishedAt).replaceAll('T', ' '),
        e.pdfName,
        modeLabel(e.mode),
        e.kind,
        e.nQuestions,
        e.correct,
        e.wrong,
        e.unanswered,
        e.score.toStringAsFixed(1),
        e.duration.truncate(),
        fmtClock(e.duration),
      ]);
    }
    return rows;
  }

  /// Returns the number of exam rows written.
  static Future<int> exportHistoryCsv(String path, List<ExamRow> exams) async {
    await _write(path, historyRows(exams));
    return exams.length;
  }

  static String _pct(Object? value) {
    if (value == null) return '';
    return (value as num).toDouble().toStringAsFixed(1);
  }

  static List<List<Object?>> statsRows({
    required Map<String, Object?> overall,
    required Map<String, Object?> last7,
    required Map<String, Object?> last30,
    required List<Map<String, Object?>> perPdf,
    required List<Map<String, Object?>> daily,
    DateTime? now,
  }) {
    final t = now ?? DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final stamp =
        '${t.year.toString().padLeft(4, '0')}-${two(t.month)}-${two(t.day)} '
        '${two(t.hour)}:${two(t.minute)}';
    List<List<Object?>> block(String title, Map<String, Object?> d) => [
      [title],
      ['Exams', d['exams']],
      ['Questions answered', d['answered']],
      ['Correct', d['correct']],
      ['Wrong', d['wrong']],
      ['Accuracy %', _pct(d['accuracy'])],
      ['Average score %', _pct(d['avg_score'])],
      ['Best score %', _pct(d['best'])],
      ['Study time', fmtDuration(d['time'] as num?)],
      [],
    ];
    final rows = <List<Object?>>[
      ['Exam Trainer - statistics', stamp],
      [],
      ...block('Overall', overall),
      ...block('Last 7 days', last7),
      ...block('Last 30 days', last30),
      ['Per PDF'],
      [
        'PDF',
        'Exams',
        'Answered',
        'Accuracy %',
        'Average score %',
        'Best score %',
        'Study time',
      ],
      for (final d in perPdf)
        [
          d['name'],
          d['exams'],
          d['answered'],
          _pct(d['accuracy']),
          _pct(d['avg_score']),
          _pct(d['best']),
          fmtDuration(d['time'] as num?),
        ],
      [],
      ['Daily (last 30 days)'],
      ['Date', 'Exams', 'Questions answered', 'Correct', 'Average score %'],
      for (final d in daily)
        [
          d['date'],
          d['exams'],
          d['answered'],
          d['correct'],
          _pct(d['avg_score']),
        ],
    ];
    return rows;
  }

  static Future<void> exportStatsCsv(
    String path, {
    required Map<String, Object?> overall,
    required Map<String, Object?> last7,
    required Map<String, Object?> last30,
    required List<Map<String, Object?>> perPdf,
    required List<Map<String, Object?>> daily,
    DateTime? now,
  }) => _write(
    path,
    statsRows(
      overall: overall,
      last7: last7,
      last30: last30,
      perPdf: perPdf,
      daily: daily,
      now: now,
    ),
  );
}
