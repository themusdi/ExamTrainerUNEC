import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../controllers/exam_controller.dart';
import '../../controllers/exam_flow_controller.dart';
import '../../controllers/results_controller.dart';
import '../../core/formatters.dart';
import '../../data/models/exam_models.dart';
import '../../services/superwall_service.dart';
import '../dialogs/confirm_dialogs.dart';
import '../dialogs/note_dialog.dart';
import '../dialogs/overview_dialog.dart';
import '../keyboard/app_shortcuts.dart';
import '../strings.dart';
import '../theme/app_colors.dart';
import '../widgets/app_card.dart';
import '../widgets/mode_card.dart';
import '../widgets/option_row.dart';
import '../widgets/question_card.dart';
import '../widgets/question_content.dart';

enum _ExamMenuAction { mark, favourite, difficult, note, finish, exit }

/// The exam itself (`ui/exam_screen.py::ExamScreen`), full screen without the app shell.
///
/// Works for every mode: standard, timed, practice, sequential, endless and survival.
class ExamScreen extends StatefulWidget {
  const ExamScreen({super.key, this.session, this.monotonic});

  /// Session to show. When null, [AppState.currentSession] is used.
  final Session? session;

  /// Optional monotonic clock used for autosave timing (tests inject a fake clock).
  final double Function()? monotonic;

