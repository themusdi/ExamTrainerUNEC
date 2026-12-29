/// Running-exam state and actions for the Exam screen (`ui/exam_screen.py`).
///
/// The scoring/ordering rules live in [Session] (`exam_engine.py`); this controller adds the
/// screen state (current question, question-state flags, autosave, timer tick, finish/pause/
/// discard persistence) without UI imports so it can be unit-tested.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../data/database.dart';
import '../data/models/exam_models.dart';
import '../pdf/question_bank.dart';
import '../services/session_service.dart';
import '../services/settings_service.dart';

/// Result of one timer tick.
enum ExamTickResult { none, timeUp }

/// Visual state of one answer option in the Exam screen (`ui/exam_screen.py::render`).
enum ExamOptionState { normal, selected, correct, wrong }

/// UI-neutral block of a loaded question (text or cropped picture).
sealed class ExamBlock {
  const ExamBlock();
}

final class ExamTextBlock extends ExamBlock {
  const ExamTextBlock(this.text);

  final String text;
}

final class ExamImageBlock extends ExamBlock {
  const ExamImageBlock({
    required this.width,
    required this.height,
    required this.rgba,
  });

  final int width;
  final int height;
  final Uint8List rgba;
}

class ExamOptionView {
  const ExamOptionView({required this.correct, required this.blocks});

  final bool correct;
  final List<ExamBlock> blocks;
}

class ExamQuestionView {
  const ExamQuestionView({
    required this.num,
    required this.stem,
    required this.options,
  });

  final int num;
  final List<ExamBlock> stem;
  final List<ExamOptionView> options;
}

/// Optional route arguments for the Exam screen (used by tests to inject a clock).
class ExamArgs {
  const ExamArgs({this.session, this.monotonic});

  final Session? session;
  final double Function()? monotonic;

  static ExamArgs? fromObject(Object? raw) {
    if (raw == null) return null;
    if (raw is ExamArgs) return raw;
    if (raw is Session) return ExamArgs(session: raw);
    if (raw is Map) {
      final session = raw['session'];
      final monotonic = raw['monotonic'];
      return ExamArgs(
        session: session is Session ? session : null,
        monotonic: monotonic is double Function() ? monotonic : null,
      );
    }
    return null;
  }
}

/// Converts one exam session into screen state, matching `ExamScreen` in Python.
class ExamController extends ChangeNotifier {
  ExamController({
    required this.session,
    required this.db,
    required this.sessions,
    this.settings,
    double Function()? monotonic,
  }) : _monotonic = monotonic ?? _defaultMonotonic {
    cur = session.ids.isEmpty
        ? 0
        : math.min(session.visitedMax, session.ids.length - 1);
    session.visit(cur);
  }

  static double _defaultMonotonic() =>
      DateTime.now().microsecondsSinceEpoch / 1000000.0;

  final Session session;
  final AppDatabase db;
  final SessionService sessions;
  final SettingsService? settings;
  final double Function() _monotonic;

  /// Zero-based position in `session.ids` of the question on screen.
  late int cur;

  bool _timeOver = false;
  bool _blocked = false;
  bool _disposed = false;
  double _savedAt = 0.0;
  Future<void> _saveChain = Future<void>.value();
  int _qstateToken = 0;

  bool favorite = false;
  bool difficult = false;
  String note = '';

  int? _viewNum;
  ExamQuestionView? _view;

  // ---------------------------------------------------------------- basics
  bool get isEndless => session.mode == 'endless';
  bool get isSurvival => session.mode == 'survival';
  bool get isTimed => session.mode == 'timed';
  bool get isFeedback => session.feedback;
  bool get gameOver => session.gameOver;
  bool get finalized => session.finalized;
  bool get timeOver => _timeOver;

  int get questionCount => session.ids.length;
  int get total =>
      session.ids.length + (isEndless ? session.remaining.length : 0);
  int get answered => session.answered();
  int get unanswered => session.unanswered();
  int get livesLeft => math.max(0, session.lives - session.wrong());
  int? get currentNum => session.ids.isEmpty ? null : session.ids[cur];

