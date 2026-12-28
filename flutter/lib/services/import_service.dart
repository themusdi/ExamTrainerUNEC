/// PDF file picking and the multi-file import pipeline.
///
/// Mirrors `ui/setup_screen.py::browse` and `ui/app.py::App.import_pdfs`:
/// * `FileImportService` wraps the platform `file_selector` dialog.
/// * `PdfImportService` prepares each file through [LibraryService], then registers successful
///   files and returns the exact Python messages for the UI to show as toast/dialog.
library;

import 'package:file_selector/file_selector.dart';
import 'package:path/path.dart' as p;

import '../controllers/task_controller.dart';
import '../core/result.dart';
import '../data/database.dart';
import '../data/models/open_data.dart';
import 'library_service.dart';

/// Platform file picker abstraction so tests can supply PDF paths without a native dialog.
abstract interface class PdfFilePicker {
  /// Returns the selected PDF paths, or an empty list when the dialog is cancelled.
  Future<List<String>> pickPdfPaths();
}

/// Default file picker backed by `file_selector`.
class FileImportService implements PdfFilePicker {
  const FileImportService();

  /// `file_selector` supports every desktop and mobile target of this app.
  static bool checkBrowseAvailable() => true;

  @override
  Future<List<String>> pickPdfPaths() async {
    try {
      final files = await openFiles(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'PDF files', extensions: ['pdf']),
          XTypeGroup(label: 'All files'),
        ],
      );
      return [for (final file in files) file.path];
    } on Exception {
      // A missing/cancelled platform dialog behaves like an empty selection.
      return const [];
    }
  }
}

/// Result of importing one or more PDF paths into the library.
class ImportOutcome {
  const ImportOutcome({
    this.lines = const [],
    this.errors = const [],
    this.newPdfId,
  });

  /// Messages returned by `LibraryService.register` for successful files.
  final List<String> lines;

  /// `basename(path):\n<message>` entries for files that could not be read.
  final List<String> errors;

  /// The library id of the last file registered (Python `new_id`).
  final int? newPdfId;

  static const ImportOutcome empty = ImportOutcome();

  bool get hasErrors => errors.isNotEmpty;

  /// Python shows an error dialog titled `Import` when any file failed.
  bool get showsErrorDialog => errors.isNotEmpty;

  /// Python shows an info dialog titled `Import finished` for multiple successful files.
  bool get showsInfoDialog => errors.isEmpty && lines.length > 1;

  /// Python shows a toast for exactly one successful file.
  String? get toast =>
      errors.isEmpty && lines.length == 1 ? lines.single : null;

  /// Error/info dialog message with the exact Python joins.
  String get errorMessage => [...errors, ...lines].join('\n\n');
  String get infoMessage => lines.join('\n');
}

class _PreparedFile {
  const _PreparedFile(this.path, this.data, this.error);

  final String path;
  final OpenData? data;
  final String? error;
}

/// Prepares PDFs with progress/cancel and registers them into the library.
class PdfImportService {
  PdfImportService({
    required this.db,
    required this.library,
    required this.tasks,
  });

  final AppDatabase db;
  final LibraryService library;
  final TaskController tasks;

  /// Runs the import as an app-level background task.
  ///
  /// Throws [TaskBusyException] if another task is active, and [CancelledError] when the user
  /// cancels the progress strip. Per-file PDF errors are returned in [ImportOutcome.errors].
  Future<ImportOutcome> importPaths(
    List<String> rawPaths, {
    int? categoryId,
  }) async {
    final paths = [
      for (final path in rawPaths)
        if (path.isNotEmpty) path,
    ];
    if (paths.isEmpty) return ImportOutcome.empty;

    final handle = tasks.start<List<_PreparedFile>>(
      label: 'Importing…',
      work: (progress) {
        final out = <_PreparedFile>[];
        for (var i = 0; i < paths.length; i++) {
          final path = paths[i];
          final base = p.basename(path);
          void sub(double fraction, String text) {
            progress((i + fraction) / paths.length, '$base: $text');
          }

          try {
            out.add(
              _PreparedFile(path, library.prepare(path, progress: sub), null),
            );
          } on PdfLoadError catch (e) {
            out.add(_PreparedFile(path, null, e.message));
          }
        }
        return out;
      },
    );

    // Awaiting the handle also surfaces cancellation/errors from prepare.
    final prepared = await handle.future;
    final lines = <String>[];
    final errors = <String>[];
    int? newId;
    for (final item in prepared) {
      final error = item.error;
      if (error != null) {
        errors.add('${p.basename(item.path)}:\n$error');
        continue;
      }
      final result = await library.register(
        item.data!,
        categoryId: categoryId,
        // Mobile copies are stored under their SHA-256 name; keep the
        // original file name for the library entry.
        name: library.importCopyDir == null
            ? null
            : p.basenameWithoutExtension(item.path),
      );
      lines.add(result.message);
      newId = result.pdfId;
    }
    return ImportOutcome(lines: lines, errors: errors, newPdfId: newId);
  }
}
