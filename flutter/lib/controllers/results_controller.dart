/// Results / Review state and actions (`ui/results_screen.py::ResultsScreen`).
///
/// The session itself (ids, answers, flags, scoring) comes from [Session]; this controller adds
/// the screen data derived from the database: PDF name, stored summary (for history review),
/// question state (favourite / difficult / note), filter counts, clipboard texts, retry config
/// and the PDF report export. It has no UI imports so the behaviour can be unit-tested.
library;

import 'package:flutter/foundation.dart';

import '../core/formatters.dart';
import '../data/database.dart';
import '../data/models/db_models.dart';
import '../data/models/exam_models.dart';
import '../pdf/question_bank.dart';
import '../services/export/clipboard_text.dart';
import '../services/export/report_pdf_exporter.dart';
import 'exam_flow_controller.dart';

/// The four "Show:" filters of the results list (`v_filter` in Python).
enum ResultsFilter { all, wrong, skipped, marked }

extension ResultsFilterInfo on ResultsFilter {
  /// Value stored in the Python `v_filter` variable (`all`, `wrong`, `skipped`, `marked`).
  String get value => switch (this) {
    ResultsFilter.all => 'all',
    ResultsFilter.wrong => 'wrong',
    ResultsFilter.skipped => 'skipped',
    ResultsFilter.marked => 'marked',
  };

  /// PDF report selection: unanswered maps to the report's wrong selection.
  String get exportWhich => switch (this) {
    ResultsFilter.all => 'all',
    ResultsFilter.wrong => 'wrong',
    ResultsFilter.skipped => 'wrong',
    ResultsFilter.marked => 'marked',
  };
}

/// Route arguments for the Results screen (finished exam or history review).
class ResultsArgs {
  const ResultsArgs({
    this.session,
    this.examId,
    this.summary,
    this.review = false,
  });

  final Session? session;
  final int? examId;

  /// Stored summary from the exam record when reviewing history (`kw['summary']`).
  final Map<String, Object?>? summary;
  final bool review;

  static ResultsArgs? fromObject(Object? raw) {
    if (raw == null) return null;
    if (raw is ResultsArgs) return raw;
    if (raw is Session) return ResultsArgs(session: raw);
    if (raw is Map) {
      final session = raw['session'];
      final examId = raw['exam_id'] ?? raw['examId'];
      final summary = raw['summary'];
      return ResultsArgs(
        session: session is Session ? session : null,
        examId: examId is num
            ? examId.toInt()
            : (examId is String ? int.tryParse(examId) : null),
        summary: summary is Map ? summary.cast<String, Object?>() : null,
        review: raw['review'] == true,
      );
    }
    return null;
  }
}

/// UI-neutral block of a loaded result question (text or cropped picture).
sealed class ResultsBlock {
  const ResultsBlock();
}

final class ResultsTextBlock extends ResultsBlock {
  const ResultsTextBlock(this.text);

  final String text;
}

final class ResultsImageBlock extends ResultsBlock {
  const ResultsImageBlock({
    required this.width,
    required this.height,
    required this.rgba,
  });

  final int width;
  final int height;
  final Uint8List rgba;
}

class ResultsOptionView {
  const ResultsOptionView({required this.correct, required this.blocks});

  final bool correct;
  final List<ResultsBlock> blocks;
}

class ResultsQuestionView {
  const ResultsQuestionView({
    required this.num,
    required this.stem,
    required this.options,
  });

  final int num;
  final List<ResultsBlock> stem;
  final List<ResultsOptionView> options;
}

int _asInt(Object? value, int fallback) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString()) ?? fallback;
}

double _asDouble(Object? value, double fallback) {
  if (value == null) return fallback;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? fallback;
}

/// Converts one exam session into Results screen state, matching `ResultsScreen` in Python.
class ResultsController extends ChangeNotifier {
  ResultsController({
    required this.session,
    required this.db,
    required this.flow,
    this.examId,
    Map<String, Object?>? summary,
    this.review = false,
  }) : _givenSummary = summary == null
           ? null
           : Map<String, Object?>.of(summary),
       pdfName = session.bank.name;

  final Session session;
  final AppDatabase db;
  final ExamFlowController flow;
  final int? examId;
  final bool review;
  final Map<String, Object?>? _givenSummary;

