/// Row models for the SQLite tables. Field names mirror the Python `sqlite3.Row`
/// columns so services can be compared with the Python reference.
library;

int _asInt(Object? value) => (value as num).toInt();
int? _asIntOrNull(Object? value) =>
    value == null ? null : (value as num).toInt();
double? _asDoubleOrNull(Object? value) =>
    value == null ? null : (value as num).toDouble();
String? _asStringOrNull(Object? value) => value?.toString();

class CategoryRow {
  const CategoryRow({
    required this.id,
    required this.name,
    required this.count,
  });

  final int id;
  final String name;

  /// Number of non-removed PDFs in this category (`n` in Python).
  final int count;

  Map<String, Object?> toMap() => {'id': id, 'name': name, 'n': count};
}

class PdfRow {
  const PdfRow({
    required this.id,
    required this.path,
    required this.pathKey,
    required this.name,
    required this.categoryId,
    required this.sha256,
    required this.size,
    required this.mtime,
    required this.qCount,
    required this.addedAt,
    required this.lastOpened,
    required this.removed,
    this.category,
  });

  factory PdfRow.fromMap(Map<String, Object?> r) => PdfRow(
    id: _asInt(r['id']),
    path: r['path']! as String,
    pathKey: r['path_key']! as String,
    name: r['name']! as String,
    categoryId: _asIntOrNull(r['category_id']),
    sha256: _asStringOrNull(r['sha256']),
    size: _asIntOrNull(r['size']),
    mtime: _asDoubleOrNull(r['mtime']),
    qCount: _asInt(r['q_count']),
    addedAt: r['added_at']! as String,
    lastOpened: _asStringOrNull(r['last_opened']),
    removed: _asInt(r['removed']),
    category: _asStringOrNull(r['category']),
  );

  final int id;
  final String path;
  final String pathKey;
  final String name;
  final int? categoryId;
  final String? sha256;
  final int? size;
  final double? mtime;
  final int qCount;
  final String addedAt;
  final String? lastOpened;
  final int removed;

  /// Joined category name when selected with `get_pdf`/`list_pdfs`.
  final String? category;

  bool get isRemoved => removed != 0;

  Map<String, Object?> toMap() => {
    'id': id,
    'path': path,
    'path_key': pathKey,
    'name': name,
    'category_id': categoryId,
    'sha256': sha256,
    'size': size,
    'mtime': mtime,
    'q_count': qCount,
    'added_at': addedAt,
    'last_opened': lastOpened,
    'removed': removed,
    if (category != null) 'category': category,
  };
}

class QStateRow {
  const QStateRow({
    required this.id,
    required this.pdfId,
    required this.fp,
    required this.qnum,
    required this.lastQnum,
    required this.favorite,
    required this.difficult,
    required this.marked,
    required this.note,
    required this.timesWrong,
    required this.timesCorrect,
    required this.timesSkipped,
    required this.inMistakes,
    required this.inSkipped,
    required this.lastResult,
    required this.lastSeen,
    required this.lastWrong,
    required this.stale,
    required this.updatedAt,
    this.pdfName,
  });

  factory QStateRow.fromMap(Map<String, Object?> r) => QStateRow(
    id: _asInt(r['id']),
    pdfId: _asInt(r['pdf_id']),
    fp: r['fp']! as String,
    qnum: _asIntOrNull(r['qnum']),
    lastQnum: _asIntOrNull(r['last_qnum']),
    favorite: _asInt(r['favorite']),
    difficult: _asInt(r['difficult']),
    marked: _asInt(r['marked']),
    note: r['note']! as String,
    timesWrong: _asInt(r['times_wrong']),
    timesCorrect: _asInt(r['times_correct']),
    timesSkipped: _asInt(r['times_skipped']),
    inMistakes: _asInt(r['in_mistakes']),
    inSkipped: _asInt(r['in_skipped']),
    lastResult: _asStringOrNull(r['last_result']),
    lastSeen: _asStringOrNull(r['last_seen']),
    lastWrong: _asStringOrNull(r['last_wrong']),
    stale: _asInt(r['stale']),
    updatedAt: _asStringOrNull(r['updated_at']),
    pdfName: _asStringOrNull(r['pdf_name']),
  );

  final int id;
  final int pdfId;
  final String fp;
  final int? qnum;
  final int? lastQnum;
  final int favorite;
  final int difficult;
  final int marked;
  final String note;
  final int timesWrong;
  final int timesCorrect;
  final int timesSkipped;
  final int inMistakes;
  final int inSkipped;
  final String? lastResult;
  final String? lastSeen;
  final String? lastWrong;
  final int stale;
  final String? updatedAt;

  /// Joined PDF name when selected with `list_q`.
  final String? pdfName;

