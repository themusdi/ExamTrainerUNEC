/// Centralised UI strings for the Flutter app.
///
/// The Python application is English-only. Keeping the texts in one file makes a future
/// localisation layer possible without changing behaviour (FLUTTER_MIGRATION_PLAN.md 1.5).
library;

class AppStrings {
  const AppStrings._();

  // Shell / header.
  static const String appName = 'Exam Trainer';
  static const String home = 'Home';
  static const String newExam = 'New exam';
  static const String revision = 'Revision';
  static const String library = 'PDF Library';
  static const String libraryShort = 'Library';
  static const String bookmarks = 'Bookmarks';
  static const String history = 'History';
  static const String statistics = 'Statistics';
  static const String settings = 'Settings';
  static const String more = 'More';
  static const String moreTooltip = 'More pages';
  static const String helpShort = 'How to use';
  static const String helpMenuLabel = 'How to use F1';
  static const String helpDesktopLabel = 'How to use   F1';
  static const String helpTooltip = 'How to use (F1)';
  static const String themeShort = 'Dark / Light';
  static const String themeMenuLabel = 'Dark / Light F2';
  static const String themeDesktopLabel = 'Dark / Light   F2';
  static const String themeTooltip = 'Dark / Light (F2)';
  static const String fullscreenShort = 'Fullscreen';
  static const String fullscreenMenuLabel = 'Fullscreen F11';
  static const String fullscreenDesktopLabel = 'Fullscreen   F11';
  static const String fullscreenTooltip = 'Fullscreen (F11)';
  static const String close = 'Close';
  static const String cancel = 'Cancel';
  static const String save = 'Save';
  static const String deleteNote = 'Delete note';
  static const String ok = 'OK';

  // Common dialog labels.
  static const String helpTitle = 'How to use Exam Trainer';
  static const String gettingStarted = 'Getting started';
  static const String keyboardAndMouse = 'Keyboard & mouse';
  static const String tips = 'Tips';
  static const String cancelled = 'Cancelled.';
  static const String busyMessage =
      'Please wait until the current task has finished.';

  // Task strip.
  static const String taskProgress = 'Background task progress';

  // Dialogs matching the Python titles.
  static const String unfinishedExamTitle = 'Unfinished exam';
  static const String unfinishedExamMessage =
      'You have an unfinished exam saved.\n\n'
      'Yes = resume the saved exam.\n'
      'No = discard it and start the new exam.\n'
      'Cancel = keep the saved exam and do not start a new one.';
  static const String resume = 'Resume';
  static const String discard = 'Discard';

  static const String leaveExamTitle = 'Leave the exam?';
  static const String leaveExamMessage =
      'Yes = pause: you can resume this exam later from the Home page.\n'
      'No = discard the exam.\n'
      'Cancel = stay in the exam.';
  static const String pauseExam = 'Pause exam';
  static const String discardExam = 'Discard exam';
  static const String stay = 'Stay';

  static const String finishExamTitle = 'Finish exam';
  static String finishUnansweredMessage(int left) =>
      '$left question(s) are unanswered.\nFinish anyway?';
  static const String finishExam = 'Finish exam';

  static const String categoriesTitle = 'Categories';
  static const String newCategoryTitle = 'New category';
  static const String newCategoryPrompt = 'Category name:';
  static const String renameCategoryTitle = 'Rename category';
  static const String renameCategoryPrompt = 'New name:';
  static const String categoryErrorTitle = 'Category';
  static const String deleteCategoryTitle = 'Delete category';
  static const String deleteCategoryMessage =
      'Delete this category? Its PDFs are kept and become uncategorised.';
  static const String newCategoryEllipsis = 'New…';
  static const String renameCategoryEllipsis = 'Rename…';
  static const String deleteLabel = 'Delete';

  static const String renamePdfTitle = 'Rename PDF';
  static const String renamePdfPrompt = 'Name shown in the library:';
  static const String renamePdfEmptyError = 'The name cannot be empty.';

  static const String notePrompt =
      'Your note for this question (saved on this computer):';
  static String noteTitle(int num) => 'Note for question #$num';

  static const String favourite = 'Favourite';
  static const String difficult = 'Difficult';
  static const String addNote = 'Add note';
  static const String editNote = 'Edit note';
  static String questionTitle(int num) => 'Question #$num';
  static String questionHeader(int num) => '#$num';

