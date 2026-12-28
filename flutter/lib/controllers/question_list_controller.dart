/// Shared state for Revision and Bookmarks & notes (`ui/revision_screen.py`).
///
/// Both screens show the flagged questions of one PDF (or all PDFs), union the selected
/// lists, and start a preset exam from the selected rows. The controller keeps the exact
/// query predicates and ordering of the Python `QuestionListScreen`.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/database.dart';
import '../data/models/db_models.dart';
import '../pdf/question_bank.dart';
import '../services/revision_service.dart';
import '../services/settings_service.dart';
import '../ui/strings.dart';
import 'exam_flow_controller.dart';
import 'setup_controller.dart';

enum QuestionListMode { revision, bookmarks }

extension QuestionListModeInfo on QuestionListMode {
  List<String> get sources => switch (this) {
    QuestionListMode.revision => const [
      'mistakes',
      'skipped',
      'marked',
      'difficult',
    ],
    QuestionListMode.bookmarks => const ['favorite', 'difficult', 'notes'],
  };

  List<String> get defaults => switch (this) {
    QuestionListMode.revision => const ['mistakes', 'skipped'],
    QuestionListMode.bookmarks => const ['favorite', 'difficult', 'notes'],
  };

  bool get revision => this == QuestionListMode.revision;
}

/// Optional route arguments (`pdf_id`). Both Revision and Bookmarks accept it.
class QuestionListArgs {
  const QuestionListArgs({this.pdfId});

  final int? pdfId;

  static QuestionListArgs fromObject(Object? raw) {
    if (raw is QuestionListArgs) return raw;
    if (raw is Map && raw['pdf_id'] is num) {
      return QuestionListArgs(pdfId: (raw['pdf_id']! as num).toInt());
    }
    return const QuestionListArgs();
  }
}

class QuestionListController extends ChangeNotifier {
  QuestionListController({
    required this.db,
    required this.flow,
    required this.mode,
    this.settings,
    this.pdfId,
    this.onNotice,
    this.onError,
  });

  final AppDatabase db;
  final ExamFlowController flow;
  final QuestionListMode mode;
  final SettingsService? settings;
  final int? pdfId;

  /// Shows the Python `"<name>" has changed` info dialog when an opened bank was re-read.
  final void Function(String title, String message)? onNotice;

  /// Shows `Cannot open "<name>"` when opening a bank fails.
  final void Function(String title, String message)? onError;

  bool _loading = true;
  bool get loading => _loading;

  String? _error;
  String? get error => _error;

  List<PdfRow> _pdfs = const [];
  List<PdfRow> get pdfs => _pdfs;

  Map<int, Map<String, int>> _countsByPdf = const {};
  int _pdfIndex = 0;
  int get pdfIndex => _pdfIndex;

  Map<String, bool> _checks = {};
  bool isChecked(String key) => _checks[key] ?? false;
  List<String> get sources => [
    for (final key in mode.sources)
      if (_checks[key] ?? false) key,
  ];

  bool _mostMissed = true;
  bool get mostMissed => _mostMissed;

  QuestionBank? _bank;
  QuestionBank? get bank => _bank;

  List<QStateRow> _rows = const [];
  List<QStateRow> get rows => _rows;

  final Set<String> _selectedKeys = {};
  Set<String> get selectedKeys => Set.unmodifiable(_selectedKeys);

  int _bankToken = 0;
  bool _disposed = false;

  bool get hasPdfs => _pdfs.isNotEmpty;
  PdfRow? get selectedPdf =>
      _pdfIndex <= 0 || _pdfIndex > _pdfs.length ? null : _pdfs[_pdfIndex - 1];

  static String rowKey(QStateRow r) => '${r.pdfId}:${r.qnum}';

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> init() async {
    _loading = true;
    _error = null;
    _checks = {
      for (final key in mode.sources) key: mode.defaults.contains(key),
    };
    _mostMissed = true;
    _notify();
    try {
      _pdfs = await db.pdfDao.listPdfs();
      if (_pdfs.isNotEmpty) {
        _countsByPdf = await RevisionService(db).countsByPdf();
        final want = pdfId ?? settings?.lastPdfId;
        final match = _pdfs.indexWhere((p) => p.id == want);
        _pdfIndex = match >= 0 ? match + 1 : 1;
        await _fillRows();
      }
    } catch (e) {
      _error = appErrorText(e);
    }
    _loading = false;
    _notify();
    final p = selectedPdf;
    if (p != null) unawaited(_openBank(p));
  }

  String pdfText(PdfRow p) {
    final counts = _countsByPdf[p.id];
    final n = counts == null
        ? 0
        : counts.values.fold<int>(0, (sum, value) => sum + value);
    return AppStrings.pdfFlagged(p.name, n);
  }

  Future<void> selectPdfIndex(int index) async {
    if (_pdfs.isEmpty) return;
    _pdfIndex = index.clamp(0, _pdfs.length);
    _bank = null;
    _bankToken++;
    _selectedKeys.clear();
    await _fillRows();
    _notify();
    final p = selectedPdf;
    if (p != null) unawaited(_openBank(p));
  }