  bool _loaded = false;
  bool _disposed = false;
  String pdfName = '';
  ResultsFilter filter = ResultsFilter.all;
  String info = '';
  Map<String, QStateRow> _qstates = {};

  bool get loaded => _loaded;

  /// Summary shown in the header/tiles: stored record summary when given, otherwise the
  /// live session summary (`self.kw.get('summary') or s.summary()`).
  Map<String, Object?> get summary =>
      (_givenSummary != null && _givenSummary.isNotEmpty)
      ? _givenSummary
      : session.summary().toMap();

  int get n => _asInt(summary['n'], session.ids.length);
  int get correct => _asInt(summary['correct'], session.score());
  int get wrong => _asInt(summary['wrong'], session.wrong());
  int get unanswered => _asInt(summary['unanswered'], session.unanswered());
  double get percent => _asDouble(summary['percent'], session.percent());
  double get duration => _asDouble(summary['duration'], session.elapsed());
  int get missing => session.missing;

  /// Ring text uses Python `:.0f` rounding.
  String get ringText => '${pyFixed(percent, 0)}%';

  /// Loads the PDF name and question state rows from the database.
  Future<void> load() async {
    final pdfId = session.config.pdfId;
    var name = session.bank.name;
    var rows = <String, QStateRow>{};
    if (pdfId != null) {
      try {
        final row = await db.pdfDao.getPdf(pdfId);
        if (row != null) name = row.name;
      } catch (_) {
        // A missing library row falls back to the bank name, like Python `or {'name': ...}`.
      }
      try {
        final raw = await db.query('SELECT * FROM qstate WHERE pdf_id=?', [
          pdfId,
        ]);
        rows = {
          for (final r in raw)
            if (r['fp'] != null) r['fp']! as String: QStateRow.fromMap(r),
        };
      } catch (_) {
        // Question state is optional metadata; the list still renders without it.
      }
    }
    if (_disposed) return;
    pdfName = name;
    _qstates = rows;
    _loaded = true;
    notifyListeners();
  }