  static const String overviewTitle = 'Overview';
  static const String legendAnswered = 'answered';
  static const String legendMarked = 'marked';
  static const String legendOpen = 'open';

  static const String searchHint = 'Search…';
  static const String clearSearch = 'Clear search';
  static const String noDataYet = 'No data yet';

  static const String questionNotFound =
      'This question was not found in the PDF.';

  // Home (ui/dashboard.py).
  static const String welcomeFirstTime = 'Welcome to Exam Trainer';
  static const String welcomeBack = 'Welcome back';
  static const String homeSubtitle =
      'Practise multiple-choice exams from your own PDF files.';
  static const String unfinishedBannerTitle = 'You have an unfinished exam';
  static String unfinishedBannerSummary(String mode, int answered, int total) =>
      '$mode mode - $answered of $total answered.';
  static const String discardExamTitle = 'Discard exam';
  static const String discardExamMessage =
      'Discard the unfinished exam? Its answers will be lost.';
  static const String emptyLibraryTitle = 'Your library is empty';
  static const String emptyLibraryMessage =
      'Add a PDF with exam questions to get started. Questions start with a '
      'number ("12. text") and each variant with • (wrong) or √ (correct).';
  static const String addFirstPdf = 'Add your first PDF';
  static const String examsCompleted = 'Exams completed';
  static const String overallAccuracy = 'Overall accuracy';
  static const String activeMistakes = 'Active mistakes';
  static const String studyTime = 'Study time';
  static const String quickActions = 'Quick actions';
  static String reviseMistakes(int count) => 'Revise mistakes ($count)';
  static const String recentPdfs = 'Recent PDFs';
  static const String lastExam = 'Last exam';
  static String recentPdfMeta(int questions, String? category) =>
      '$questions questions${category != null ? '  ·  $category' : ''}';
  static const String start = 'Start';
  static String lastExamSummary({
    required String pdfName,
    required String mode,
    required int correct,
    required int total,
    required String score,
    required String finishedAt,
  }) =>
      '$pdfName  ·  $mode  ·  $correct/$total correct ($score%)  ·  '
      '$finishedAt';

  // New exam / Setup (ui/setup_screen.py).
  static const String setupTitle = 'New exam';
  static const String setupSubtitle =
      'Choose a PDF, pick a mode and configure it.';
  static const String noPdfTitle = 'No PDF in the library yet';
  static const String noPdfMessage =
      'Add a PDF first - then you can start an exam.';
  static const String browseForPdf = 'Browse for a PDF…';
  static const String browse = 'Browse…';
  static const String stepPdf = 'PDF';
  static const String stepMode = 'Mode';
  static const String readingPdf = 'Reading the PDF…';
  static String questionsFound(int count, int first, int last) =>
      '✔  $count questions  (#$first – #$last)';
  static const String questionPool = 'Question pool';
  static const String selectedQuestions = 'Selected questions';
  static const String whichQuestions = 'Which questions?';
  static const String examples = 'Examples:';
  static const String emptyRangeHint = '(empty = all)';
  static String poolCount(int count) =>
      'Pool: $count question${count == 1 ? '' : 's'}';
  static String poolBadTokens(List<String> bad) {
    final shown = bad.take(8).join(', ');
    return '      (not understood / not in file: $shown${bad.length > 8 ? '…' : ''})';
  }

