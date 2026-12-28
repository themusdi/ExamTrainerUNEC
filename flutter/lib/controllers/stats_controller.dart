/// State and export for the Statistics screen (`ui/stats_screen.py`).
///
/// All numbers come from [StatsService], which mirrors `examstats.py`; the controller only
/// keeps the loaded blocks, the 7/30-day daily-chart selection and CSV export.
library;

import 'package:flutter/foundation.dart';

import '../services/export/csv_exporter.dart';
import '../services/stats_service.dart';

const Map<String, Object?> emptyStatsOverview = <String, Object?>{
  'exams': 0,
  'questions': 0,
  'answered': 0,
  'correct': 0,
  'wrong': 0,
  'unanswered': 0,
  'accuracy': null,
  'avg_score': null,
  'best': null,
  'time': 0.0,
};

class StatsController extends ChangeNotifier {
  StatsController({this.stats, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final StatsService? stats;
  final DateTime Function() _now;

  bool _loading = true;
  bool get loading => _loading;

  String? _error;
  String? get error => _error;

  Map<String, Object?> _overview = emptyStatsOverview;
  Map<String, Object?> get overview => _overview;

  Map<String, Object?> _last7 = emptyStatsOverview;
  Map<String, Object?> get last7 => _last7;

  Map<String, Object?> _last30 = emptyStatsOverview;
  Map<String, Object?> get last30 => _last30;

  List<Map<String, Object?>> _recent = const [];
  List<Map<String, Object?>> get recent => _recent;

  List<Map<String, Object?>> _perPdf = const [];
  List<Map<String, Object?>> get perPdf => _perPdf;

  List<Map<String, Object?>> _daily = const [];
  List<Map<String, Object?>> get daily => _daily;

  /// Selected range for the "Questions answered per day" chart. Python starts at 30.
  int _dailyDays = 30;
  int get dailyDays => _dailyDays;

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  int get examsCount => (_overview['exams'] as num?)?.toInt() ?? 0;

  bool get hasExams => examsCount > 0;

  /// Loads every block shown by the Python screen. The 7/30 summaries use the same
  /// `overview(days:)` query as Python; the daily chart always starts at 30 days.
  Future<void> load() async {
    _loading = true;
    _error = null;
    _notify();
    try {
      final service = stats;
      if (service == null) {
        _overview = emptyStatsOverview;
        _last7 = emptyStatsOverview;
        _last30 = emptyStatsOverview;
        _recent = const [];
        _perPdf = const [];
        _daily = const [];
      } else {
        _overview = await service.overview();
        _last7 = await service.overview(days: 7);
        _last30 = await service.overview(days: 30);
        _recent = await service.recentExams(limit: 20);
        _perPdf = await service.perPdf();
        _dailyDays = 30;
        _daily = await service.daily(days: 30);
      }
    } catch (e) {
      _error = e.toString();
    }
    _loading = false;
    _notify();
  }

  /// Changes the daily bar chart between 30 and 7 days (Python `draw_daily`).
  Future<void> setDailyDays(int days) async {
    if (days != 7 && days != 30) return;
    if (days == _dailyDays) return;
    _dailyDays = days;
    _error = null;
    try {
      final service = stats;
      _daily = service == null ? const [] : await service.daily(days: days);
    } catch (e) {
      _error = e.toString();
    }
    _notify();
  }

  /// Recomputes every block from the current database and writes the Python CSV format,
  /// like `StatsScreen.export_csv` calls `xs.overview`, `xs.per_pdf` and `xs.daily(30)` fresh.
  Future<void> exportCsv(String path) async {
    final service = stats;
    if (service == null) {
      throw StateError('No statistics database is available.');
    }
    await CsvExporter.exportStatsCsv(
      path,
      overall: await service.overview(),
      last7: await service.overview(days: 7),
      last30: await service.overview(days: 30),
      perPdf: await service.perPdf(),
      daily: await service.daily(days: 30),
      now: _now(),
    );
  }
}
