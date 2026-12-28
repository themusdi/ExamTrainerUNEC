/// Repository interfaces for the SQLite data layer.
library;

import 'models/db_models.dart';

abstract interface class SettingsRepository {
  Future<Object?> getSetting(String key, {Object? defaultValue});
  Future<void> setSetting(String key, Object? value);
  Future<Map<String, Object?>> allSettings();
}

abstract interface class CategoriesRepository {
  Future<List<CategoryRow>> listCategories();
  Future<int> addCategory(String name);
  Future<void> renameCategory(int cid, String name);
  Future<void> deleteCategory(int cid);
}

abstract interface class PdfRepository {
  Future<int> addPdf({
    required String path,
    required String name,
    required String? sha256,
    required int? size,
    required double? mtime,
    required int qCount,
    int? categoryId,
  });
  Future<PdfRow?> getPdf(int pdfId);
  Future<PdfRow?> pdfByPath(String path);
  Future<List<PdfRow>> pdfsBySha(String sha);
  Future<List<PdfRow>> listPdfs({
    bool includeRemoved = false,
    int? categoryId,
    String? search,
  });
  Future<List<PdfRow>> recentPdfs({int limit = 5});
  Future<void> updatePdf(
    int pdfId, {
    Object? path = _unset,
    Object? name = _unset,
    Object? categoryId = _unset,
    Object? sha256 = _unset,
    Object? size = _unset,
    Object? mtime = _unset,
    Object? qCount = _unset,
    Object? lastOpened = _unset,
    Object? removed = _unset,
  });
  Future<void> removePdf(int pdfId);
}

abstract interface class QStateRepository {
  Future<ReconcileCounts> reconcileQuestions(int pdfId, Map<int, String> fps);
  Future<Map<int, QStateRow>> qstates(int pdfId);
  Future<QStateRow?> getQ(int pdfId, String fp);
  Future<void> setQField(
    int pdfId,
    String fp,
    int qnum,
    String field,
    Object? value,
  );
  Future<void> recordResults(
    int pdfId,
    bool revision,
    List<ExamResultRecord> results,
  );
  Future<List<QStateRow>> listQ({
    int? pdfId,
    String where = '1=1',
    List<Object?> params = const [],
    String order = 'p.name COLLATE NOCASE, q.qnum',
  });
}

abstract interface class ExamRepository {
  Future<int> saveExam(
    Map<String, Object?> exam,
    List<Map<String, Object?>> answers,
  );
  Future<List<ExamRow>> listExams({int? pdfId, int? limit, String? since});
  Future<ExamRow?> getExam(int examId);
  Future<List<ExamAnswerRow>> examAnswers(int examId);
  Future<void> deleteExam(int examId);
  Future<void> clearHistory();
}

abstract interface class SnapshotRepository {
  Future<void> saveState(Object? data);
  Future<Object?> loadState();
  Future<void> clearState();
}

abstract interface class BackupRepository {
  Future<String> backup({String tag, int keep});
  Future<String?> autoBackup();
  Future<String?> maybeBackupBeforeFlutter();
  Future<int> userVersion();
}

const Object _unset = Object();