  static String configureMode(String label) => 'Configure: $label mode';
  static const String waitingPdf = 'Waiting for the PDF…';
  static const String pdfOpenFailed = 'Could not open the PDF.';
  static const String numberOfQuestions = 'Number of questions';
  static const String maximumQuestions = 'Maximum questions';
  static const String timeLimitMinutes = 'Time limit (minutes)';
  static const String lives = 'Lives';
  static const String useAll = 'All';
  static const String shuffleVariants =
      'Shuffle the variants (A–E) of each question';
  static const String startExam = 'Start exam';
  static const String pressEnter = 'or press Enter';
  static const String sequentialNote =
      'The first N questions of the pool are used, in their original order.';
  static const String endlessNote =
      'No question limit - press Finish whenever you want to stop.';
  static const String survivalNote =
      'The session ends when you have used up all lives.';
  static const String timedNote =
      'The exam ends automatically when the time is over.';
  static const String emptyPoolWarning =
      'The question pool is empty - check the question numbers.';
  static const String invalidCountWarning =
      'Please type a whole number (1 or more) for the number of questions.';
  static const String invalidMinutesWarning =
      'Please type the time limit in minutes (a number above 0).';
  static const String invalidLivesWarning =
      'Lives must be a whole number between 1 and 10.';
  static String poolTooSmallInfo(int count) =>
      'Only $count questions in the pool - using all of them.';
  static const String importTitle = 'Import';
  static const String importFinishedTitle = 'Import finished';
  static const String resumeExamTitle = 'Resume exam';
  static String resumeRestoreFailed(String message) =>
      'The interrupted exam could not be restored:\n\n$message';
  static const String interruptedPdfMissing =
      'The interrupted exam belonged to a PDF that is no longer in the '
      'library.';
  static const String invalidSnapshotMessage =
      'The saved exam data is not valid.';
  static const String pdfLibraryTitle = 'PDF Library';
  static const String pdfNotInLibrary =
      'This PDF is not in the library any more.';
  static String cannotOpenPdf(String name) => 'Cannot open "$name"';
  static String changedPdfTitle(String name) => '"$name" has changed';
  static const String somethingWentWrong = 'Something went wrong';
  static const String dataUnavailableMessage = 'The data could not be opened.';

  // Exam (ui/exam_screen.py).
  static String examQuestionCounter(int index, int? total) =>
      total == null ? 'Question $index' : 'Question $index / $total';
  static String examAnsweredCounter(int done, int? total) =>
      total == null ? '$done answered' : '$done / $total answered';
  static const String examMarked = 'marked';
  static const String examPrevious = 'Previous';
  static const String examNext = 'Next';
  static const String examFinish = 'Finish';
  static String examMarkAction(bool flagged) => flagged ? 'Unmark' : 'Mark (M)';
  static String examFavouriteAction(bool active) =>
      active ? 'Favourite ✓' : 'Favourite (S)';
  static String examDifficultAction(bool active) =>
      active ? 'Difficult ✓' : 'Difficult (X)';
  static String examNoteAction(bool active) => active ? 'Note ✓' : 'Note (N)';
  static const String examOverviewAction = 'Overview (O)';
  static const String examExit = 'Exit';
  static const String examMoreActions = 'More exam actions';
  static String examLivesSemantics(int filled, int total) =>
      '$filled of $total ${total == 1 ? 'life' : 'lives'} left';
  static const String gameOverMessage =
      'Game over - that was your last life. Press Finish to see the result.';
  static const String timeUpTitle = 'Time is up';
  static const String timeUpMessage =
      'The time limit has been reached. The exam will be finished now.';
  static const String noRunningExam = 'No exam is running.';
  static const String backToHome = 'Go to Home';
  static const String examPicture = 'Question picture';

