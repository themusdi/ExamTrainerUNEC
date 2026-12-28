/// PDF library service: prepare, register, reopen, relink and bank cache.
///
/// Port of `library.py`. Heavy hashing/parsing lives in [prepare] (safe to run
/// in a worker isolate via [prepareInIsolate]); database methods run on the
/// calling isolate. The bank cache keeps at most [maxBanks] open banks in LRU
/// order and closes evicted banks.
library;

import 'dart:collection';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../core/result.dart';
import '../data/database.dart';
import '../data/models/db_models.dart';
import '../data/models/open_data.dart';
import '../pdf/pdf_loader.dart' show fileSha256;
import '../pdf/question_bank.dart';
import 'library_worker.dart';
import 'task_service.dart';

export 'library_worker.dart' show fileMtimeSeconds, prepareOpenData;

/// Result of reconciling saved question state with a parsed PDF.
class _StoredCopy {
  const _StoredCopy(this.path, this.sha, this.size, this.mtime);

  final String path;
  final String sha;
  final int size;
  final double mtime;
}

class ReconcileReport {
  ReconcileReport({
    this.changed = false,
    this.moved = 0,
    this.stale = 0,
    this.restored = 0,
  });

  bool changed;
  int moved;
  int stale;
  int restored;

  Map<String, Object?> toMap() => {
    'changed': changed,
    'moved': moved,
    'stale': stale,
    'restored': restored,
  };
}

/// Human text for a reconcile report ('' when nothing noteworthy happened).
String describeReport(ReconcileReport? report) {
  if (report == null) return '';
  final parts = <String>[];
  if (report.changed) {
    parts.add(
      'This PDF has changed since you last used it, so it was read again.',
    );
  }
  if (report.moved != 0) {
    parts.add(
      '${report.moved} question(s) got a new number - their notes, bookmarks '
      'and statistics moved with them.',
    );
  }
  if (report.restored != 0) {
    parts.add(
      '${report.restored} previously hidden question(s) were found again and '
      'restored.',
    );
  }
  if (report.stale != 0) {
    parts.add(
      '${report.stale} question(s) with saved notes / statistics no longer '
      'exist in the file. Their data was kept safely (hidden) and returns if '
      'the question reappears.',
    );
  }
  return parts.join('\n\n');
}

class LibraryService {
  LibraryService(
    this.db,
    this.cacheDir, {
    this.maxBanks = 3,
    this.importCopyDir,
  }) : assert(maxBanks > 0);

  final AppDatabase db;
  final String cacheDir;
  final int maxBanks;

  /// When set (Android/iOS), imported PDFs are copied to
  /// `<importCopyDir>/<sha256>.pdf` and that stable path is stored in the
  /// library. Desktop leaves this null and keeps external paths.
  final String? importCopyDir;
  final LinkedHashMap<int, QuestionBank> _banks = LinkedHashMap();

  int get openBankCount => _banks.length;

  // ------------------------------------------------------------ worker part
  /// Hash the file (unless size+mtime match [known]) and parse it (or load
  /// the cached parse). Mirrors `Library.prepare`.
  OpenData prepare(
    String path, {
    PdfRow? known,
    void Function(double fraction, String text)? progress,
    bool useCache = true,
  }) {
    final copy = importCopyDir == null ? null : _copyIntoAppStorage(path);
    return prepareOpenData(
      path: copy?.path ?? path,
      knownSha: copy?.sha ?? known?.sha256,
      knownSize: copy?.size ?? known?.size,
      knownMtime: copy?.mtime ?? known?.mtime,
      cacheDir: cacheDir,
      useCache: useCache,
      progress: progress,
    );
  }

