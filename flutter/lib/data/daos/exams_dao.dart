import '../../core/python_json.dart';
import '../database.dart';
import '../models/db_models.dart';
import '../repositories.dart';

const List<String> examColumns = [
  'pdf_id',
  'pdf_name',
  'mode',
  'kind',
  'source',
  'started_at',
  'finished_at',
  'n_questions',
  'correct',
  'wrong',
  'unanswered',
  'score',
  'duration',
  'config',
];

class ExamsDao implements ExamRepository {
  ExamsDao(this.db);

  final AppDatabase db;

  @override
  Future<int> saveExam(
    Map<String, Object?> exam,
    List<Map<String, Object?>> answers,
  ) async {
    return db.inTransaction(() async {
      final placeholders = List.filled(examColumns.length, '?').join(',');
      final eid = await db.insert(
        'INSERT INTO exams(${examColumns.join(',')}) VALUES($placeholders)',
        [for (final c in examColumns) exam[c]],
      );
      for (final a in answers) {
        await db.execute(
          'INSERT INTO exam_answers(exam_id,pos,qnum,fp,chosen,correct,flagged,'
          'opt_order) VALUES(?,?,?,?,?,?,?,?)',
          [
            eid,
            a['pos'],
            a['qnum'],
            a['fp'],
            a['chosen'],
            _truthy(a['correct']) ? 1 : 0,
            _truthy(a['flagged']) ? 1 : 0,
            pythonJsonEncode(a['opt_order']),
          ],
        );
      }
      return eid;
    });
  }

  @override
  Future<List<ExamRow>> listExams({
    int? pdfId,
    int? limit,
    String? since,
  }) async {
    var sql = 'SELECT * FROM exams WHERE 1=1';
    final args = <Object?>[];
    if (pdfId != null && pdfId != 0) {
      sql += ' AND pdf_id=?';
      args.add(pdfId);
    }
    if (since != null && since.isNotEmpty) {
      sql += ' AND finished_at>=?';
      args.add(since);
    }
    sql += ' ORDER BY finished_at DESC, id DESC';
    if (limit != null && limit != 0) {
      sql += ' LIMIT ?';
      args.add(limit);
    }
    final rows = await db.query(sql, args);
    return [for (final r in rows) ExamRow.fromMap(r)];
  }

  @override
  Future<ExamRow?> getExam(int examId) async {
    final row = await db.queryOne('SELECT * FROM exams WHERE id=?', [examId]);
    return row == null ? null : ExamRow.fromMap(row);
  }

  @override
  Future<List<ExamAnswerRow>> examAnswers(int examId) async {
    final rows = await db.query(
      'SELECT * FROM exam_answers WHERE exam_id=? ORDER BY pos',
      [examId],
    );
    return [for (final r in rows) ExamAnswerRow.fromMap(r)];
  }

  @override
  Future<void> deleteExam(int examId) async {
    await db.execute('DELETE FROM exams WHERE id=?', [examId]);
  }

  @override
  Future<void> clearHistory() async {
    await db.backup(tag: 'before-clear-history');
    await db.inTransaction(() async {
      await db.execute('DELETE FROM exam_answers');
      await db.execute('DELETE FROM exams');
    });
  }

  bool _truthy(Object? value) {
    if (value == null) return false;
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) return value.isNotEmpty;
    return true;
  }
}