  // Results / review (ui/results_screen.py).
  static const String resultsTitle = 'Results';
  static String resultsCorrectTitle(int correct, int n) =>
      '$correct / $n correct';
  static String resultsSubtitle(
    String pdfName,
    String modeLabel, {
    required bool review,
  }) => '$pdfName  ·  $modeLabel mode${review ? '  ·  review' : ''}';
  static const String resultsCorrect = 'Correct';
  static const String resultsWrong = 'Wrong';
  static const String resultsUnanswered = 'Unanswered';
  static const String resultsTime = 'Time';
  static String resultsMissingWarning(int count) =>
      '$count question(s) of this exam no longer exist in the PDF and are not '
      'shown.';
  static const String resultsBackToHistory = '← History';
  static const String resultsRetry = 'Retry wrong / unanswered';
  static const String resultsCopyNumbers = 'Copy numbers';
  static const String resultsCopySummary = 'Copy summary';
  static const String resultsExportPdf = 'Export PDF…';
  static const String resultsCopiedNumbersInfo =
      'Copied - paste it into "Which questions?" when starting an exam';
  static const String resultsCopiedSummaryInfo =
      'Result copied to the clipboard';
  static const String resultsPdfSavedInfo = 'PDF saved';
  static String resultsSavedToast(String fileName, int pages) =>
      'Saved $fileName ($pages pages)';
  static const String resultsShow = 'Show:';
  static const String resultsFilterAll = 'All';
  static const String resultsFilterWrong = 'Wrong';
  static const String resultsFilterUnanswered = 'Unanswered';
  static const String resultsFilterMarked = 'Marked ⚑';
  static String resultsFilterLabel(String label, int count) =>
      '$label ($count)';
  static const String resultsNothingToShow = 'Nothing to show here.';
  static const String resultsVerdictCorrect = '✔ correct';
  static const String resultsVerdictWrong = '✘ wrong';
  static const String resultsVerdictSkipped = '– unanswered';
  static String resultsVerdict(String status) => switch (status) {
    'correct' => resultsVerdictCorrect,
    'wrong' => resultsVerdictWrong,
    _ => resultsVerdictSkipped,
  };
  static String resultsHeader({
    required int index,
    required int num,
    required String status,
    required bool marked,
  }) =>
      '${index + 1}.   (#$num)   ${resultsVerdict(status)}'
      '${marked ? '   ⚑ marked' : ''}';
  static const String resultsFavourite = 'Favourite';
  static const String resultsFavouriteActive = 'Favourite ✓';
  static const String resultsHard = 'Hard';
  static const String resultsHardActive = 'Hard ✓';
  static const String resultsNoteTool = 'Note';
  static const String resultsExportTitle = 'Export results as PDF';
  static const String resultsExportPdfType = 'PDF';
  static const String resultsTaskCreatingPdf = 'Creating the PDF report…';
  static const String resultsNoResults = 'No exam results to show.';
  static String resultsScoreSemantics(String ringText) => 'Score $ringText';
  static const String resultsHistoryLabel = 'History';
  static const String resultsNewExam = 'New exam';

  // PDF Library (ui/library_screen.py).
  static const String librarySubtitle =
      'Your question files. Removing a PDF here never deletes the file itself.';
  static const String addPdfs = '＋  Add PDF(s)…';
  static const String categoriesEllipsis = 'Categories…';
  static const String allCategories = 'All categories';
  static const String uncategorised = 'Uncategorised';
  static const String librarySearchLabel = 'Search:';
  static const String nothingMatchesTitle = 'Nothing matches';
  static const String nothingMatchesMessage =
      'Try another category or search text.';
  static const String libraryEmptyMessage =
      'Add one or more PDF files with exam questions.';
  static const String recentlyOpened = 'Recently opened';
  static String recentPdfButton(String name) => '▶  $name';
  static const String statusOk = '✔ file OK';
  static const String statusMissing = '✘ file not found';
  static const String statusModified =
      '⚠ changed on disk - re-checked when opened';
  static String libraryMeta(int questions, String size, String last) =>
      '$questions questions   ·   $size   ·   last opened: $last';
  static const String lastNever = 'never';
  static String fileSize(num? bytes) {
    final n = bytes?.toInt() ?? 0;
    if (n >= 1048576) return '${(n / 1048576).toStringAsFixed(1)} MB';
    final kb = n ~/ 1024;
    return '${kb < 1 ? 1 : kb} KB';
  }

  static const String newExamButton = '▶  New exam';
  static const String rename = 'Rename';
  static const String categoryButton = 'Category ▾';
  static const String noCategory = 'No category';
  static const String newCategoryMenu = 'New category…';
  static const String locateFile = 'Locate file…';
  static const String reread = 'Re-read';
  static const String exportJson = 'Export JSON';
  static const String remove = 'Remove';
  static const String removeFromLibraryTitle = 'Remove from library';
  static String removeFromLibraryMessage(String name) =>
      'Remove "$name" from the library?\n\nThe PDF file is NOT deleted. Your '
      'history, notes and statistics are kept and come back if you add the file '
      'again.';
  static String rereadLabel(String name) => 'Re-reading "$name"…';
  static const String rereadFailed = 'Re-read failed';
  static String rereadDone(int count) => 'Done - $count questions found.';
  static const String locateFileTitle = 'Locate file';
  static String locateTitle(String name) => 'Where is "$name" now?';
  static const String locateChecking = 'Checking the file…';
  static const String locateFoundAgain = 'The file was found again.';
  static const String exportTitle = 'Export';
  static String exportWriteError(Object error) =>
      'The file could not be written:\n$error';
  static const String exportJsonTitle = 'Export questions as JSON';
  static const String exportJsonType = 'JSON';
  static String exportedQuestions(int count, String fileName) =>
      'Exported $count questions to $fileName';
  static const String exportHistoryTitle = 'Export exam history';
  static const String exportHistoryType = 'CSV (Excel)';
  static String exportedExams(int count, String fileName) =>
      'Exported $count exams to $fileName';