  /// True when the Next button shows "Finish" (`finishing` in Python).
  bool get finishing =>
      session.gameOver ||
      (cur == session.ids.length - 1 &&
          !(isEndless && session.remaining.isNotEmpty));

  /// True when leaving the exam / finishing should ask about unanswered questions.
  bool get needsFinishConfirm {
    final confirm = settings?.confirmFinish ?? true;
    return confirm &&
        session.unanswered() > 0 &&
        !dynamicModes.contains(session.mode) &&
        !session.timeUp();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  // ---------------------------------------------------------------- question view
  /// Loaded stem/options of the current question. The object is reused while the position
  /// does not change so image blocks are not decoded again on every timer tick.
  ExamQuestionView get currentQuestionView {
    final num = currentNum;
    if (num == null) {
      return const ExamQuestionView(num: 0, stem: [], options: []);
    }
    if (_viewNum == num && _view != null) return _view!;
    final loaded = session.bank.load(num);
    _viewNum = num;
    _view = ExamQuestionView(
      num: num,
      stem: _convertBlocks(loaded.stem),
      options: [
        for (final option in loaded.opts)
          ExamOptionView(
            correct: option.correct,
            blocks: _convertBlocks(option.blocks),
          ),
      ],
    );
    return _view!;
  }

  static List<ExamBlock> _convertBlocks(List<BankBlock> blocks) => [
    for (final block in blocks)
      switch (block) {
        BankTextBlock(:final text) => ExamTextBlock(text),
        BankImageBlock(:final image) => ExamImageBlock(
          width: image.width,
          height: image.height,
          rgba: image.rgba,
        ),
      },
  ];

  /// Option display state for an ORIGINAL option index (`state` in Python `render`).
  ExamOptionState optionStateFor(int originalIndex) {
    final answer = session.ids.isEmpty ? null : session.ans[cur];
    if (session.locked(cur)) {
      final view = currentQuestionView;
      final correct =
          originalIndex >= 0 &&
          originalIndex < view.options.length &&
          view.options[originalIndex].correct;
      if (correct) return ExamOptionState.correct;
      if (answer == originalIndex) return ExamOptionState.wrong;
      return ExamOptionState.normal;
    }
    return answer == originalIndex
        ? ExamOptionState.selected
        : ExamOptionState.normal;
  }

  // ---------------------------------------------------------------- question state
  /// Reads the current question's favourite/difficult/note flags from `qstate`.
  Future<void> refreshQState() async {
    final token = ++_qstateToken;
    final pdfId = session.config.pdfId;
    final num = currentNum;
    var fav = false;
    var hard = false;
    var noteText = '';
    if (pdfId != null && num != null) {
      try {
        final row = await db.qStateDao.getQ(pdfId, session.bank.fp(num));
        if (row != null) {
          fav = row.favorite != 0;
          hard = row.difficult != 0;
          noteText = row.note;
        }
      } catch (_) {
        // A missing qstate row means no flags/note, like Python `get_q` -> None.
      }
    }
    if (_disposed || token != _qstateToken) return;
    favorite = fav;
    difficult = hard;
    note = noteText;
    notifyListeners();
  }

  Future<void> _afterCurChanged() async {
    favorite = false;
    difficult = false;
    note = '';
    _qstateToken++; // invalidate an in-flight read for the previous question
    if (!_disposed) notifyListeners();
    await refreshQState();
  }

  Future<void> toggleField(String field) async {
    if (field != 'favorite' && field != 'difficult') return;
    final pdfId = session.config.pdfId;
    final num = currentNum;
    if (pdfId == null || num == null) return;
    final fp = session.bank.fp(num);
    final row = await db.qStateDao.getQ(pdfId, fp);
    final current = field == 'favorite'
        ? (row?.favorite ?? 0)
        : (row?.difficult ?? 0);
    await db.qStateDao.setQField(pdfId, fp, num, field, current == 0);
    await refreshQState();
  }

  Future<void> setNote(String? value) async {
    if (value == null) return;
    final pdfId = session.config.pdfId;
    final num = currentNum;
    if (pdfId == null || num == null) return;
    await db.qStateDao.setQField(
      pdfId,
      session.bank.fp(num),
      num,
      'note',
      value,
    );
    await refreshQState();
  }

  // ---------------------------------------------------------------- persistence
  /// Saves the crash-recovery snapshot unless autosave is off (`ExamScreen.save`).
  ///
  /// * `force` bypasses the 0.5 s throttle (answer/flag/navigation changes, tick autosave);
  /// * with `autosave_sessions` off nothing is written, matching Python.
  Future<void> save({bool force = false}) {
    if (_blocked || settings?.autosaveSessions == false) {
      return Future<void>.value();
    }
    final now = _monotonic();
    if (!force && now - _savedAt <= 0.5) return Future<void>.value();
    _savedAt = now;
    session.visit(cur);
    final state = session.toState();
    final previous = _saveChain;
    final next = () async {
      try {
        await previous;
      } catch (_) {
        // A failed earlier save must not block this one.
      }
      await sessions.saveSnapshot(state);
    }();
    _saveChain = next;
    return next;
  }

  Future<void> _flushSaves() async {
    try {
      await _saveChain;
    } catch (_) {
      // The final state is written after flushing.
    }
  }

  /// Pause + save before leaving the exam (always saves, even with autosave off).
  Future<void> pauseAndSave() async {
    _blocked = true;
    await _flushSaves();
    session.pause();
    await sessions.saveSnapshot(session.toState());
    if (!_disposed) notifyListeners();
  }

  /// Discard the exam: wait for pending saves, then clear the snapshot.
  Future<void> discardExam() async {
    _blocked = true;
    await _flushSaves();
    await sessions.clearState();
  }

  /// Finalize and persist the finished exam (`App.finish_exam`).
  ///
  /// Returns the new `exams.id`; the snapshot is cleared by [SessionService.saveFinished].
  Future<int> finish() async {
    _blocked = true;
    await _flushSaves();
    try {
      session.finalize();
      final pdfId = session.config.pdfId;
      final row = pdfId == null ? null : await db.pdfDao.getPdf(pdfId);
      final name = row?.name ?? session.bank.name;
      final examId = await sessions.saveFinished(session, name);
      if (!_disposed) notifyListeners();
      return examId;
    } catch (_) {
      _blocked = false;
      rethrow;
    }
  }

  // ---------------------------------------------------------------- actions
  /// Answer option [originalIndex] for the current question. Returns true if changed.
  Future<bool> pick(int originalIndex) async {
    if (!session.answer(cur, originalIndex)) return false;
    await save(force: true);
    if (!_disposed) notifyListeners();
    return true;
  }

  /// Moves by [delta]. Returns false when the caller should start the finish flow
  /// (`go(1)` at the last question, or when the survival game is over).
  Future<bool> go(int delta) async {
    if (delta > 0 && (session.gameOver || cur == session.ids.length - 1)) {
      if (!session.gameOver && session.mode == 'endless' && session.extend()) {
        // Appended the next unseen question; move onto it below.
      } else {
        return false;
      }
    }
    cur = math.max(0, math.min(session.ids.length - 1, cur + delta));
    await save(force: true);
    await _afterCurChanged();
    return true;
  }

  Future<void> jump(int index) async {
    cur = math.max(0, math.min(session.ids.length - 1, index));
    await save(force: true);
    await _afterCurChanged();
  }

  Future<void> toggleFlag() async {
    if (session.flags.contains(cur)) {
      session.flags.remove(cur);
    } else {
      session.flags.add(cur);
    }
    await save(force: true);
    if (!_disposed) notifyListeners();
  }

  /// One timer tick: update the display, detect time-up and autosave every >15 s.
  Future<ExamTickResult> tick() async {
    if (_blocked || session.finalized) return ExamTickResult.none;
    if (session.timeUp() && !_timeOver) {
      _timeOver = true;
      if (!_disposed) notifyListeners();
      return ExamTickResult.timeUp;
    }
    if (_monotonic() - _savedAt > 15) {
      await save(force: true);
    }
    if (!_disposed) notifyListeners();
    return ExamTickResult.none;
  }
}