  _StoredCopy? _copyIntoAppStorage(String source) {
    final file = File(source);
    FileStat sourceStat;
    try {
      sourceStat = file.statSync();
    } on FileSystemException {
      // Let prepareOpenData report the usual "file was not found" error.
      return null;
    }
    if (sourceStat.type == FileSystemEntityType.notFound) return null;
    final dir = Directory(importCopyDir!);
    if (p.isWithin(p.canonicalize(dir.path), p.canonicalize(source))) {
      return null; // Already an app-owned copy.
    }
    String sha;
    try {
      sha = fileSha256(source);
    } on FileSystemException catch (e) {
      throw PdfLoadError(
        'The file cannot be read: ${e.osError?.message ?? e.message}',
      );
    }
    try {
      dir.createSync(recursive: true);
      final dest = p.join(dir.path, '$sha.pdf');
      final destFile = File(dest);
      if (!destFile.existsSync() || destFile.lengthSync() != sourceStat.size) {
        final tmp = File(
          '$dest.tmp-$pid-${DateTime.now().microsecondsSinceEpoch}',
        );
        try {
          file.copySync(tmp.path);
          tmp.renameSync(dest);
        } catch (_) {
          try {
            if (tmp.existsSync()) tmp.deleteSync();
          } catch (_) {}
          rethrow;
        }
      }
      final stat = destFile.statSync();
      return _StoredCopy(dest, sha, stat.size, fileMtimeSeconds(stat));
    } on FileSystemException catch (e) {
      throw PdfLoadError(
        'The PDF could not be copied into app storage: '
        '${e.osError?.message ?? e.message}',
      );
    }
  }

  /// Runs [prepare] in a worker isolate with progress and cancellation.
  TaskHandle<OpenData> prepareInIsolate(
    String path, {
    PdfRow? known,
    bool useCache = true,
    TaskService? tasks,
    void Function(OpenData result)? onDone,
    void Function(Object error)? onError,
    void Function(double fraction, String text)? onProgress,
    void Function()? onCancel,
  }) {
    return (tasks ?? TaskService()).prepareInIsolate(
      path: path,
      knownSha: known?.sha256,
      knownSize: known?.size,
      knownMtime: known?.mtime,
      cacheDir: cacheDir,
      useCache: useCache,
      onDone: onDone,
      onError: onError,
      onProgress: onProgress,
      onCancel: onCancel,
    );
  }

  // ------------------------------------------------------------ main part
  /// `'ok' | 'missing' | 'modified'` compared with what was last read.
  String status(PdfRow row) {
    FileStat st;
    try {
      st = File(row.path).statSync();
      if (st.type == FileSystemEntityType.notFound) return 'missing';
    } on FileSystemException {
      return 'missing';
    }
    if (row.size != null &&
        (st.size != row.size || fileMtimeSeconds(st) != row.mtime)) {
      return 'modified';
    }
    return 'ok';
  }

  Future<({int pdfId, String status, String message})> register(
    OpenData data, {
    String? name,
    int? categoryId,
  }) async {
    var finalName = (name ?? p.basenameWithoutExtension(data.path)).trim();
    if (finalName.isEmpty) finalName = 'PDF';
    final byPath = await db.pdfDao.pdfByPath(data.path);
    if (byPath != null) {
      final changed = byPath.sha256 != data.sha;
      final wasRemoved = byPath.isRemoved;
      await db.pdfDao.addPdf(
        path: data.path,
        name: byPath.name,
        sha256: data.sha,
        size: data.size,
        mtime: data.mtime,
        qCount: questionFps(data.questions).length,
        categoryId: byPath.categoryId,
      );
      await reconcile(byPath.id, data);
      if (wasRemoved) {
        return (
          pdfId: byPath.id,
          status: 'existing',
          message:
              '"${byPath.name}" was restored to the library with its history.',
        );
      }
      if (changed) {
        return (
          pdfId: byPath.id,
          status: 'updated',
          message: '"${byPath.name}" had changed and was re-read.',
        );
      }
      return (
        pdfId: byPath.id,
        status: 'existing',
        message: '"${byPath.name}" is already in the library.',
      );
    }
    for (final other in await db.pdfDao.pdfsBySha(data.sha)) {
      if (other.isRemoved || !File(other.path).existsSync()) {
        try {
          await db.pdfDao.updatePdf(
            other.id,
            path: data.path,
            removed: 0,
            size: data.size,
            mtime: data.mtime,
          );
        } catch (_) {
          continue;
        }
        await reconcile(other.id, data);
        return (
          pdfId: other.id,
          status: 'relinked',
          message: '"${other.name}" was found at its new location.',
        );
      }
      return (
        pdfId: other.id,
        status: 'duplicate',
        message:
            'This file has exactly the same content as "${other.name}" which '
            'is already in the library, so it was not added again.',
      );
    }
    final pid = await db.pdfDao.addPdf(
      path: data.path,
      name: finalName,
      sha256: data.sha,
      size: data.size,
      mtime: data.mtime,
      qCount: questionFps(data.questions).length,
      categoryId: categoryId,
    );
    return (
      pdfId: pid,
      status: 'new',
      message:
          '"$finalName" added - ${questionFps(data.questions).length} '
          'questions found.',
    );
  }