  // Revision & Bookmarks (ui/revision_screen.py).
  static const String revisionSubtitle =
      'Practise the questions you got wrong, skipped or marked. A correct '
      'answer in a revision exam removes a question from the mistake list.';
  static const String bookmarksTitle = 'Bookmarks & notes';
  static const String bookmarksSubtitle =
      'Favourite and difficult questions and your personal notes. Create an '
      'exam from them with one click.';
  static const String noPdfInLibraryTitle = 'No PDF in the library yet';
  static const String addPdfFirst = 'Add a PDF first.';
  static const String openPdfLibrary = 'Open the PDF Library';
  static const String pdfLabel = 'PDF';
  static const String allPdfs = 'All PDFs';
  static String pdfFlagged(String name, int count) =>
      count > 0 ? '$name   ($count flagged)' : name;
  static const String mostMissedFirst = 'Most-missed questions first';
  static const String tickAtLeastOne = 'Tick at least one list above.';
  static String questionCount(int count) =>
      '$count question${count == 1 ? '' : 's'}';
  static const String selectPdfToSeeText = '(select a PDF to see the text)';
  static const String revisionEmptyMessage =
      'No questions on these lists. Mistakes and unanswered questions appear '
      'here after your exams';
  static const String bookmarksEmptyMessage =
      'No bookmarks yet. Use ★, 🔥 and 📝 during an exam or in the results';
  static const String practiseThese = '▶  Practise these';
  static const String viewEdit = 'View / edit…';
  static const String clearMistakesButton =
      'Remove selected from mistake lists';
  static const String unbookmarkButton = 'Remove bookmarks of selected';
  static const String selectFirstMessage =
      'Select one or more questions first.';
  static String clearMistakesConfirm(int count) =>
      'Take $count question(s) off the mistake and unanswered lists?\n'
      'Their statistics stay.';
  static String unbookmarkConfirm(int count) =>
      'Remove the favourite / difficult flags of $count question(s)?\n'
      'Notes are kept.';
  static const String chooseOnePdfMessage =
      'Please choose one PDF first - an exam uses the questions of a single '
      'PDF.';
  static const String selectedRowsSuffix = ' (selected rows)';
  static const String viewerNotAvailable = 'Question not available';

  // History (ui/history_screen.py).
  static const String historyTitle = 'Exam history';
  static const String historySubtitle =
      'Every finished exam. Open one to review your answers.';
  static const String noExamsTitle = 'No exams yet';
  static const String noExamsMessage =
      'Finished exams are saved here automatically.';
  static const String startAnExam = 'Start an exam';
  static const String colDate = 'Date';
  static const String colPdf = 'PDF';
  static const String colMode = 'Mode';
  static const String colQuestions = 'Questions';
  static const String colCorrect = 'Correct';
  static const String colWrong = 'Wrong';
  static const String colUnanswered = 'Unanswered';
  static const String colScore = 'Score';
  static const String colTime = 'Time';
  static const String openReview = 'Open / review';
  static const String exportHistoryCsv = 'Export history (CSV)…';
  static const String deleteSelected = 'Delete selected';
  static const String selectExamFirst = 'Select an exam first.';
  static const String historyPdfGoneMessage =
      'The PDF of this exam is not in the library any more, so its questions '
      'cannot be shown. Add the file again to review it.';
  static const String historyQuestionsGoneMessage =
      'None of the questions of this exam exist in the PDF any more.';
  static const String deleteExamTitle = 'Delete exam';
  static const String deleteExamMessage =
      'Delete this exam from the history?\n\nStatistics are calculated from '
      'the history, so they will change. Mistake lists and notes are not '
      'affected.';

