/// Exam start/resume workflow, including the unfinished-exam snapshot guard.
///
/// Ports `ui/app.py::App.start_exam` and `App.resume_interrupted` without UI imports so the
/// guard and restore rules can be unit-tested. Screens supply the confirmation dialog callback.
library;

import '../core/result.dart';
import '../data/database.dart';
import '../data/models/db_models.dart';
import '../data/models/exam_models.dart';
import '../pdf/question_bank.dart';
import '../services/library_service.dart';
import '../services/session_service.dart';
import '../services/settings_service.dart';

/// Choice returned by the unfinished-exam guard (`ui/app.py::start_exam`).
enum UnfinishedExamChoice { resume, discard, cancel }

/// Result of a start/resume attempt.
enum ExamFlowAction { none, started, resumed, cancelled, failed }

/// True for a value that Python would treat as a saved snapshot (`if state:`).
bool isSnapshotPresent(Object? raw) {
  if (raw == null) return false;
  if (raw is bool) return raw;
  if (raw is num) return raw != 0;
  if (raw is String) return raw.isNotEmpty;
  if (raw is Map) return raw.isNotEmpty;
  if (raw is Iterable) return raw.isNotEmpty;
  return true;
}

/// Bank load result plus the optional "PDF has changed" notice title/message.
class BankOpenResult {
  const BankOpenResult({
    required this.bank,
    this.noticeTitle,
    this.noticeMessage,
  });

  final QuestionBank bank;
  final String? noticeTitle;
  final String? noticeMessage;
}

/// Outcome returned to screens so they can show the same dialogs/toasts as Python.
class ExamFlowResult {
  const ExamFlowResult({
    required this.action,
    this.session,
    this.errorTitle,
    this.errorMessage,
    this.noticeTitle,
    this.noticeMessage,
    this.toast,
    this.toastIsError = false,
  });

  final ExamFlowAction action;
  final Session? session;

  /// Warning/error dialog (`New exam`, `Resume exam`, `Cannot open ...`).
  final String? errorTitle;
  final String? errorMessage;

  /// Info dialog shown after a changed PDF was re-read.
  final String? noticeTitle;
  final String? noticeMessage;

  /// Bottom status/toast text (missing PDF, cancellation, busy).
  final String? toast;
  final bool toastIsError;

  bool get succeeded =>
      action == ExamFlowAction.started || action == ExamFlowAction.resumed;
}

/// Human text for an unexpected error, matching Python `App.show_error` style.
String appErrorText(Object error) {
  if (error is PdfLoadError) return error.message;
  if (error is DatabaseError) return error.message;
  if (error is ValueError) return error.message;
  return '${error.runtimeType}: $error';
}

class ExamFlowController {
  ExamFlowController({
    required this.db,
    required this.library,
    required this.sessions,
    this.settings,
    this.isFullscreen,
    this.toggleFullscreen,
    this.onSessionChanged,
  });

  final AppDatabase db;
  final LibraryService library;
  final SessionService sessions;
  final SettingsService? settings;
  final bool Function()? isFullscreen;
  final Future<void> Function({bool auto})? toggleFullscreen;
  final void Function(Session? session)? onSessionChanged;

  Session? _currentSession;
  int? _lastFinishedExamId;
  Session? _lastFinishedSession;

  /// The running/reviewed session handed off to the Exam screen (M6).
  Session? get currentSession => _currentSession;

  /// Id of the most recently finished exam (passed to Results in M7).
  int? get lastFinishedExamId => _lastFinishedExamId;

  /// Finalized session of the most recently finished exam (passed to Results in M7).
  Session? get lastFinishedSession => _lastFinishedSession;

  /// Records the finished session and its exam id (Python sets `App.session` before
  /// navigating to `results` with `exam_id`).
  void recordFinished(Session session, int examId) {
    _currentSession = session;
    _lastFinishedSession = session;
    _lastFinishedExamId = examId;
    onSessionChanged?.call(session);
  }

  /// Clears the active session (discard path, Python `self.session = None`).
  void clearCurrentSession() {
    _currentSession = null;
    onSessionChanged?.call(null);
  }

  /// Loads a library bank, reusing the cache and reporting PDF changes.
  ///
  /// Mirrors `App.open_bank`: cached banks return immediately; otherwise the file is hashed and
  /// parsed with [known] so matching size/mtime skip hashing, then `complete_open` reconciles
  /// question state and updates the library row.
  Future<BankOpenResult> openBank(
    int pdfId, {
    void Function(double fraction, String text)? onProgress,
  }) async {
    final cached = await library.cachedBank(pdfId);
    if (cached != null) return BankOpenResult(bank: cached);
    final row = await db.pdfDao.getPdf(pdfId);
    if (row == null) {
      throw const DatabaseError('This PDF is not in the library any more.');
    }
    final data = library.prepare(row.path, known: row, progress: onProgress);
    final opened = await library.completeOpen(pdfId, data);
    final report = describeReport(opened.report);
    return BankOpenResult(
      bank: opened.bank,
      noticeTitle: report.isEmpty ? null : '"${row.name}" has changed',
      noticeMessage: report.isEmpty ? null : report,
    );
  }

