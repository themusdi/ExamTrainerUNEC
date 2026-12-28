import 'package:material_ui/material_ui.dart';

import '../controllers/exam_controller.dart';
import '../controllers/library_controller.dart';
import '../controllers/question_list_controller.dart';
import '../controllers/results_controller.dart';
import '../controllers/setup_controller.dart';
import '../ui/screens/bookmarks_screen.dart';
import '../ui/screens/exam_screen.dart';
import '../ui/screens/history_screen.dart';
import '../ui/screens/home_screen.dart';
import '../ui/screens/library_screen.dart';
import '../ui/screens/results_screen.dart';
import '../ui/screens/revision_screen.dart';
import '../ui/screens/settings_screen.dart';
import '../ui/screens/setup_screen.dart';
import '../ui/screens/stats_screen.dart';
import 'routes.dart';

/// Route table for the app. Unknown routes fall back to Home, as the Python app always
/// had a valid screen.
Route<dynamic> onGenerateAppRoute(RouteSettings settings) {
  final name = settings.name ?? AppRoutes.home;
  final setupArgs = SetupArgs.fromObject(settings.arguments);
  final examArgs = ExamArgs.fromObject(settings.arguments);
  final resultsArgs = ResultsArgs.fromObject(settings.arguments);
  final libraryArgs = LibraryArgs.fromObject(settings.arguments);
  final listArgs = QuestionListArgs.fromObject(settings.arguments);
  final Widget page = switch (name) {
    AppRoutes.home || '/' => const HomeScreen(),
    AppRoutes.setup => SetupScreen(
      pdfId: setupArgs.pdfId,
      mode: setupArgs.mode,
      preset: setupArgs.preset,
    ),
    AppRoutes.exam => ExamScreen(
      session: examArgs?.session,
      monotonic: examArgs?.monotonic,
    ),
    AppRoutes.results => ResultsScreen(args: resultsArgs),
    AppRoutes.revision => RevisionScreen(pdfId: listArgs.pdfId),
    AppRoutes.library => LibraryScreen(args: libraryArgs),
    AppRoutes.bookmarks => BookmarksScreen(pdfId: listArgs.pdfId),
    AppRoutes.history => const HistoryScreen(),
    AppRoutes.stats => const StatsScreen(),
    AppRoutes.settings => const SettingsScreen(),
    _ => const HomeScreen(),
  };
  return MaterialPageRoute<void>(
    builder: (_) => page,
    settings: RouteSettings(name: name == '/' ? AppRoutes.home : name),
  );
}
