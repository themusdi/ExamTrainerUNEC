/// State for the Exam history screen (`ui/history_screen.py`).
library;

import 'package:flutter/foundation.dart';

import '../data/database.dart';
import '../data/models/db_models.dart';
import 'exam_flow_controller.dart' show appErrorText;

class HistoryController extends ChangeNotifier {
  HistoryController({required this.db});

  final AppDatabase db;

  bool _loading = true;
  bool get loading => _loading;

  String? _error;
  String? get error => _error;

  bool _hasAnyExams = false;
  bool get hasAnyExams => _hasAnyExams;

  List<PdfRow> _pdfs = const [];
  List<PdfRow> get pdfs => _pdfs;

  List<ExamRow> _exams = const [];
  List<ExamRow> get exams => _exams;

  int _pdfIndex = 0;
  int get pdfFilterIndex => _pdfIndex;

  int? _selectedId;
  int? get selectedId => _selectedId;

  bool _disposed = false;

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
    _notify();
    try {
      await _readAll();
    } catch (e) {
      _error = appErrorText(e);
    }
    _loading = false;
    _notify();
  }

  Future<void> _readAll() async {
    _pdfs = await db.pdfDao.listPdfs(includeRemoved: true);
    final any = await db.queryOne('SELECT 1 FROM exams LIMIT 1');
    _hasAnyExams = any != null;
    if (_hasAnyExams) {
      await _loadExams();
    } else {
      _exams = const [];
    }
  }

  Future<void> _loadExams() async {
    final idx = _pdfIndex;
    final pdfId = idx <= 0 || idx > _pdfs.length ? null : _pdfs[idx - 1].id;
    _exams = await db.examsDao.listExams(pdfId: pdfId);
    if (_selectedId != null && !_exams.any((e) => e.id == _selectedId)) {
      _selectedId = null;
    }
  }

  Future<void> setPdfFilter(int index) async {
    _pdfIndex = index.clamp(0, _pdfs.length);
    _selectedId = null;
    await _loadExams();
    _notify();
  }

  void selectExam(int? id) {
    _selectedId = id;
    _notify();
  }

  ExamRow? get selectedExam {
    final id = _selectedId;
    if (id == null) return null;
    for (final e in _exams) {
      if (e.id == id) return e;
    }
    return null;
  }

  Future<void> deleteSelected() async {
    final id = _selectedId;
    if (id == null) return;
    await db.examsDao.deleteExam(id);
    _selectedId = null;
    await _loadExams();
    _notify();
  }
}
