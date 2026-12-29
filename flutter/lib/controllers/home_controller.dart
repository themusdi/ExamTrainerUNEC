/// Data for the Home screen (`ui/dashboard.py`).
///
/// Reads the library, exam history, statistics, revision counts and snapshot summary. The screen
/// stays a pure view over [HomeData]; tests can exercise the controller with a temporary DB.
library;

import 'package:flutter/foundation.dart';

import '../data/database.dart';
import '../data/models/db_models.dart';
import '../services/revision_service.dart';
import '../services/stats_service.dart';
import 'exam_flow_controller.dart' show isSnapshotPresent;

/// Summary of a saved snapshot for the unfinished-exam banner.
class UnfinishedSummary {
  const UnfinishedSummary({
    required this.mode,
    required this.answered,
    required this.total,
  });

  final String mode;
  final int answered;
  final int total;
}

/// A completed snapshot of everything Home renders.
class HomeData {
  const HomeData({
    required this.firstTime,
    required this.pdfs,
    required this.snapshot,
    required this.unfinished,
    required this.overview,
    required this.mistakes,
    required this.skipped,
    required this.recent,
    required this.lastExam,
  });

  final bool firstTime;
  final List<PdfRow> pdfs;
  final Map<String, Object?>? snapshot;
  final UnfinishedSummary? unfinished;
  final Map<String, Object?> overview;
  final int mistakes;
  final int skipped;
  final List<PdfRow> recent;
  final ExamRow? lastExam;

  int get exams => (overview['exams'] as num?)?.toInt() ?? 0;
  double? get accuracy => (overview['accuracy'] as num?)?.toDouble();
  num get time => (overview['time'] as num?) ?? 0;
}

UnfinishedSummary? unfinishedSummaryFromSnapshot(Object? raw) {
  if (!isSnapshotPresent(raw) || raw is! Map) return null;
  final configRaw = raw['config'];
  var mode = 'standard';
  if (configRaw is Map && configRaw['mode'] != null) {
    mode = configRaw['mode'].toString();
  }
  final idsRaw = raw['ids'];
  final total = idsRaw is List ? idsRaw.length : 0;
  final ansRaw = raw['ans'];
  var answered = 0;
  if (ansRaw is List) {
    for (final value in ansRaw) {
      if (value != null) answered++;
    }
  }
  return UnfinishedSummary(mode: mode, answered: answered, total: total);
}

class HomeController extends ChangeNotifier {
  HomeController({this.db, this.stats, this.revision});

  final AppDatabase? db;
  final StatsService? stats;
  final RevisionService? revision;

  bool _loading = true;
  bool get loading => _loading;

  String? _error;
  String? get error => _error;

  HomeData? _data;
  HomeData? get data => _data;

  /// Loads (or reloads) every section. When no database is attached, returns the first-time
  /// empty state so the shell remains usable in offline/test setups.
  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _data = await _read();
    } catch (e) {
      _error = e.toString();
    }
    _loading = false;
    notifyListeners();
  }

  Future<HomeData> _read() async {
    final database = db;
    if (database == null) {
      return const HomeData(
        firstTime: true,
        pdfs: [],
        snapshot: null,
        unfinished: null,
        overview: {},
        mistakes: 0,
        skipped: 0,
        recent: [],
        lastExam: null,
      );
    }
    final pdfs = await database.pdfDao.listPdfs();
    final lastExams = await database.examsDao.listExams(limit: 1);
    final firstTime = lastExams.isEmpty;
    final rawSnapshot = await database.snapshotDao.loadState();
    final unfinished = unfinishedSummaryFromSnapshot(rawSnapshot);
    final snapshot = rawSnapshot is Map
        ? rawSnapshot.cast<String, Object?>()
        : null;

    if (pdfs.isEmpty) {
      return HomeData(
        firstTime: firstTime,
        pdfs: pdfs,
        snapshot: snapshot,
        unfinished: unfinished,
        overview: const {},
        mistakes: 0,
        skipped: 0,
        recent: const [],
        lastExam: null,
      );
    }

    final statsService = stats ?? StatsService(database);
    final revisionService = revision ?? RevisionService(database);
    final overview = await statsService.overview();
    final counts = await revisionService.counts();
    var recent = await database.pdfDao.recentPdfs(limit: 5);
    if (recent.isEmpty) recent = pdfs.take(5).toList();
    final lastExam = lastExams.isEmpty ? null : lastExams.first;
    return HomeData(
      firstTime: firstTime,
      pdfs: pdfs,
      snapshot: snapshot,
      unfinished: unfinished,
      overview: overview,
      mistakes: counts['mistakes'] ?? 0,
      skipped: counts['skipped'] ?? 0,
      recent: recent,
      lastExam: lastExam,
    );
  }
}
