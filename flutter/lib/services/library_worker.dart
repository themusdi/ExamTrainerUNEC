/// Worker-side library preparation (`Library.prepare`): hash and parse a PDF.
///
/// Kept in its own library so both [LibraryService] (synchronously) and the
/// task isolate entry point can call it without a circular import.
library;

import 'dart:io';

import '../core/result.dart';
import '../data/models/open_data.dart';
import '../pdf/pdf_loader.dart';

typedef ProgressFn = void Function(double fraction, String text);

/// Stat mtime as seconds; matches Python `os.stat().st_mtime` closely enough
/// for change detection.
double fileMtimeSeconds(FileStat stat) =>
    stat.modified.millisecondsSinceEpoch / 1000.0;

OpenData prepareOpenData({
  required String path,
  String? knownSha,
  int? knownSize,
  double? knownMtime,
  required String cacheDir,
  bool useCache = true,
  ProgressFn? progress,
}) {
  FileStat st;
  try {
    st = File(path).statSync();
    if (st.type == FileSystemEntityType.notFound) {
      throw const FileSystemException('No such file or directory');
    }
  } on FileSystemException {
    throw PdfLoadError(
      'The file was not found. It may have been moved, renamed or deleted.\n\n'
      '$path\n\nUse "Locate file…" in the PDF Library to point to its new place.',
    );
  }
  final mtime = fileMtimeSeconds(st);
  String? sha;
  if (knownSha != null &&
      RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(knownSha) &&
      knownSize == st.size &&
      knownMtime == mtime) {
    sha = knownSha;
  }
  if (sha == null) {
    progress?.call(0.0, 'Checking the file…');
    try {
      sha = fileSha256(
        path,
        progress: progress == null
            ? null
            : (done, total) =>
                  progress(0.1 * done / total, 'Checking the file…'),
      );
    } on FileSystemException catch (e) {
      throw PdfLoadError(
        'The file cannot be read: ${e.osError?.message ?? e.message}',
      );
    }
  }
  void pageProgress(int done, int total) {
    progress?.call(
      0.1 + 0.9 * done / (total < 1 ? 1 : total),
      'Reading the PDF…  page $done / $total',
    );
  }

  final questions = loadQuestions(
    path,
    sha,
    cacheDir,
    progress: progress == null ? null : pageProgress,
    useCache: useCache,
  );
  return OpenData(
    path: path,
    sha: sha,
    size: st.size,
    mtime: mtime,
    questions: questions,
  );
}