  Future<void> _reloadQStates() async {
    final pdfId = session.config.pdfId;
    if (pdfId == null) return;
    final raw = await db.query('SELECT * FROM qstate WHERE pdf_id=?', [pdfId]);
    _qstates = {
      for (final r in raw)
        if (r['fp'] != null) r['fp']! as String: QStateRow.fromMap(r),
    };
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  // ---------------------------------------------------------------- filters / counts
  int get totalCount => session.ids.length;

  int get wrongFilterCount {
    var count = 0;
    for (var i = 0; i < session.ids.length; i++) {
      if (session.status(i) == 'wrong') count++;
    }
    return count;
  }

  int get skippedCount => session.unanswered();
  int get markedCount => session.flags.length;

  int countFor(ResultsFilter f) => switch (f) {
    ResultsFilter.all => totalCount,
    ResultsFilter.wrong => wrongFilterCount,
    ResultsFilter.skipped => skippedCount,
    ResultsFilter.marked => markedCount,
  };

  /// Indices shown for the active filter (Python `_selected`).
  List<int> get visibleIndices {
    final out = <int>[];
    for (var i = 0; i < session.ids.length; i++) {
      final st = session.status(i);
      switch (filter) {
        case ResultsFilter.all:
          break;
        case ResultsFilter.wrong:
          if (st != 'wrong') continue;
        case ResultsFilter.skipped:
          if (st != 'skipped') continue;
        case ResultsFilter.marked:
          if (!session.flags.contains(i)) continue;
      }
      out.add(i);
    }
    return out;
  }

  void setFilter(ResultsFilter value) {
    if (filter == value) return;
    filter = value;
    notifyListeners();
  }

  void setInfo(String text) {
    if (info == text) return;
    info = text;
    notifyListeners();
  }

  // ---------------------------------------------------------------- question view
  int questionNum(int i) => session.ids[i];

  ResultsQuestionView questionView(int i) {
    final num = session.ids[i];
    final loaded = session.bank.load(num);
    return ResultsQuestionView(
      num: num,
      stem: _convertBlocks(loaded.stem),
      options: [
        for (final option in loaded.opts)
          ResultsOptionView(
            correct: option.correct,
            blocks: _convertBlocks(option.blocks),
          ),
      ],
    );
  }

  static List<ResultsBlock> _convertBlocks(List<BankBlock> blocks) => [
    for (final block in blocks)
      switch (block) {
        BankTextBlock(:final text) => ResultsTextBlock(text),
        BankImageBlock(:final image) => ResultsImageBlock(
          width: image.width,
          height: image.height,
          rgba: image.rgba,
        ),
      },
  ];

  // ---------------------------------------------------------------- question state
  QStateRow? qstateFor(int i) {
    final pdfId = session.config.pdfId;
    if (pdfId == null) return null;
    final num = session.ids[i];
    if (!session.bank.q.containsKey(num)) return null;
    return _qstates[session.bank.fp(num)];
  }

  bool isFavorite(int i) => (qstateFor(i)?.favorite ?? 0) != 0;
  bool isDifficult(int i) => (qstateFor(i)?.difficult ?? 0) != 0;
  String noteFor(int i) => qstateFor(i)?.note ?? '';

  /// Toggles `favorite` or `difficult` for question position [i] and stores it in `qstate`.
  Future<bool> toggleField(int i, String field) async {
    if (field != 'favorite' && field != 'difficult') return false;
    final pdfId = session.config.pdfId;
    if (pdfId == null || i < 0 || i >= session.ids.length) return false;
    final num = session.ids[i];
    final fp = session.bank.fp(num);
    final row = await db.qStateDao.getQ(pdfId, fp);
    final current = field == 'favorite'
        ? (row?.favorite ?? 0)
        : (row?.difficult ?? 0);
    await db.qStateDao.setQField(pdfId, fp, num, field, current == 0);
    await _reloadQStates();
    if (!_disposed) notifyListeners();
    return true;
  }

  /// Saves a note for position [i]. A null value means the dialog was cancelled; an empty
  /// string deletes the note.
  Future<bool> setNote(int i, String? value) async {
    if (value == null) return false;
    final pdfId = session.config.pdfId;
    if (pdfId == null || i < 0 || i >= session.ids.length) return false;
    final num = session.ids[i];
    final fp = session.bank.fp(num);
    await db.qStateDao.setQField(pdfId, fp, num, 'note', value);
    await _reloadQStates();
    if (!_disposed) notifyListeners();
    return true;
  }

  // ---------------------------------------------------------------- clipboard / retry
  /// True when there is at least one wrong or unanswered question (Python `bad`).
  bool get canRetry => session.wrongIds().isNotEmpty;

  String get wrongNumbersText => numbersText(session.wrongIds());

  String get summaryText => resultsText(session, pdfName);

  /// Starts a revision exam with the wrong/unanswered questions (`App.retry_session`).
  ///
  /// Runs the same snapshot guard as a new exam through [ExamFlowController.startFromSetup].
  Future<ExamFlowResult> retry({
    required Future<UnfinishedExamChoice> Function() askGuard,
  }) {
    return flow.startFromSetup(
      session.bank,
      retryConfig(session),
      askGuard: askGuard,
    );
  }

  // ---------------------------------------------------------------- PDF export
  /// Notes for the PDF report: non-stale qstate notes of this PDF, keyed by question number.
  Future<Map<int, String>> loadNotesForExport() async {
    final pdfId = session.config.pdfId;
    if (pdfId == null) return const {};
    final rows = await db.query(
      "SELECT qnum, note FROM qstate WHERE pdf_id=? AND stale=0 AND note<>''",
      [pdfId],
    );
    final out = <int, String>{};
    for (final r in rows) {
      final qnum = (r['qnum'] as num?)?.toInt();
      if (qnum == null) continue;
      out[qnum] = r['note']?.toString() ?? '';
    }
    return out;
  }

  /// Writes the PDF report for [whichFilter] and returns the page count.
  Future<int> exportReport(
    String path,
    ResultsFilter whichFilter, {
    void Function(double fraction, String text)? progress,
  }) async {
    final notes = await loadNotesForExport();
    final meta = <String, Object?>{
      'pdf_name': pdfName,
      'finished': session.startedAt,
      'summary': Map<String, Object?>.of(summary),
    };
    return ReportPdfExporter.exportResultsPdf(
      path,
      session,
      meta,
      which: whichFilter.exportWhich,
      notes: notes,
      progress: progress,
    );
  }
}