  Future<ReconcileReport> reconcile(int pdfId, OpenData data) async {
    final counts = await db.qStateDao.reconcileQuestions(
      pdfId,
      questionFps(data.questions),
    );
    return ReconcileReport(
      moved: counts.moved,
      stale: counts.stale,
      restored: counts.restored,
    );
  }

  /// Update the record after reading the PDF and build the Bank.
  Future<({QuestionBank bank, ReconcileReport report})> completeOpen(
    int pdfId,
    OpenData data,
  ) async {
    final row = await db.pdfDao.getPdf(pdfId);
    if (row == null) {
      throw DatabaseError('No PDF with id $pdfId in the library.');
    }
    final changed = (row.sha256 ?? '').isNotEmpty && row.sha256 != data.sha;
    final report = await reconcile(pdfId, data);
    report.changed = changed;
    await db.pdfDao.updatePdf(
      pdfId,
      sha256: data.sha,
      size: data.size,
      mtime: data.mtime,
      qCount: questionFps(data.questions).length,
      lastOpened: db.now(),
    );
    final bank = QuestionBank(
      path: row.path,
      questions: data.questions,
      pdfId: pdfId,
      name: row.name,
    );
    remember(bank);
    return (bank: bank, report: report);
  }

  /// Point an existing record at another file. Returns the reconcile report.
  Future<ReconcileReport> relink(
    int pdfId,
    String newPath,
    OpenData data,
  ) async {
    final clash = await db.pdfDao.pdfByPath(data.path);
    if (clash != null && clash.id != pdfId) {
      throw ValueError(
        'That file is already in the library as "${clash.name}".',
      );
    }
    final row = await db.pdfDao.getPdf(pdfId);
    if (row == null) {
      throw DatabaseError('No PDF with id $pdfId in the library.');
    }
    final changed = (row.sha256 ?? '').isNotEmpty && row.sha256 != data.sha;
    await db.pdfDao.updatePdf(
      pdfId,
      path: data.path,
      sha256: data.sha,
      size: data.size,
      mtime: data.mtime,
      qCount: questionFps(data.questions).length,
      removed: 0,
    );
    final report = await reconcile(pdfId, data);
    report.changed = changed;
    forget(pdfId);
    return report;
  }

  // ------------------------------------------------------------ bank cache
  /// The open bank if the file on disk is still the one we read.
  Future<QuestionBank?> cachedBank(int pdfId) async {
    final bank = _banks[pdfId];
    if (bank == null) return null;
    final row = await db.pdfDao.getPdf(pdfId);
    if (row == null || status(row) == 'modified' || row.path != bank.path) {
      forget(pdfId);
      return null;
    }
    _banks.remove(pdfId);
    _banks[pdfId] = bank;
    return bank;
  }

  void remember(QuestionBank bank) {
    final id = bank.pdfId;
    if (id == null) return;
    _banks.remove(id);
    _banks[id] = bank;
    while (_banks.length > maxBanks) {
      final oldest = _banks.keys.first;
      final old = _banks.remove(oldest);
      old?.close();
    }
  }

  void forget(int pdfId) {
    final bank = _banks.remove(pdfId);
    bank?.close();
  }

  void closeAll() {
    for (final bank in _banks.values) {
      bank.close();
    }
    _banks.clear();
  }
}