  @override
  State<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends State<ExamScreen> with WidgetsBindingObserver {
  ExamController? _controller;
  Timer? _timer;
  final ScrollController _scroll = ScrollController();
  bool _ticking = false;
  bool _finishing = false;
  bool _leaving = false;
  bool _confirmingFinish = false;
  bool _unavailable = false;
  bool _tickErrorShown = false;

  // Mapped UI blocks for the current question (kept stable across timer ticks so
  // picture blocks are not decoded again every second).
  ExamQuestionView? _mappedView;
  List<QuestionBlock> _stemBlocks = const [];
  List<QuestionOptionData> _optionViews = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null || _unavailable) return;
    final state = AppScope.read(context);
    final session = widget.session ?? state.currentSession;
    final database = state.database;
    final sessions = state.sessions;
    if (session == null || database == null || sessions == null) {
      _unavailable = true;
      return;
    }
    final controller = ExamController(
      session: session,
      db: database,
      sessions: sessions,
      settings: state.settings,
      monotonic: widget.monotonic,
    );
    _controller = controller;
    unawaited(controller.refreshQState());
    _startTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_onTick());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cancelTimer();
    _controller?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null) return;
    switch (state) {
      case AppLifecycleState.resumed:
        // Catch up on time-up and timer display right away.
        if (mounted) unawaited(_onTick());
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        // Persist immediately so an interruption cannot lose answers (autosave on).
        if (!_finishing && !_leaving) {
          unawaited(controller.save(force: true).catchError((Object _) {}));
        }
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      unawaited(_onTick());
    });
  }

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _onTick() async {
    final controller = _controller;
    if (controller == null || _ticking || _finishing || _leaving || !mounted) {
      return;
    }
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;
    _ticking = true;
    try {
      final result = await controller.tick();
      if (!mounted) return;
      if (result == ExamTickResult.timeUp) {
        await _handleTimeUp();
      }
    } catch (e) {
      if (mounted && !_tickErrorShown) {
        _tickErrorShown = true;
        await showAppMessageDialog(
          context,
          title: AppStrings.somethingWentWrong,
          message: appErrorText(e),
          kind: AppMessageKind.error,
        );
      }
    } finally {
      _ticking = false;
    }
  }

  // ---------------------------------------------------------------- actions
  Future<void> _showError(Object error) async {
    if (!mounted) return;
    await showAppMessageDialog(
      context,
      title: AppStrings.somethingWentWrong,
      message: appErrorText(error),
      kind: AppMessageKind.error,
    );
  }

  Future<void> _handleTimeUp() async {
    if (_finishing || _leaving || !mounted) return;
    await showAppMessageDialog(
      context,
      title: AppStrings.timeUpTitle,
      message: AppStrings.timeUpMessage,
    );
    if (!mounted || _finishing) return;
    await _finish();
  }

  Future<void> _finish() async {
    if (_finishing || _leaving) return;
    final controller = _controller;
    if (controller == null) return;
    final appState = AppScope.read(context);
    _finishing = true;
    _cancelTimer();
    try {
      final examId = await controller.finish();
      appState.examFlow?.recordFinished(controller.session, examId);
      SuperwallService.recordExamCompleted();
      await appState.exitFullscreenIfAuto();
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed(
        AppRoutes.results,
        arguments: ResultsArgs(session: controller.session, examId: examId),
      );
    } catch (e) {
      _finishing = false;
      if (mounted) {
        await _showError(e);
        if (mounted && !controller.finalized) _startTimer();
      }
    }
  }

  Future<void> _tryFinish() async {
    if (_finishing || _leaving || _confirmingFinish) return;
    final controller = _controller;
    if (controller == null) return;
    if (controller.needsFinishConfirm) {
      _confirmingFinish = true;
      final bool ok;
      try {
        ok = await showFinishUnansweredDialog(
          context,
          left: controller.unanswered,
        );
      } finally {
        _confirmingFinish = false;
      }
      if (!ok || !mounted) return;
    }
    await _finish();
  }

  Future<void> _leave() async {
    if (_finishing || _leaving) return;
    final controller = _controller;
    if (controller == null) return;
    if (controller.session.finalized) {
      Navigator.of(context).pushReplacementNamed(AppRoutes.home);
      return;
    }
    final appState = AppScope.read(context);
    setState(() => _leaving = true);
    final choice = await showLeaveExamDialog(context);
    if (!mounted) return;
    if (choice == LeaveExamChoice.stay) {
      setState(() => _leaving = false);
      return;
    }
    _cancelTimer();
    try {
      if (choice == LeaveExamChoice.pause) {
        await controller.pauseAndSave();
      } else {
        await controller.discardExam();
        appState.examFlow?.clearCurrentSession();
      }
      await appState.exitFullscreenIfAuto();
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed(AppRoutes.home);
    } catch (e) {
      _leaving = false;
      if (!controller.finalized) _startTimer();
      await _showError(e);
    }
  }

  Future<void> _go(int delta) async {
    if (_finishing || _leaving) return;
    final controller = _controller;
    if (controller == null) return;
    try {
      final moved = await controller.go(delta);
      if (!moved && mounted) await _tryFinish();
    } catch (e) {
      await _showError(e);
    }
  }

  Future<void> _jump(int index) async {
    final controller = _controller;
    if (controller == null || _finishing || _leaving) return;
    try {
      await controller.jump(index);
    } catch (e) {
      await _showError(e);
    }
  }

  Future<void> _pick(int originalIndex) async {
    final controller = _controller;
    if (controller == null || _finishing || _leaving) return;
    try {
      await controller.pick(originalIndex);
    } catch (e) {
      await _showError(e);
    }
  }

  Future<void> _toggleFlag() async {
    final controller = _controller;
    if (controller == null || _finishing || _leaving) return;
    try {
      await controller.toggleFlag();
    } catch (e) {
      await _showError(e);
    }
  }

  Future<void> _toggleField(String field) async {
    final controller = _controller;
    if (controller == null || _finishing || _leaving) return;
    try {
      await controller.toggleField(field);
    } catch (e) {
      await _showError(e);
    }
  }

  Future<void> _editNote() async {
    final controller = _controller;
    if (controller == null || _finishing || _leaving) return;
    final result = await showNoteDialog(
      context,
      title: AppStrings.noteTitle(controller.currentNum ?? 0),
      text: controller.note,
    );
    if (result == null || !mounted) return;
    try {
      await controller.setNote(result);
    } catch (e) {
      await _showError(e);
    }
  }

  void _showOverview() {
    final controller = _controller;
    if (controller == null || _finishing || _leaving) return;
    final ans = controller.session.ans;
    unawaited(
      showExamOverviewDialog(
        context,
        count: controller.questionCount,
        current: controller.cur,
        answered: {
          for (var i = 0; i < ans.length; i++)
            if (ans[i] != null) i,
        },
        marked: Set<int>.of(controller.session.flags),
        onJump: (index) => unawaited(_jump(index)),
      ),
    );
  }

  void _handleMenu(_ExamMenuAction action) {
    switch (action) {
      case _ExamMenuAction.mark:
        unawaited(_toggleFlag());
      case _ExamMenuAction.favourite:
        unawaited(_toggleField('favorite'));
      case _ExamMenuAction.difficult:
        unawaited(_toggleField('difficult'));
      case _ExamMenuAction.note:
        unawaited(_editNote());
      case _ExamMenuAction.finish:
        unawaited(_tryFinish());
      case _ExamMenuAction.exit:
        unawaited(_leave());
    }
  }

  // ---------------------------------------------------------------- keyboard
  bool _focusIsOnControl() {
    final focus = FocusManager.instance.primaryFocus;
    final context = focus?.context;
    if (context == null) return false;
    var found = false;
    context.visitAncestorElements((element) {
      final widget = element.widget;
      if (widget is InkWell ||
          widget is ButtonStyleButton ||
          widget is ListTile ||
          widget is DropdownButton ||
          widget is IconButton) {
        found = true;
        return false;
      }
      return true;
    });
    return found;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (!mounted || _finishing || _leaving) return KeyEventResult.ignored;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return KeyEventResult.ignored;
    if (isEditingText()) return KeyEventResult.ignored;
    final controller = _controller;
    if (controller == null) return KeyEventResult.ignored;

    final key = event.logicalKey;
    final ctrl =
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    if (ctrl) {
      if (key == LogicalKeyboardKey.enter ||
          key == LogicalKeyboardKey.numpadEnter) {
        unawaited(_tryFinish());
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      // A focused control activates itself with Enter (buttons, option rows).
      if (_focusIsOnControl()) return KeyEventResult.ignored;
      unawaited(_go(1));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      unawaited(_go(1));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      if (controller.cur > 0) unawaited(_go(-1));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.home) {
      if (controller.cur > 0) unawaited(_jump(0));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.end) {
      final last = controller.questionCount - 1;
      if (controller.cur < last) unawaited(_jump(last));
      return KeyEventResult.handled;
    }
    final ch = event.character?.toUpperCase();
    if (ch == null || ch.isEmpty) return KeyEventResult.ignored;
    if (ch == 'M') {
      unawaited(_toggleFlag());
      return KeyEventResult.handled;
    }
    if (ch == 'O') {
      _showOverview();
      return KeyEventResult.handled;
    }
    if (ch == 'S') {
      unawaited(_toggleField('favorite'));
      return KeyEventResult.handled;
    }
    if (ch == 'X') {
      unawaited(_toggleField('difficult'));
      return KeyEventResult.handled;
    }
    if (ch == 'N') {
      unawaited(_editNote());
      return KeyEventResult.handled;
    }
    var k = ch.length == 1 ? optionLetters.indexOf(ch) : -1;
    if (k < 0 && ch.length == 1 && '12345678'.contains(ch)) {
      k = int.parse(ch) - 1;
    }
    final order = controller.session.order[controller.cur];
    if (k >= 0 && k < order.length) {
      unawaited(_pick(order[k]));
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  // ---------------------------------------------------------------- build
  void _syncQuestionView(ExamQuestionView view) {
    if (identical(view, _mappedView)) return;
    _mappedView = view;
    _stemBlocks = _mapBlocks(view.stem);
    _optionViews = [
      for (final option in view.options)
        QuestionOptionData(
          correct: option.correct,
          blocks: _mapBlocks(option.blocks),
        ),
    ];
  }

  static List<QuestionBlock> _mapBlocks(List<ExamBlock> blocks) => [
    for (final block in blocks)
      switch (block) {
        ExamTextBlock(:final text) => QuestionTextBlock(text),
        ExamImageBlock(:final width, :final height, :final rgba) =>
          QuestionImageBlock(width: width, height: height, rgba: rgba),
      },
  ];

  static OptionState _mapState(ExamOptionState state) => switch (state) {
    ExamOptionState.normal => OptionState.normal,
    ExamOptionState.selected => OptionState.selected,
    ExamOptionState.correct => OptionState.correct,
    ExamOptionState.wrong => OptionState.wrong,
  };

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) return _buildUnavailable(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final view = controller.currentQuestionView;
        _syncQuestionView(view);
        return PopScope<Object?>(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) unawaited(_leave());
          },
          child: Scaffold(
            backgroundColor: context.colors.bg,
            body: SafeArea(
              child: Focus(
                autofocus: true,
                onKeyEvent: _onKey,
                child: Column(
                  children: [
                    _buildHeader(context, controller),
                    Expanded(child: _buildQuestionArea(context, controller)),
                    _buildBottomBar(context, controller),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildUnavailable(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.appName)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: AppCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.quiz_outlined, size: 36, color: colors.muted),
                  const SizedBox(height: 10),
                  Text(
                    AppStrings.noRunningExam,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: () =>
                        Navigator.of(context)
                            .pushReplacementNamed(AppRoutes.home),
                    child: const Text(AppStrings.backToHome),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- header
  Widget _buildHeader(BuildContext context, ExamController controller) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 600;
    final session = controller.session;
    final endless = controller.isEndless;

    final counter = Text(
      AppStrings.examQuestionCounter(
        controller.cur + 1,
        endless ? null : controller.questionCount,
      ),
      key: const ValueKey('exam-question-counter'),
      softWrap: true,
      style: theme.textTheme.titleLarge,
    );
    final modeWidget = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(modeCardIcon(session.mode), size: 18, color: colors.muted),
        const SizedBox(width: 4),
        Text(
          modeLabel(session.mode),
          key: const ValueKey('exam-mode-label'),
          softWrap: true,
          style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
        ),
      ],
    );

    final left = <Widget>[
      counter,
      modeWidget,
      if (session.flags.contains(controller.cur))
        Container(
          key: const ValueKey('exam-marked-chip'),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: colors.flag,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.flag, size: 16, color: colors.text),
              const SizedBox(width: 4),
              Text(
                AppStrings.examMarked,
                softWrap: true,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.text,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      if (controller.isSurvival) _buildHearts(context, controller),
    ];

    final timer = _buildTimerChip(context, controller);
    final answered = Text(
      AppStrings.examAnsweredCounter(
        controller.answered,
        endless ? null : controller.questionCount,
      ),
      key: const ValueKey('exam-answered'),
      softWrap: true,
      style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
    );

    final Widget headerRow;
    if (compact) {
      headerRow = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: left,
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [timer, answered],
          ),
        ],
      );
    } else {
      headerRow = Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 12,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: left,
          ),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [answered, timer],
          ),
        ],
      );
    }

    final total = controller.total;
    final done = controller.answered;
    final progress = LinearProgressIndicator(
      key: const ValueKey('exam-progress'),
      value: total > 0 ? (done / total).clamp(0.0, 1.0) : 0.0,
      minHeight: 10,
      borderRadius: BorderRadius.circular(2),
    );
    return Container(
      decoration: BoxDecoration(
        color: colors.card,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      padding: EdgeInsets.fromLTRB(
        compact ? 12 : 16,
        compact ? 8 : 10,
        compact ? 12 : 16,
        10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          headerRow,
          const SizedBox(height: 8),
          Semantics(
            label: '$done of ${total > 0 ? total : 0} questions answered',
            child: progress,
          ),
        ],
      ),
    );
  }

  Widget _buildHearts(BuildContext context, ExamController controller) {
    final colors = context.colors;
    final totalLives = controller.session.lives;
    final filled = controller.livesLeft;
    return Semantics(
      label: AppStrings.examLivesSemantics(filled, totalLives),
      child: ExcludeSemantics(
        child: Wrap(
          key: const ValueKey('exam-hearts'),
          spacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (var i = 0; i < totalLives; i++)
              Icon(
                i < filled ? Icons.favorite : Icons.favorite_border,
                size: 20,
                color: colors.badb,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimerChip(BuildContext context, ExamController controller) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final left = controller.session.timeLeft();
    final timed = left != null;
    final value = timed ? left : controller.session.elapsed();
    final color = timed && left < 60 ? colors.badb : colors.accent;
    final label = timed
        ? 'Time remaining ${fmtClock(left)}'
        : 'Time elapsed ${fmtClock(value)}';
    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: Container(
          key: const ValueKey('exam-timer'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: colors.sel,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                timed ? Icons.hourglass_bottom : Icons.timer_outlined,
                size: 18,
                color: color,
              ),
              const SizedBox(width: 4),
              Text(
                fmtClock(value),
                softWrap: true,
                style: theme.textTheme.labelLarge?.copyWith(color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- question area
  Widget _buildQuestionArea(BuildContext context, ExamController controller) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 600;
    final hPad = compact ? 10.0 : 16.0;
    final session = controller.session;
    final order = session.order[controller.cur];
    final locked = session.locked(controller.cur);

    final children = <Widget>[
      QuestionCard(
        key: const ValueKey('exam-question-card'),
        stem: _stemBlocks,
        padding: EdgeInsets.all(compact ? 12 : 16),
      ),
    ];
    if (controller.note.isNotEmpty) {
      children.add(
        Padding(
          padding: EdgeInsets.fromLTRB(
            compact ? 6 : 10,
            6,
            compact ? 6 : 10,
            0,
          ),
          child: Row(
            key: const ValueKey('exam-note-line'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.edit_note, size: 18, color: colors.muted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  controller.note,
                  softWrap: true,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    for (var k = 0; k < order.length && k < optionLetters.length; k++) {
      final oi = order[k];
      final optionData = oi >= 0 && oi < _optionViews.length
          ? _optionViews[oi]
          : null;
      final state = _mapState(controller.optionStateFor(oi));
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: OptionRow(
            key: ValueKey('exam-option-$k'),
            letter: optionLetters[k],
            blocks: optionData?.blocks ?? const [],
            state: state,
            onTap: locked ? null : () => unawaited(_pick(oi)),
          ),
        ),
      );
    }
    if (controller.gameOver) {
      children.add(
        Container(
          key: const ValueKey('exam-game-over'),
          margin: const EdgeInsets.only(top: 6),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: colors.bad,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colors.badb),
          ),
          child: Text(
            AppStrings.gameOverMessage,
            textAlign: TextAlign.center,
            softWrap: true,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.text,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    }
    children.add(const SizedBox(height: 16));

    return Scrollbar(
      controller: _scroll,
      child: SingleChildScrollView(
        key: const ValueKey('exam-scroll'),
        controller: _scroll,
        padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 8),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- bottom bar
  Widget _prevButton(ExamController controller, {required bool iconOnly}) {
    final onPressed = controller.cur > 0 ? () => unawaited(_go(-1)) : null;
    if (iconOnly) {
      return IconButton(
        key: const ValueKey('exam-prev'),
        tooltip: AppStrings.examPrevious,
        onPressed: onPressed,
        icon: const Icon(Icons.arrow_back),
      );
    }
    return OutlinedButton.icon(
      key: const ValueKey('exam-prev'),
      onPressed: onPressed,
      icon: const Icon(Icons.arrow_back, size: 18),
      label: const Text(AppStrings.examPrevious),
    );
  }

  Widget _nextButton(ExamController controller) {
    final finishing = controller.finishing;
    return FilledButton.icon(
      key: const ValueKey('exam-next'),
      onPressed: () => unawaited(_go(1)),
      icon: Icon(finishing ? Icons.check : Icons.arrow_forward, size: 18),
      label: Text(finishing ? AppStrings.examFinish : AppStrings.examNext),
    );
  }

  Widget _markButton(ExamController controller) {
    final flagged = controller.session.flags.contains(controller.cur);
    return OutlinedButton.icon(
      key: const ValueKey('exam-mark'),
      onPressed: () => unawaited(_toggleFlag()),
      icon: Icon(flagged ? Icons.flag : Icons.outlined_flag, size: 18),
      label: Text(AppStrings.examMarkAction(flagged)),
    );
  }

  Widget _favouriteButton(ExamController controller) {
    final colors = context.colors;
    final active = controller.favorite;
    return OutlinedButton.icon(
      key: const ValueKey('exam-fav'),
      onPressed: () => unawaited(_toggleField('favorite')),
      icon: Icon(
        active ? Icons.star : Icons.star_border,
        size: 18,
        color: active ? colors.flag : null,
      ),
      label: Text(AppStrings.examFavouriteAction(active)),
    );
  }

  Widget _difficultButton(ExamController controller) {
    final colors = context.colors;
    final active = controller.difficult;
    return OutlinedButton.icon(
      key: const ValueKey('exam-diff'),
      onPressed: () => unawaited(_toggleField('difficult')),
      icon: Icon(
        active
            ? Icons.local_fire_department
            : Icons.local_fire_department_outlined,
        size: 18,
        color: active ? colors.badb : null,
      ),
      label: Text(AppStrings.examDifficultAction(active)),
    );
  }

  Widget _noteButton(ExamController controller) {
    final active = controller.note.isNotEmpty;
    return OutlinedButton.icon(
      key: const ValueKey('exam-note'),
      onPressed: () => unawaited(_editNote()),
      icon: const Icon(Icons.edit_note, size: 18),
      label: Text(AppStrings.examNoteAction(active)),
    );
  }

  Widget _overviewButton({required bool iconOnly}) {
    if (iconOnly) {
      return IconButton(
        key: const ValueKey('exam-overview'),
        tooltip: AppStrings.examOverviewAction,
        onPressed: _showOverview,
        icon: const Icon(Icons.grid_view_outlined),
      );
    }
    return OutlinedButton.icon(
      key: const ValueKey('exam-overview'),
      onPressed: _showOverview,
      icon: const Icon(Icons.grid_view_outlined, size: 18),
      label: const Text(AppStrings.examOverviewAction),
    );
  }

  Widget _finishButton() {
    return OutlinedButton.icon(
      key: const ValueKey('exam-finish'),
      style: destructiveButtonStyle(context),
      onPressed: () => unawaited(_tryFinish()),
      icon: const Icon(Icons.done_all, size: 18),
      label: const Text(AppStrings.finishExam),
    );
  }

  Widget _exitButton() {
    return OutlinedButton.icon(
      key: const ValueKey('exam-exit'),
      onPressed: () => unawaited(_leave()),
      icon: const Icon(Icons.close, size: 18),
      label: const Text(AppStrings.examExit),
    );
  }

  Widget _overflowButton(ExamController controller) {
    final colors = context.colors;
    final flagged = controller.session.flags.contains(controller.cur);
    final fav = controller.favorite;
    final hard = controller.difficult;
    final note = controller.note.isNotEmpty;
    PopupMenuEntry<_ExamMenuAction> item(
      Key key,
      _ExamMenuAction action,
      IconData icon,
      String label, {
      Color? color,
    }) {
      return PopupMenuItem<_ExamMenuAction>(
        key: key,
        value: action,
        height: 48,
        child: Row(
          children: [
            Icon(icon, size: 20, color: color ?? colors.text),
            const SizedBox(width: 12),
            Flexible(child: Text(label, softWrap: true)),
          ],
        ),
      );
    }

    return PopupMenuButton<_ExamMenuAction>(
      key: const ValueKey('exam-overflow'),
      tooltip: AppStrings.examMoreActions,
      icon: const Icon(Icons.more_vert),
      onSelected: _handleMenu,
      itemBuilder: (context) => [
        item(
          const ValueKey('exam-menu-mark'),
          _ExamMenuAction.mark,
          flagged ? Icons.flag : Icons.outlined_flag,
          AppStrings.examMarkAction(flagged),
        ),
        item(
          const ValueKey('exam-menu-fav'),
          _ExamMenuAction.favourite,
          fav ? Icons.star : Icons.star_border,
          AppStrings.examFavouriteAction(fav),
          color: fav ? colors.flag : null,
        ),
        item(
          const ValueKey('exam-menu-diff'),
          _ExamMenuAction.difficult,
          hard
              ? Icons.local_fire_department
              : Icons.local_fire_department_outlined,
          AppStrings.examDifficultAction(hard),
          color: hard ? colors.badb : null,
        ),
        item(
          const ValueKey('exam-menu-note'),
          _ExamMenuAction.note,
          Icons.edit_note,
          AppStrings.examNoteAction(note),
        ),
        const PopupMenuDivider(),
        item(
          const ValueKey('exam-menu-finish'),
          _ExamMenuAction.finish,
          Icons.done_all,
          AppStrings.finishExam,
        ),
        item(
          const ValueKey('exam-menu-exit'),
          _ExamMenuAction.exit,
          Icons.close,
          AppStrings.examExit,
        ),
      ],
    );
  }

  Widget _buildBottomBar(BuildContext context, ExamController controller) {
    final colors = context.colors;
    final size = MediaQuery.sizeOf(context);
    final width = size.width;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14.0;
    final compactBar = width < 600 || (size.height < 480 && width < 840);

    final Widget content;
    if (compactBar) {
      final iconOnlyPrev = width < 420;
      content = Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        runSpacing: 6,
        children: [
          _prevButton(controller, iconOnly: iconOnlyPrev),
          _nextButton(controller),
          _overviewButton(iconOnly: true),
          _overflowButton(controller),
        ],
      );
    } else if (width < 1200 || scale > 1.3) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _prevButton(controller, iconOnly: false),
                  _nextButton(controller),
                ],
              ),
              _finishButton(),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _markButton(controller),
              _favouriteButton(controller),
              _difficultButton(controller),
              _noteButton(controller),
              _exitButton(),
              _overviewButton(iconOnly: false),
            ],
          ),
        ],
      );
    } else {
      content = Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _prevButton(controller, iconOnly: false),
                _nextButton(controller),
                _markButton(controller),
                _favouriteButton(controller),
                _difficultButton(controller),
                _noteButton(controller),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _overviewButton(iconOnly: false),
              _exitButton(),
              _finishButton(),
            ],
          ),
        ],
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: colors.card,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      padding: EdgeInsets.fromLTRB(
        compactBar ? 8 : 14,
        10,
        compactBar ? 8 : 14,
        10,
      ),
      child: content,
    );
  }
}
