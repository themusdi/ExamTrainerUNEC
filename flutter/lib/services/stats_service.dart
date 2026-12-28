/// Statistics from the exam history, ported from `exam_stats.py`.
library;

import '../data/database.dart';

class StatsService {
  StatsService(this.db, {DateTime Function()? today})
    : _today = today ?? DateTime.now;

  final AppDatabase db;
  final DateTime Function() _today;

  DateTime get _dateToday {
    final t = _today();
    return DateTime(t.year, t.month, t.day);
  }

  String _isoDate(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year.toString().padLeft(4, '0')}-${two(d.month)}-${two(d.day)}';
  }

  String _since(int days) =>
      _isoDate(_dateToday.subtract(Duration(days: days - 1)));

  static const String _agg =
      'SELECT COUNT(*) AS exams, SUM(n_questions) AS questions, '
      'SUM(correct) AS correct, SUM(wrong) AS wrong, '
      'SUM(unanswered) AS unanswered, AVG(score) AS avg_score, '
      'MAX(score) AS best, SUM(duration) AS time FROM exams';

  static int _int(Object? v) => v == null ? 0 : (v as num).toInt();
  static double? _doubleOrNull(Object? v) =>
      v == null ? null : (v as num).toDouble();

  Map<String, Object?> _pack(Map<String, Object?> r) {
    final correct = _int(r['correct']);
    final wrong = _int(r['wrong']);
    final answered = correct + wrong;
    return {
      'exams': _int(r['exams']),
      'questions': _int(r['questions']),
      'answered': answered,
      'correct': correct,
      'wrong': wrong,
      'unanswered': _int(r['unanswered']),
      'accuracy': answered != 0 ? correct / answered * 100 : null,
      'avg_score': _doubleOrNull(r['avg_score']),
      'best': _doubleOrNull(r['best']),
      'time': r['time'] == null ? 0.0 : (r['time']! as num).toDouble(),
    };
  }

  Future<Map<String, Object?>> overview({int? pdfId, int? days}) async {
    final where = <String>[];
    final args = <Object?>[];
    if (pdfId != null && pdfId != 0) {
      where.add('pdf_id=?');
      args.add(pdfId);
    }
    if (days != null && days != 0) {
      where.add('finished_at>=?');
      args.add(_since(days));
    }
    final sql = _agg + (where.isEmpty ? '' : ' WHERE ${where.join(' AND ')}');
    final row = await db.queryOne(sql, args);
    return _pack(row ?? const {});
  }

  /// Oldest -> newest, for charts.
  Future<List<Map<String, Object?>>> recentExams({
    int limit = 20,
    int? pdfId,
  }) async {
    final rows = await db.examsDao.listExams(pdfId: pdfId, limit: limit);
    return [for (final r in rows.reversed) r.toMap()];
  }

  /// One entry per calendar day, including days without exams.
  Future<List<Map<String, Object?>>> daily({int days = 30}) async {
    final rows = await db.query(
      'SELECT substr(finished_at,1,10) AS d, COUNT(*) AS exams, '
      'SUM(correct+wrong) AS answered, SUM(correct) AS correct, '
      'AVG(score) AS avg_score FROM exams WHERE finished_at>=? GROUP BY d',
      [_since(days)],
    );
    final byDay = <String, Map<String, Object?>>{
      for (final r in rows) r['d']! as String: r,
    };
    final out = <Map<String, Object?>>[];
    final today = _dateToday;
    for (var i = 0; i < days; i++) {
      final d = _isoDate(today.subtract(Duration(days: days - 1 - i)));
      final r = byDay[d];
      out.add({
        'date': d,
        'exams': r != null ? _int(r['exams']) : 0,
        'answered': r != null ? _int(r['answered']) : 0,
        'correct': r != null ? _int(r['correct']) : 0,
        'avg_score': r != null ? _doubleOrNull(r['avg_score']) : null,
      });
    }
    return out;
  }

  Future<List<Map<String, Object?>>> perPdf() async {
    final rows = await db.query(
      'SELECT e.pdf_id, COALESCE(p.name, e.pdf_name) AS name, '
      'p.removed AS removed, COUNT(*) AS exams, '
      'SUM(e.n_questions) AS questions, SUM(e.correct) AS correct, '
      'SUM(e.wrong) AS wrong, SUM(e.unanswered) AS unanswered, '
      'AVG(e.score) AS avg_score, MAX(e.score) AS best, '
      'SUM(e.duration) AS time FROM exams e '
      'LEFT JOIN pdfs p ON p.id=e.pdf_id GROUP BY e.pdf_id '
      'ORDER BY name COLLATE NOCASE',
    );
    final out = <Map<String, Object?>>[];
    for (final r in rows) {
      final d = _pack(r);
      final removed = (r['removed'] as num?)?.toInt() ?? 0;
      d['pdf_id'] = r['pdf_id'] == null ? null : (r['pdf_id']! as num).toInt();
      d['name'] = '${r['name']}${removed != 0 ? ' (removed)' : ''}';
      out.add(d);
    }
    return out;
  }
}
