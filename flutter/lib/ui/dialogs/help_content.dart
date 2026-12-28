/// Static texts of the "How to use" guide, copied from `ui/help_window.py` so the Flutter app
/// says exactly the same thing. The first step mentions the restored Browse… button (Phase 1).
library;

class HelpStep {
  const HelpStep(this.title, this.text);
  final String title;
  final String text;
}

class HelpKeyRow {
  const HelpKeyRow(this.keys, this.description);
  final List<String> keys;
  final String description;
}

class HelpKeySection {
  const HelpKeySection(this.title, this.rows);
  final String title;
  final List<HelpKeyRow> rows;
}

const List<HelpStep> helpSteps = <HelpStep>[
  HelpStep(
    'Add your PDF',
    'On "New exam" press "Browse…" (or open PDF Library and press "Add PDF(s)…"). Questions start '
        'with a number ("12. text"); each variant starts with • (wrong) or √ (correct). Pictures and '
        'formulas are supported.',
  ),
  HelpStep(
    'Start an exam',
    'Press "New exam", choose the PDF, a mode and its settings. Type which questions to use: 7, '
        '5-61 or 1,5-61,69. Empty = all.',
  ),
  HelpStep(
    'Modes',
    'Standard · Timed (whole-exam limit) · Practice (instant feedback) · Sequential (original order) · '
        'Endless (no repeats until the pool is empty) · Survival (ends after the first mistake).',
  ),
  HelpStep(
    'Answer and mark',
    'Click a variant or press its key. Mark doubtful questions (M), star favourites (S), flag '
        'difficult ones (X), write notes (N). Everything is saved on this computer.',
  ),
  HelpStep(
    'Review',
    'After finishing, filter wrong / unanswered / marked, retry only your mistakes, copy their '
        'numbers or export the result as a PDF.',
  ),
  HelpStep(
    'Revision',
    'Wrong and unanswered questions are remembered. Open "Revision" to practise them; a correct '
        'answer in a revision exam removes the question from the mistake list (its history stays).',
  ),
  HelpStep(
    'Pause any time',
    'Leave a running exam with ✕ Exit → Yes, and resume it from the Home page - even after closing '
        'the program.',
  ),
];

const List<HelpKeySection> helpKeySections = <HelpKeySection>[
  HelpKeySection('During the exam', <HelpKeyRow>[
    HelpKeyRow([
      'A',
      'B',
      'C',
      'D',
      'E',
    ], 'Choose that variant (press again to clear it)'),
    HelpKeyRow(['1', '2', '3', '4', '5'], 'Same as A - E'),
    HelpKeyRow(['→', 'Enter'], 'Next question (the last one: finish)'),
    HelpKeyRow(['←'], 'Previous question'),
    HelpKeyRow(['Home', 'End'], 'First / last question'),
    HelpKeyRow(['M'], 'Mark / unmark for review'),
    HelpKeyRow(['S'], 'Favourite (star) the question'),
    HelpKeyRow(['X'], 'Mark the question as difficult'),
    HelpKeyRow(['N'], 'Write / edit your note'),
    HelpKeyRow(['O'], 'Overview grid of all questions'),
    HelpKeyRow(['Ctrl', 'Enter'], 'Finish the exam'),
  ]),
  HelpKeySection('Everywhere', <HelpKeyRow>[
    HelpKeyRow(['F1'], 'Open this guide'),
    HelpKeyRow(['F2'], 'Switch light / dark theme'),
    HelpKeyRow(['F11'], 'Fullscreen on / off (Esc also leaves it)'),
    HelpKeyRow(['Ctrl', '+'], 'Bigger text'),
    HelpKeyRow(['Ctrl', '−'], 'Smaller text'),
    HelpKeyRow(['Esc'], 'Close this guide, the overview or a dialog'),
  ]),
  HelpKeySection('New exam screen', <HelpKeyRow>[
    HelpKeyRow(['Enter'], 'Start the exam'),
  ]),
  HelpKeySection('Mouse', <HelpKeyRow>[
    HelpKeyRow([
      'Click',
    ], 'Choose a variant, press a button, jump in the overview'),
    HelpKeyRow([
      'Double-click',
    ], 'Open a row in Revision, Bookmarks and History'),
    HelpKeyRow(['Wheel'], 'Scroll'),
  ]),
];

const List<String> helpTips = <String>[
  'Statistics, history and exports (PDF report, CSV, JSON) are in their own pages in the sidebar.',
  'If you edit a PDF, Exam Trainer notices, re-reads it and keeps your notes and statistics with the right questions.',
  'Removing a PDF from the library never deletes the file - and your data returns if you add it again.',
  'In Practice and Survival mode an answer is locked once chosen. In the other modes you can change it until you finish.',
  'The window is resizable. Use F11 for a distraction-free fullscreen exam.',
  'A backup of your data is created automatically every day (Settings → Your data).',
];