  // Statistics (ui/stats_screen.py).
  static const String statsSubtitle = 'Calculated from your saved exams.';
  static const String noStatsTitle = 'No statistics yet';
  static const String noStatsMessage =
      'Finish your first exam and the numbers appear here.';
  static const String questionsAnswered = 'Questions answered';
  static const String averageScore = 'Average score';
  static const String highestScore = 'Highest score';
  static const String totalStudyTime = 'Total study time';
  static const String last7Days = 'Last 7 days';
  static const String last30Days = 'Last 30 days';
  static const String noExamsInPeriod = 'No exams in this period.';
  static String statsPeriodSummary({
    required int exams,
    required int answered,
    required String accuracy,
    required String avgScore,
  }) =>
      '$exams exams   ·   $answered questions   ·   accuracy $accuracy'
      '   ·   avg score $avgScore';
  static const String scoreLatestTitle = 'Score of your latest exams';
  static const String dailyQuestionsTitle = 'Questions answered per day';
  static const String days30 = '30 days';
  static const String days7 = '7 days';
  static const String dailyEmpty = 'No activity in this period';
  static const String perPdfTitle = 'Per PDF';
  static const String colExams = 'Exams';
  static const String colAnswered = 'Answered';
  static const String colAccuracy = 'Accuracy';
  static const String colAvgScore = 'Avg score';
  static const String colBest = 'Best';
  static const String colStudyTime = 'Study time';
  static const String exportStatsCsv = 'Export statistics (CSV)…';
  static const String exportStatsTitle = 'Export statistics';
  static const String exportStatsType = 'CSV (Excel)';
  static String savedFile(String fileName) => 'Saved $fileName';

  // Settings (ui/settings_screen.py).
  static const String settingsAppearance = 'Appearance';
  static const String settingsExams = 'Exams';
  static const String settingsYourData = 'Your data';
  static const String settingsLight = 'Light';
  static const String settingsDark = 'Dark';
  static const String settingsFontSize = 'Font size';
  static const String settingsFontHint = '(Ctrl + / Ctrl − works everywhere)';
  static const String settingsSmallerText = 'Smaller text';
  static const String settingsBiggerText = 'Bigger text';
  static const String settingsFullscreenExams =
      'Start exams in fullscreen mode (F11 / Esc to leave)';
  static const String settingsConfirmFinish =
      'Ask before finishing an exam with unanswered questions';
  static const String settingsAutosaveSessions =
      'Save the running exam automatically so it can be resumed after a crash';
  static const String settingsDefaultShuffle =
      'Shuffle the variants by default';
  static const String settingsDefaultMode = 'Default mode';
  static const String settingsDefaultCount = 'Default number of questions';
  static String settingsStoredIn(String path) => 'Stored in: $path';
  static const String settingsDataExplanation =
      'History, bookmarks, notes and statistics are kept in one database file. '
      'A backup is made automatically once a day and before any update of the '
      'data format.';
  static const String settingsBackupNow = 'Back up now';
  static const String settingsOpenFolder = 'Open data folder';
  static const String settingsClearHistory = 'Clear exam history…';
  static String settingsBackupSaved(String name) => 'Backup saved: $name';
  static String settingsBackupFailed(Object error) => 'Backup failed: $error';
  static const String settingsFolderTitle = 'Data folder';
  static const String settingsClearHistoryTitle = 'Clear exam history';
  static const String settingsClearHistoryMessage =
      'Delete ALL saved exams and their statistics?\n\n'
      'A backup is created first. Notes, bookmarks and mistake lists are kept.';
  static const String settingsClearHistoryConfirm =
      'Are you really sure? This cannot be undone '
      '(except by restoring the backup).';
  static const String settingsHistoryCleared =
      'Exam history cleared. A backup was saved in the backup folder.';

  // Update checker (GitHub Releases, stable versions only).
  static const String settingsUpdates = 'Updates';
  static String settingsCurrentVersion(String version) =>
      'Current version: $version';
  static String settingsAvailableVersion(String version) =>
      'Available version: $version';
  static const String settingsCheckUpdates = 'Check for updates';
  static const String settingsCheckingUpdates = 'Checking…';
  static const String settingsReleaseNotes = 'Release notes';
  static const String settingsOpenDownload = 'Open download page';
  static const String settingsOpenDownloadFailed =
      'The link could not be opened. Copy the address and open it in a '
      'browser:';
  static const String settingsUpdatesPrivacy =
      'The check contacts GitHub Releases for stable versions only. No '
      'account, token or personal data is sent, and updates are never '
      'installed automatically.';
  static const String yes = 'Yes';
  static const String no = 'No';

  // Help dialog (ui/help_window.py).
  static const String gotIt = 'Got it';
  static const String tryAgain = 'Try again';
}
