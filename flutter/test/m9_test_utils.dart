import 'm5_test_utils.dart';

/// Seeds a small, fixed history around 2026-12-24:
/// Alpha today (7/2/1, 70%), Old Physics removed 4 days ago (5/0/0, 100%),
/// Alpha 24 days ago (2/2/0, 50%).
Future<List<int>> seedM9Stats(M5Env env) async {
  final alpha = await env.seedPdf(name: 'Algebra');
  final ids = <int>[];
  ids.add(
    await env.seedExam(
      pdfId: alpha.id,
      pdfName: 'Algebra',
      finishedAt: '2026-12-24T10:00:00',
      n: 10,
      correct: 7,
      wrong: 2,
      unanswered: 1,
      score: 70,
      duration: 100,
    ),
  );
  ids.add(
    await env.seedExam(
      pdfId: null,
      pdfName: 'Old Physics (removed)',
      finishedAt: '2026-12-20T09:00:00',
      n: 5,
      correct: 5,
      wrong: 0,
      unanswered: 0,
      score: 100,
      duration: 60,
    ),
  );
  ids.add(
    await env.seedExam(
      pdfId: alpha.id,
      pdfName: 'Algebra',
      finishedAt: '2026-11-30T09:00:00',
      n: 4,
      correct: 2,
      wrong: 2,
      unanswered: 0,
      score: 50,
      duration: 50,
    ),
  );
  return ids;
}

Future<M5Env> createM9StatsEnv({String prefix = 'm9_stats_', String? theme}) =>
    M5Env.create(
      prefix: prefix,
      theme: theme,
      statsToday: () => DateTime(2026, 12, 24),
    );
