/// Smart revision pools, ported from `revision.py`.
library;

import '../data/database.dart';
import '../data/models/db_models.dart';
import '../data/models/exam_models.dart';
import '../pdf/question_bank.dart';

/// Source keys and their SQL predicates and labels (same order as Python).
const Map<String, ({String label, String where})> revisionSources = {
  'mistakes': (label: 'Active mistakes', where: 'q.in_mistakes=1'),
  'skipped': (label: 'Unanswered', where: 'q.in_skipped=1'),
  'marked': (label: 'Marked for review', where: 'q.marked=1'),
  'difficult': (label: 'Difficult', where: 'q.difficult=1'),
  'favorite': (label: 'Favourites', where: 'q.favorite=1'),
  'notes': (label: 'With notes', where: "q.note<>''"),
};

class RevisionService {
  RevisionService(this.db);

  final AppDatabase db;

  /// `{source: number of questions}`; stale questions are not counted.
  Future<Map<String, int>> counts({int? pdfId}) async {
    final out = <String, int>{};
    for (final entry in revisionSources.entries) {
      final rows = await db.qStateDao.listQ(
        pdfId: pdfId,
        where: entry.value.where,
      );
      out[entry.key] = rows.length;
    }
    return out;
  }

  /// `{pdf_id: {source: n}}` for every library PDF with any flagged question.
  Future<Map<int, Map<String, int>>> countsByPdf() async {
    final res = <int, Map<String, int>>{};
    for (final entry in revisionSources.entries) {
      final rows = await db.query(
        'SELECT q.pdf_id AS pid, COUNT(*) AS n FROM qstate q '
        'JOIN pdfs p ON p.id=q.pdf_id '
        'WHERE q.stale=0 AND q.qnum IS NOT NULL AND p.removed=0 AND '
        '${entry.value.where} GROUP BY q.pdf_id',
      );
      for (final r in rows) {
        final pid = (r['pid']! as num).toInt();
        final map = res.putIfAbsent(pid, () {
          return {for (final k in revisionSources.keys) k: 0};
        });
        map[entry.key] = (r['n']! as num).toInt();
      }
    }
    return res;
  }

  /// Rows for the union of the chosen sources.
  Future<List<QStateRow>> questions(
    int pdfId,
    List<String> sources, {
    bool mostMissedFirst = true,
  }) {
    final whereParts = [
      for (final s in sources)
        if (revisionSources.containsKey(s)) revisionSources[s]!.where,
    ];
    final where = whereParts.isEmpty ? '0' : whereParts.join(' OR ');
    final order = mostMissedFirst ? 'q.times_wrong DESC, q.qnum' : 'q.qnum';
    return db.qStateDao.listQ(pdfId: pdfId, where: where, order: order);
  }

  Future<List<int>> pool(
    int pdfId,
    List<String> sources, {
    QuestionBank? bank,
    bool mostMissedFirst = true,
  }) async {
    final rows = await questions(
      pdfId,
      sources,
      mostMissedFirst: mostMissedFirst,
    );
    final nums = [for (final r in rows) r.qnum!];
    if (bank == null) return nums;
    return [
      for (final n in nums)
        if (bank.q.containsKey(n)) n,
    ];
  }

  Future<ExamConfig> makeConfig(
    int pdfId,
    List<String> sources, {
    QuestionBank? bank,
    String mode = 'standard',
    String? label,
    bool revision = true,
  }) async {
    final nums = await pool(pdfId, sources, bank: bank);
    final src = sources.length == 1 ? sources[0] : 'revision';
    final names = sources
        .map((s) => revisionSources[s]?.label ?? _missingSource(s))
        .join(', ');
    return ExamConfig(
      pdfId: pdfId,
      mode: mode,
      pool: nums,
      count: nums.length,
      revision: revision,
      source: src,
      sourceLabel: label ?? names,
    );
  }

  String _missingSource(String s) {
    // Python raises KeyError for an unknown source in make_config.
    throw ArgumentError('Unknown revision source: $s');
  }

  /// Manually take a question off the active mistake / unanswered lists.
  Future<void> clearMistake(int pdfId, String fp, int qnum) async {
    await db.qStateDao.setQField(pdfId, fp, qnum, 'in_mistakes', 0);
    await db.qStateDao.setQField(pdfId, fp, qnum, 'in_skipped', 0);
  }
}
