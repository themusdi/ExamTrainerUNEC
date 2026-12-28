/// Session persistence helpers around `Session`, `exams`, `exam_answers`,
/// `qstate` and `session_state`.
library;

import '../data/database.dart';
import '../data/models/db_models.dart';
import '../data/models/exam_models.dart';
import '../pdf/question_bank.dart';

class SessionService {
  SessionService(this.db);

  final AppDatabase db;

  /// Saves the crash-recovery snapshot (`session_state`).
  Future<void> saveState(Session session) => saveSnapshot(session.toState());

  /// Saves a pre-built snapshot payload (used when state is captured before an async write).
  Future<void> saveSnapshot(Map<String, Object?> state) =>
      db.snapshotDao.saveState(state);

  /// Rebuilds a saved session; returns null when there is no usable snapshot.
  ///
  /// Throws [ValueError] when a snapshot exists but none of its questions are
  /// in [bank] any more (Python `Session.from_state`).
  Future<Session?> restoreState(QuestionBank bank) async {
    final state = await db.snapshotDao.loadState();
    if (state is! Map) return null;
    return Session.fromState(bank, state.cast<String, Object?>());
  }

  Future<void> clearState() => db.snapshotDao.clearState();

  /// Saves the finished exam + answers, records question state (revision
  /// correct answers clear active mistakes/skipped), and clears the snapshot.
  /// Returns the new exam id.
  Future<int> saveFinished(Session session, String pdfName) async {
    final eid = await db.examsDao.saveExam(
      session.examRecord(pdfName),
      session.answerRecords(),
    );
    final pdfId = session.config.pdfId;
    if (pdfId != null) {
      await db.qStateDao.recordResults(pdfId, session.config.revision, [
        for (final r in session.results())
          ExamResultRecord(
            num: r['num']! as int,
            fp: r['fp']! as String,
            status: r['status']! as String,
            flagged: r['flagged'] == true,
          ),
      ]);
    }
    await db.snapshotDao.clearState();
    return eid;
  }

  /// Rebuilds a finished exam for review, locating questions by fingerprint.
  Future<Session> loadHistorySession(QuestionBank bank, int examId) async {
    final exam = await db.examsDao.getExam(examId);
    if (exam == null) {
      throw ArgumentError.value(examId, 'examId', 'No such exam');
    }
    final answers = [
      for (final a in await db.examsDao.examAnswers(examId)) a.toMap(),
    ];
    return Session.fromRecord(bank, exam.toMap(), answers);
  }

  Future<void> deleteExam(int examId) => db.examsDao.deleteExam(examId);

  Future<void> clearHistory() => db.examsDao.clearHistory();
}