  Future<void> _openBank(PdfRow p) async {
    final token = ++_bankToken;
    try {
      final opened = await flow.openBank(p.id);
      if (_disposed || token != _bankToken) return;
      if (selectedPdf?.id != p.id) return;
      _bank = opened.bank;
      _notify();
      if (opened.noticeMessage != null) {
        onNotice?.call(
          opened.noticeTitle ?? AppStrings.changedPdfTitle(p.name),
          opened.noticeMessage!,
        );
      }
    } catch (e) {
      if (_disposed || token != _bankToken) return;
      onError?.call(AppStrings.cannotOpenPdf(p.name), appErrorText(e));
    }
  }

  Future<void> _fillRows() async {
    final p = selectedPdf;
    final src = sources;
    List<QStateRow> out = const [];
    if (src.isNotEmpty) {
      final where = src.map((s) => revisionSources[s]!.where).join(' OR ');
      final order = mode.revision && _mostMissed
          ? 'q.times_wrong DESC, p.name COLLATE NOCASE, q.qnum'
          : 'p.name COLLATE NOCASE, q.qnum';
      out = await db.qStateDao.listQ(pdfId: p?.id, where: where, order: order);
    }
    _rows = out;
    final keys = {for (final r in out) rowKey(r)};
    _selectedKeys.removeWhere((k) => !keys.contains(k));
  }

  Future<void> toggleSource(String key) async {
    _checks[key] = !(_checks[key] ?? false);
    await _fillRows();
    _notify();
  }

  /// Re-queries the list (used after viewing/editing question state).
  Future<void> reload() async {
    await _fillRows();
    _notify();
  }

  Future<void> setMostMissed(bool value) async {
    _mostMissed = value;
    await _fillRows();
    _notify();
  }

  void toggleRow(QStateRow row) {
    final key = rowKey(row);
    if (!_selectedKeys.remove(key)) _selectedKeys.add(key);
    _notify();
  }

  List<QStateRow> get selectedRows => [
    for (final r in _rows)
      if (_selectedKeys.contains(rowKey(r))) r,
  ];

  QStateRow? get viewRow {
    final selected = selectedRows;
    if (selected.isNotEmpty) return selected.first;
    return _rows.isEmpty ? null : _rows.first;
  }

  String preview(QStateRow r) {
    final b = _bank;
    final num = r.qnum;
    if (b != null &&
        b.pdfId == r.pdfId &&
        num != null &&
        b.q.containsKey(num)) {
      return b.preview(num, limit: 70);
    }
    return AppStrings.selectPdfToSeeText;
  }

  /// Python flags column: ★ favourite, 🔥 difficult, ⚑ marked, ✘ mistakes, ? unanswered.
  static String flags(QStateRow r) {
    final buf = StringBuffer();
    if (r.favorite != 0) buf.write('★');
    if (r.difficult != 0) buf.write('🔥');
    if (r.marked != 0) buf.write('⚑');
    if (r.inMistakes != 0) buf.write('✘');
    if (r.inSkipped != 0) buf.write('?');
    return buf.toString();
  }

  static String notePreview(QStateRow r) {
    final oneLine = (r.note).replaceAll('\n', ' ');
    final points = oneLine.runes.toList();
    if (points.length <= 60) return oneLine;
    return String.fromCharCodes(points.take(60));
  }

  /// Removes the active mistake / unanswered flags. Statistics stay.
  Future<void> clearMistakes(List<QStateRow> rows) async {
    for (final r in rows) {
      final qnum = r.qnum;
      if (qnum == null) continue;
      await db.qStateDao.setQField(r.pdfId, r.fp, qnum, 'in_mistakes', 0);
      await db.qStateDao.setQField(r.pdfId, r.fp, qnum, 'in_skipped', 0);
    }
    await _fillRows();
    _notify();
  }

  /// Removes favourite and difficult flags. Notes are kept.
  Future<void> unbookmark(List<QStateRow> rows) async {
    for (final r in rows) {
      final qnum = r.qnum;
      if (qnum == null) continue;
      await db.qStateDao.setQField(r.pdfId, r.fp, qnum, 'favorite', 0);
      await db.qStateDao.setQField(r.pdfId, r.fp, qnum, 'difficult', 0);
    }
    await _fillRows();
    _notify();
  }

  /// Builds the Setup preset from the selected rows (or every listed row).
  SetupPreset preset() {
    final selected = selectedRows;
    final sourceRows = selected.isNotEmpty ? selected : _rows;
    final nums = [
      for (final r in sourceRows)
        if (r.qnum != null) r.qnum!,
    ];
    final src = sources;
    final names = src.map((s) => revisionSources[s]!.label).join(', ');
    final label =
        names + (selected.isNotEmpty ? AppStrings.selectedRowsSuffix : '');
    return SetupPreset(
      pool: nums,
      source: src.length == 1 ? src.first : 'revision',
      sourceLabel: label,
      revision: mode.revision,
    );
  }
}