  Map<String, Object?> toMap() => {
    'id': id,
    'pdf_id': pdfId,
    'fp': fp,
    'qnum': qnum,
    'last_qnum': lastQnum,
    'favorite': favorite,
    'difficult': difficult,
    'marked': marked,
    'note': note,
    'times_wrong': timesWrong,
    'times_correct': timesCorrect,
    'times_skipped': timesSkipped,
    'in_mistakes': inMistakes,
    'in_skipped': inSkipped,
    'last_result': lastResult,
    'last_seen': lastSeen,
    'last_wrong': lastWrong,
    'stale': stale,
    'updated_at': updatedAt,
    if (pdfName != null) 'pdf_name': pdfName,
  };
}

class ExamRow {
  const ExamRow({
    required this.id,
    required this.pdfId,
    required this.pdfName,
    required this.mode,
    required this.kind,
    required this.source,
    required this.startedAt,
    required this.finishedAt,
    required this.nQuestions,
    required this.correct,
    required this.wrong,
    required this.unanswered,
    required this.score,
    required this.duration,
    required this.config,
  });

  factory ExamRow.fromMap(Map<String, Object?> r) => ExamRow(
    id: _asInt(r['id']),
    pdfId: _asIntOrNull(r['pdf_id']),
    pdfName: r['pdf_name']! as String,
    mode: r['mode']! as String,
    kind: r['kind']! as String,
    source: _asStringOrNull(r['source']),
    startedAt: _asStringOrNull(r['started_at']),
    finishedAt: r['finished_at']! as String,
    nQuestions: _asInt(r['n_questions']),
    correct: _asInt(r['correct']),
    wrong: _asInt(r['wrong']),
    unanswered: _asInt(r['unanswered']),
    score: (r['score']! as num).toDouble(),
    duration: (r['duration']! as num).toDouble(),
    config: _asStringOrNull(r['config']),
  );

  final int id;
  final int? pdfId;
  final String pdfName;
  final String mode;
  final String kind;
  final String? source;
  final String? startedAt;
  final String finishedAt;
  final int nQuestions;
  final int correct;
  final int wrong;
  final int unanswered;
  final double score;
  final double duration;
  final String? config;

  Map<String, Object?> toMap() => {
    'id': id,
    'pdf_id': pdfId,
    'pdf_name': pdfName,
    'mode': mode,
    'kind': kind,
    'source': source,
    'started_at': startedAt,
    'finished_at': finishedAt,
    'n_questions': nQuestions,
    'correct': correct,
    'wrong': wrong,
    'unanswered': unanswered,
    'score': score,
    'duration': duration,
    'config': config,
  };
}

class ExamAnswerRow {
  const ExamAnswerRow({
    required this.examId,
    required this.pos,
    required this.qnum,
    required this.fp,
    required this.chosen,
    required this.correct,
    required this.flagged,
    required this.optOrder,
  });

  factory ExamAnswerRow.fromMap(Map<String, Object?> r) => ExamAnswerRow(
    examId: _asInt(r['exam_id']),
    pos: _asInt(r['pos']),
    qnum: _asInt(r['qnum']),
    fp: _asStringOrNull(r['fp']),
    chosen: _asIntOrNull(r['chosen']),
    correct: _asInt(r['correct']),
    flagged: _asInt(r['flagged']),
    optOrder: _asStringOrNull(r['opt_order']),
  );

  final int examId;
  final int pos;
  final int qnum;
  final String? fp;
  final int? chosen;
  final int correct;
  final int flagged;
  final String? optOrder;

  Map<String, Object?> toMap() => {
    'exam_id': examId,
    'pos': pos,
    'qnum': qnum,
    'fp': fp,
    'chosen': chosen,
    'correct': correct,
    'flagged': flagged,
    'opt_order': optOrder,
  };
}

/// One entry passed to `record_results`: `{num, fp, status, flagged}`.
class ExamResultRecord {
  const ExamResultRecord({
    required this.num,
    required this.fp,
    required this.status,
    this.flagged = false,
  });

  final int num;
  final String fp;

  /// `'correct'`, `'wrong'` or `'skipped'`.
  final String status;
  final bool flagged;

  Map<String, Object?> toMap() => {
    'num': num,
    'fp': fp,
    'status': status,
    'flagged': flagged,
  };
}

/// Threshold for a future migration backup/prune. Kept separate from the
/// service-level reconcile report so the database layer stays UI-free.
class ReconcileCounts {
  const ReconcileCounts({
    required this.moved,
    required this.stale,
    required this.restored,
  });

  final int moved;
  final int stale;
  final int restored;

  Map<String, int> toMap() => {
    'moved': moved,
    'stale': stale,
    'restored': restored,
  };
}
