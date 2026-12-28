/// Clipboard text helpers, ported from `export.py`.
library;

import '../../core/formatters.dart';
import '../../data/models/exam_models.dart';

/// Comma-separated sorted question numbers, e.g. `2,5,9`.
String numbersText(Iterable<int> numbers) {
  final sorted = List<int>.of(numbers)..sort();
  return sorted.join(',');
}

/// Multi-line result summary for copying to the clipboard / messaging apps.
String resultsText(Session session, String pdfName) {
  final s = session.summary();
  final lines = <String>[
    'Exam Trainer - $pdfName',
    '${modeLabel(session.mode)} mode   ${fmtClock(s.duration)}',
    'Score: ${s.correct} / ${s.n} (${fmtPct(s.percent)})',
    'Correct ${s.correct}   Wrong ${s.wrong}   Unanswered ${s.unanswered}',
  ];
  final wrong = session.wrongIds();
  if (wrong.isNotEmpty) {
    lines.add('Wrong / unanswered: ${numbersText(wrong)}');
  }
  return lines.join('\n');
}
