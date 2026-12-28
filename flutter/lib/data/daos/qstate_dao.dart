import '../../core/result.dart';
import '../database.dart';
import '../models/db_models.dart';
import '../repositories.dart';

const Set<String> qFlags = {
  'favorite',
  'difficult',
  'marked',
  'in_mistakes',
  'in_skipped',
};

class QStateDao implements QStateRepository {
  QStateDao(this.db);

  final AppDatabase db;

  @override
  Future<ReconcileCounts> reconcileQuestions(
    int pdfId,
    Map<int, String> fps,
  ) async {
    final fpToNum = <String, int>{};
    final nums = fps.keys.toList()..sort();
    for (final n in nums) {
      fpToNum.putIfAbsent(fps[n]!, () => n);
    }
    var moved = 0;
    var stale = 0;
    var restored = 0;
    final ts = db.now();
    await db.inTransaction(() async {
      final rows = await db.query(
        'SELECT id, fp, qnum, stale FROM qstate WHERE pdf_id=?',
        [pdfId],
      );
      for (final r in rows) {
        final id = (r['id']! as num).toInt();
        final fp = r['fp']! as String;
        final qnum = (r['qnum'] as num?)?.toInt();
        final isStale = (r['stale']! as num).toInt() != 0;
        final newNum = fpToNum[fp];
        if (newNum == null) {
          if (!isStale) {
            stale++;
            await db.execute(
              'UPDATE qstate SET stale=1, last_qnum=qnum, qnum=NULL, '
              'updated_at=? WHERE id=?',
              [ts, id],
            );
          }
        } else if (isStale || qnum != newNum) {
          if (isStale) {
            restored++;
          } else {
            moved++;
          }
          await db.execute(
            'UPDATE qstate SET stale=0, qnum=?, updated_at=? WHERE id=?',
            [newNum, ts, id],
          );
        }
      }
    });
    return ReconcileCounts(moved: moved, stale: stale, restored: restored);
  }

  @override
  Future<Map<int, QStateRow>> qstates(int pdfId) async {
    final rows = await db.query(
      'SELECT * FROM qstate WHERE pdf_id=? AND stale=0 AND qnum IS NOT NULL',
      [pdfId],
    );
    final out = <int, QStateRow>{};
    for (final r in rows) {
      final row = QStateRow.fromMap(r);
      out[row.qnum!] = row;
    }
    return out;
  }

  @override
  Future<QStateRow?> getQ(int pdfId, String fp) async {
    final row = await db.queryOne(
      'SELECT * FROM qstate WHERE pdf_id=? AND fp=?',
      [pdfId, fp],
    );
    return row == null ? null : QStateRow.fromMap(row);
  }

  @override
  Future<void> setQField(
    int pdfId,
    String fp,
    int qnum,
    String field,
    Object? value,
  ) async {
    if (!qFlags.contains(field) && field != 'note') {
      throw ValueError('Bad question field: $field');
    }
    Object? stored;
    if (field == 'note') {
      final text = (value ?? '').toString().trim();
      final runes = text.runes.toList();
      stored = runes.length <= 5000
          ? text
          : String.fromCharCodes(runes.sublist(0, 5000));
    } else {
      stored = _truthy(value) ? 1 : 0;
    }
    final ts = db.now();
    await db.inTransaction(() async {
      await db.execute(
        'INSERT OR IGNORE INTO qstate(pdf_id,fp,qnum,updated_at) '
        'VALUES(?,?,?,?)',
        [pdfId, fp, qnum, ts],
      );
      await db.execute(
        'UPDATE qstate SET $field=?, qnum=?, stale=0, updated_at=? '
        'WHERE pdf_id=? AND fp=?',
        [stored, qnum, ts, pdfId, fp],
      );
    });
  }

  @override
  Future<void> recordResults(
    int pdfId,
    bool revision,
    List<ExamResultRecord> results,
  ) async {
    final ts = db.now();
    await db.inTransaction(() async {
      for (final r in results) {
        await db.execute(
          'INSERT OR IGNORE INTO qstate(pdf_id,fp,qnum,updated_at) '
          'VALUES(?,?,?,?)',
          [pdfId, r.fp, r.num, ts],
        );
        final marked = r.flagged ? 1 : 0;
        if (r.status == 'correct') {
          await db.execute(
            'UPDATE qstate SET times_correct=times_correct+1, '
            "last_result='correct', in_skipped=0, "
            'in_mistakes=CASE WHEN ?=1 THEN 0 ELSE in_mistakes END, '
            'qnum=?, marked=?, stale=0, last_seen=?, updated_at=? '
            'WHERE pdf_id=? AND fp=?',
            [revision ? 1 : 0, r.num, marked, ts, ts, pdfId, r.fp],
          );
        } else if (r.status == 'wrong') {
          await db.execute(
            'UPDATE qstate SET times_wrong=times_wrong+1, '
            "last_result='wrong', in_mistakes=1, in_skipped=0, last_wrong=?, "
            'qnum=?, marked=?, stale=0, last_seen=?, updated_at=? '
            'WHERE pdf_id=? AND fp=?',
            [ts, r.num, marked, ts, ts, pdfId, r.fp],
          );
        } else {
          await db.execute(
            'UPDATE qstate SET times_skipped=times_skipped+1, '
            "last_result='skipped', in_skipped=1, qnum=?, marked=?, stale=0, "
            'last_seen=?, updated_at=? WHERE pdf_id=? AND fp=?',
            [r.num, marked, ts, ts, pdfId, r.fp],
          );
        }
      }
    });
  }

  @override
  Future<List<QStateRow>> listQ({
    int? pdfId,
    String where = '1=1',
    List<Object?> params = const [],
    String order = 'p.name COLLATE NOCASE, q.qnum',
  }) async {
    var sql =
        'SELECT q.*, p.name AS pdf_name FROM qstate q '
        'JOIN pdfs p ON p.id=q.pdf_id '
        'WHERE q.stale=0 AND q.qnum IS NOT NULL AND p.removed=0 AND '
        '($where)';
    final args = <Object?>[...params];
    if (pdfId != null && pdfId != 0) {
      sql += ' AND q.pdf_id=?';
      args.add(pdfId);
    }
    sql += ' ORDER BY $order';
    final rows = await db.query(sql, args);
    return [for (final r in rows) QStateRow.fromMap(r)];
  }

  bool _truthy(Object? value) {
    if (value == null) return false;
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) return value.isNotEmpty;
    return true;
  }
}