  /// Starts a new exam after running the unfinished-exam guard.
  ///
  /// The guard runs regardless of `autosave_sessions` and never overwrites a saved snapshot
  /// without an explicit choice:
  /// * Resume -> restore the saved exam and ignore the new config;
  /// * Discard -> clear the snapshot and start the new exam;
  /// * Cancel/Escape -> keep the snapshot and do not start.
  Future<ExamFlowResult> startFromSetup(
    QuestionBank bank,
    ExamConfig cfg, {
    required Future<UnfinishedExamChoice> Function() askGuard,
  }) async {
    final rawSnapshot = await db.snapshotDao.loadState();
    if (isSnapshotPresent(rawSnapshot)) {
      final choice = await askGuard();
      switch (choice) {
        case UnfinishedExamChoice.cancel:
          return const ExamFlowResult(action: ExamFlowAction.cancelled);
        case UnfinishedExamChoice.resume:
          return resumeInterrupted();
        case UnfinishedExamChoice.discard:
          await sessions.clearState();
      }
    }

    final markedRows = await db.qStateDao.listQ(
      pdfId: cfg.pdfId,
      where: 'q.marked=1',
    );
    final marked = [
      for (final row in markedRows)
        if (row.qnum != null) row.qnum!,
    ];
    final Session session;
    try {
      session = Session.create(bank, cfg, markedNumbers: marked);
    } on ValueError catch (e) {
      return ExamFlowResult(
        action: ExamFlowAction.failed,
        errorTitle: 'New exam',
        errorMessage: e.message,
      );
    }

    _currentSession = session;
    onSessionChanged?.call(session);
    if (settings?.autosaveSessions ?? true) {
      await sessions.saveState(session);
    }
    if ((settings?.fullscreenExams ?? false) &&
        !(isFullscreen?.call() ?? false)) {
      await toggleFullscreen?.call(auto: true);
    }
    return ExamFlowResult(action: ExamFlowAction.started, session: session);
  }

  /// Restores the saved unfinished exam (`App.resume_interrupted`).
  ///
  /// * no snapshot -> [ExamFlowAction.none];
  /// * snapshot's PDF removed -> clear snapshot + error toast;
  /// * bank cannot be read -> error dialog, snapshot kept;
  /// * invalid snapshot -> clear snapshot + `Resume exam` warning dialog;
  /// * otherwise sets [currentSession] and returns `resumed`.
  Future<ExamFlowResult> resumeInterrupted() async {
    final raw = await db.snapshotDao.loadState();
    if (!isSnapshotPresent(raw)) {
      return const ExamFlowResult(action: ExamFlowAction.none);
    }
    if (raw is! Map) {
      await sessions.clearState();
      return const ExamFlowResult(
        action: ExamFlowAction.failed,
        errorTitle: 'Resume exam',
        errorMessage:
            'The interrupted exam could not be restored:\n\n'
            'The saved exam data is not valid.',
      );
    }
    final state = raw.cast<String, Object?>();
    final pidValue = state['pdf_id'];
    final int? pdfId = pidValue is num
        ? pidValue.toInt()
        : (pidValue is String ? int.tryParse(pidValue) : null);
    final PdfRow? row = pdfId == null ? null : await db.pdfDao.getPdf(pdfId);
    if (row == null) {
      await sessions.clearState();
      return const ExamFlowResult(
        action: ExamFlowAction.failed,
        toast:
            'The interrupted exam belonged to a PDF that is no longer in the '
            'library.',
        toastIsError: true,
      );
    }

    final BankOpenResult opened;
    try {
      opened = await openBank(pdfId!);
    } catch (e) {
      return ExamFlowResult(
        action: ExamFlowAction.failed,
        errorTitle: 'Cannot open "${row.name}"',
        errorMessage: appErrorText(e),
      );
    }

    try {
      final session = Session.fromState(opened.bank, state);
      _currentSession = session;
      onSessionChanged?.call(session);
      return ExamFlowResult(
        action: ExamFlowAction.resumed,
        session: session,
        noticeTitle: opened.noticeTitle,
        noticeMessage: opened.noticeMessage,
      );
    } catch (e) {
      await sessions.clearState();
      return ExamFlowResult(
        action: ExamFlowAction.failed,
        errorTitle: 'Resume exam',
        errorMessage:
            'The interrupted exam could not be restored:\n\n${appErrorText(e)}',
      );
    }
  }
}
