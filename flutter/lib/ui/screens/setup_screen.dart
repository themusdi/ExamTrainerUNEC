import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../controllers/exam_controller.dart';
import '../../controllers/exam_flow_controller.dart';
import '../../controllers/setup_controller.dart';
import '../../core/result.dart';
import '../../data/models/exam_models.dart';
import '../../services/import_service.dart';
import '../../services/task_service.dart';
import '../dialogs/confirm_dialogs.dart';
import '../keyboard/app_shortcuts.dart';
import '../shell/app_shell.dart';
import '../shell/navigation_destinations.dart';
import '../strings.dart';
import '../theme/app_colors.dart';
import '../widgets/app_badge.dart';
import '../widgets/app_card.dart';
import '../widgets/app_chip.dart';
import '../widgets/empty_state.dart';
import '../widgets/flow_grid.dart';
import '../widgets/mode_card.dart';
import '../widgets/page_body.dart';
import '../widgets/section_heading.dart';
import 'import_feedback.dart';

/// New exam / Setup (`ui/setup_screen.py::SetupScreen`).
///
/// Three steps: PDF selection with Browse/import, six mode cards, and configuration with live
/// pool feedback, validation and the snapshot guard before the exam starts.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, this.pdfId, this.mode, this.preset});

  final int? pdfId;
  final String? mode;
  final SetupPreset? preset;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  SetupController? _controller;
  final Map<String, FocusNode> _modeNodes = {
    for (final m in modeOrder) m: FocusNode(debugLabel: 'mode-$m'),
  };
  bool _starting = false;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onGlobalKey);
  }

  /// Global Enter-to-start (desktop convention). Runs while this screen is the
  /// current route, no text field is edited and no focused control handles Enter
  /// itself (mode cards, buttons, dropdown, checkbox). Hardware-level handling
  /// keeps the shortcut working even when focus sits on the root focus scope.
  bool _onGlobalKey(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.enter ||
        !mounted) {
      return false;
    }
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;
    if (isEditingText() || _focusIsOnControl()) return false;
    final controller = _controller;
    if (controller?.bank != null && !_starting && !_importing) {
      unawaited(_start());
      return true;
    }
    return false;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    final state = AppScope.read(context);
    final database = state.database;
    final flow = state.examFlow;
    if (database == null || flow == null) return;
    final controller = SetupController(
      db: database,
      flow: flow,
      settings: state.settings,
      pdfId: widget.pdfId,
      mode: widget.mode,
      preset: widget.preset,
    );
    _controller = controller;
    unawaited(controller.init(onNotice: _showNotice, onError: _showLoadError));
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onGlobalKey);
    _controller?.dispose();
    for (final node in _modeNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  Future<void> _showNotice(String title, String message) async {
    if (!mounted) return;
    await showAppMessageDialog(context, title: title, message: message);
  }

  void _showLoadError(String title, String message) {
    if (!mounted) return;
    unawaited(
      showAppMessageDialog(
        context,
        title: title,
        message: message,
        kind: AppMessageKind.error,
      ),
    );
  }

  Future<void> _showUnavailable() async {
    if (!mounted) return;
    await showAppMessageDialog(
      context,
      title: AppStrings.appName,
      message: AppStrings.dataUnavailableMessage,
      kind: AppMessageKind.error,
    );
  }

  void _moveMode(int delta) {
    final controller = _controller;
    if (controller == null) return;
    final current = modeOrder.indexOf(controller.mode);
    if (current < 0) return;
    final next = (current + delta) % modeOrder.length;
    final nextMode = modeOrder[next];
    controller.selectMode(nextMode);
    _modeNodes[nextMode]?.requestFocus();
  }

  Future<void> _browse() async {
    if (_importing) return;
    final state = AppScope.read(context);
    final picker = state.filePicker;
    final imports = state.importService;
    final controller = _controller;
    if (picker == null || imports == null || controller == null) {
      await _showUnavailable();
      return;
    }
    setState(() => _importing = true);
    ImportOutcome? outcome;
    try {
      final paths = await picker.pickPdfPaths();
      if (paths.isEmpty) return;
      outcome = await imports.importPaths(paths);
    } on CancelledError {
      if (mounted) showAppToast(context, AppStrings.cancelled);
      return;
    } on TaskBusyException catch (e) {
      if (mounted) showAppToast(context, e.message);
      return;
    } catch (e) {
      if (mounted) {
        await showAppMessageDialog(
          context,
          title: AppStrings.somethingWentWrong,
          message: appErrorText(e),
          kind: AppMessageKind.error,
        );
      }
      return;
    } finally {
      if (mounted) setState(() => _importing = false);
    }
    if (!mounted) return;
    await showImportOutcome(context, outcome);
    if (!mounted) return;
    await controller.onPdfsImported(
      outcome.newPdfId,
      onNotice: _showNotice,
      onError: _showLoadError,
    );
  }

  Future<void> _start() async {
    final controller = _controller;
    if (controller == null || _starting || _importing) return;
    final check = controller.validateForStart();
    if (!check.ready && check.warningMessage == null) return;
    setState(() => _starting = true);
    try {
      if (check.warningMessage != null) {
        await showAppMessageDialog(
          context,
          title: AppStrings.newExam,
          message: check.warningMessage!,
          kind: AppMessageKind.warning,
        );
        return;
      }
      if (!mounted) return;
      final plan = check.plan!;
      if (check.infoMessage != null) {
        await showAppMessageDialog(
          context,
          title: AppStrings.newExam,
          message: check.infoMessage!,
        );
        if (!mounted) return;
      }
      await controller.persistSettings(plan);
      if (!mounted) return;
      final result = await controller.flow.startFromSetup(
        controller.bank!,
        plan.config,
        askGuard: () => showUnfinishedExamGuardDialog(context),
      );
      if (!mounted) return;
      await showExamFlowResult(context, result);
      if (!mounted) return;
      if (result.succeeded && result.session != null) {
        Navigator.of(context).pushReplacementNamed(
          AppRoutes.exam,
          arguments: ExamArgs(session: result.session),
        );
      }
    } catch (e) {
      if (mounted) {
        await showAppMessageDialog(
          context,
          title: AppStrings.somethingWentWrong,
          message: appErrorText(e),
          kind: AppMessageKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  /// True when the focused control handles Enter itself (mode cards, buttons,
  /// dropdown, checkbox). The global Enter-to-start shortcut only applies when
  /// focus is not on one of these controls and no text field is being edited.
  bool _focusIsOnControl() {
    final context = FocusManager.instance.primaryFocus?.context;
    if (context == null) return false;
    var found = false;
    context.visitAncestorElements((element) {
      final widget = element.widget;
      if (widget is InkWell ||
          widget is ButtonStyleButton ||
          widget is ListTile ||
          widget is DropdownButton) {
        found = true;
        return false;
      }
      return true;
    });
    return found;
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      return ShellScaffold(
        destination: AppDestination.setup,
        child: PageBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionHeading(
                title: AppStrings.setupTitle,
                subtitle: AppStrings.setupSubtitle,
              ),
              EmptyState(
                icon: Icons.library_books_outlined,
                title: AppStrings.noPdfTitle,
                message: AppStrings.noPdfMessage,
                actionLabel: AppStrings.browseForPdf,
                onAction: _showUnavailable,
              ),
            ],
          ),
        ),
      );
    }
    return ShellScaffold(
      destination: AppDestination.setup,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => _buildContent(context, controller),
      ),
    );
  }

  Widget _buildContent(BuildContext context, SetupController controller) {
    if (!controller.initialized) {
      return const PageBody(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeading(
              title: AppStrings.setupTitle,
              subtitle: AppStrings.setupSubtitle,
            ),
            Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            ),
          ],
        ),
      );
    }
    if (controller.pdfs.isEmpty) {
      return PageBody(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeading(
              title: AppStrings.setupTitle,
              subtitle: AppStrings.setupSubtitle,
            ),
            EmptyState(
              icon: Icons.library_books_outlined,
              title: AppStrings.noPdfTitle,
              message: AppStrings.noPdfMessage,
              actionLabel: AppStrings.browseForPdf,
              onAction: _browse,
            ),
          ],
        ),
      );
    }
    final screenWidth = MediaQuery.sizeOf(context).width;
    final w1 = screenWidth < 360;
    final compact = screenWidth < 600;
    final gap = compact ? 12.0 : 16.0;
    return PageBody(
      child: Focus(
        autofocus: true,
        skipTraversal: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeading(
              title: AppStrings.setupTitle,
              subtitle: AppStrings.setupSubtitle,
            ),
            _stepCard(
              context,
              badge: '1',
              title: AppStrings.stepPdf,
              child: _buildPdfStep(context, controller, w1),
            ),
            SizedBox(height: gap),
            _stepCard(
              context,
              badge: '2',
              title: AppStrings.stepMode,
              child: _buildModeStep(controller),
            ),
            SizedBox(height: gap),
            _buildConfigCard(context, controller),
            const SizedBox(height: 4),
            _buildStartRow(context, controller, w1),
          ],
        ),
      ),
    );
  }

  Widget _stepCard(
    BuildContext context, {
    required String badge,
    required String title,
    required Widget child,
  }) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppBadge(badge),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Text(
                    title,
                    softWrap: true,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }

  Widget _buildPdfStep(
    BuildContext context,
    SetupController controller,
    bool w1,
  ) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final selected = controller.selectedPdf;
    final dropdown = DropdownButtonFormField<int>(
      key: const ValueKey('setup-pdf-selector'),
      initialValue: selected?.id,
      isExpanded: true,
      itemHeight: 48,
      decoration: const InputDecoration(
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        constraints: BoxConstraints(minHeight: 48),
      ),
      items: [
        for (final pdf in controller.pdfs)
          DropdownMenuItem<int>(
            value: pdf.id,
            child: Tooltip(
              message: SetupController.pdfLabel(pdf),
              child: Text(
                SetupController.pdfLabel(pdf),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
      ],
      onChanged: controller.loadingBank || _importing
          ? null
          : (id) => controller.selectPdf(id),
    );
    final browse = OutlinedButton(
      key: const ValueKey('setup-browse'),
      onPressed: _importing ? null : _browse,
      child: const Text(AppStrings.browse),
    );
    final statusText = controller.loadError
        ? AppStrings.pdfOpenFailed
        : controller.loadStatus;
    final statusColor = controller.bank != null
        ? colors.okb
        : controller.loadError
        ? colors.badb
        : colors.muted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (w1) ...[
          dropdown,
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: browse),
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: dropdown),
              const SizedBox(width: 8),
              browse,
            ],
          ),
        if (statusText.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            statusText,
            key: const ValueKey('setup-load-status'),
            softWrap: true,
            style: theme.textTheme.bodySmall?.copyWith(color: statusColor),
          ),
        ],
      ],
    );
  }

  Widget _buildModeStep(SetupController controller) {
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _moveMode(1),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => _moveMode(1),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _moveMode(-1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => _moveMode(-1),
      },
      child: FlowGrid(
        minItemWidth: 230,
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final m in modeOrder)
            ModeCard(
              key: ValueKey('mode-$m'),
              label: modes[m]!['label']!,
              description: modes[m]!['desc']!,
              icon: modeCardIcon(m),
              selected: controller.mode == m,
              focusNode: _modeNodes[m],
              onTap: () => controller.selectMode(m),
            ),
        ],
      ),
    );
  }

  Widget _buildConfigCard(BuildContext context, SetupController controller) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final info = modes[controller.mode]!;
    final bank = controller.bank;
    final label = info['label']!;
    final children = <Widget>[
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppBadge('3'),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Text(
                AppStrings.configureMode(label),
                softWrap: true,
                style: theme.textTheme.titleLarge,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        info['desc']!,
        softWrap: true,
        style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
      ),
      const SizedBox(height: 10),
    ];
    if (bank == null) {
      if (controller.lastErrorMessage != null) {
        children.add(
          Text(
            AppStrings.pdfOpenFailed,
            softWrap: true,
            style: theme.textTheme.bodyMedium?.copyWith(color: colors.badb),
          ),
        );
      } else {
        children.add(
          Text(
            AppStrings.waitingPdf,
            softWrap: true,
            style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
          ),
        );
      }
      return AppCard(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );
    }

    if (controller.poolFromPreset) {
      children.addAll([
        Text(
          AppStrings.questionPool,
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(controller.presetPoolLabel, softWrap: true),
        const SizedBox(height: 10),
      ]);
    } else {
      children.addAll([
        Text(
          AppStrings.whichQuestions,
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Semantics(
          label: AppStrings.whichQuestions,
          textField: true,
          child: TextField(
            key: const ValueKey('setup-range'),
            controller: controller.rangeController,
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
              constraints: BoxConstraints(minHeight: 48),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              AppStrings.examples,
              style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
            ),
            const AppChip('7'),
            const AppChip('5-61'),
            const AppChip('1,5-61,69,73-152'),
            Text(
              AppStrings.emptyRangeHint,
              style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          controller.poolFeedback,
          key: const ValueKey('setup-pool-feedback'),
          softWrap: true,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: controller.poolError ? colors.badb : colors.text,
          ),
        ),
        const SizedBox(height: 10),
      ]);
    }

    children.add(
      Wrap(
        spacing: 24,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.end,
        children: [
          if (controller.mode != 'endless')
            _optionField(
              context,
              fieldKey: const ValueKey('setup-count'),
              label: controller.mode == 'survival'
                  ? AppStrings.maximumQuestions
                  : AppStrings.numberOfQuestions,
              controller: controller.countController,
              width: 120,
              keyboardType: TextInputType.number,
              trailing: OutlinedButton(
                key: const ValueKey('setup-all'),
                onPressed: controller.useAll,
                child: const Text(AppStrings.useAll),
              ),
            ),
          if (controller.mode == 'timed')
            _optionField(
              context,
              fieldKey: const ValueKey('setup-minutes'),
              label: AppStrings.timeLimitMinutes,
              controller: controller.minutesController,
              width: 120,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
          if (controller.mode == 'survival')
            _optionField(
              context,
              fieldKey: const ValueKey('setup-lives'),
              label: AppStrings.lives,
              controller: controller.livesController,
              width: 84,
              keyboardType: TextInputType.number,
            ),
        ],
      ),
    );
    final note = switch (controller.mode) {
      'sequential' => AppStrings.sequentialNote,
      'endless' => AppStrings.endlessNote,
      'survival' => AppStrings.survivalNote,
      'timed' => AppStrings.timedNote,
      _ => null,
    };
    if (note != null) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            note,
            softWrap: true,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
          ),
        ),
      );
    }
    children.add(
      Material(
        type: MaterialType.transparency,
        child: CheckboxListTile(
          key: const ValueKey('setup-shuffle'),
          value: controller.shuffle,
          onChanged: (value) => controller.setShuffle(value ?? false),
          title: const Text(AppStrings.shuffleVariants),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          dense: false,
          visualDensity: VisualDensity.standard,
        ),
      ),
    );
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _optionField(
    BuildContext context, {
    Key? fieldKey,
    required String label,
    required TextEditingController controller,
    required double width,
    required TextInputType keyboardType,
    Widget? trailing,
  }) {
    final theme = Theme.of(context);
    final field = SizedBox(
      width: width,
      child: TextField(
        key: fieldKey,
        controller: controller,
        keyboardType: keyboardType,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          constraints: BoxConstraints(minHeight: 48),
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          softWrap: true,
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        if (trailing == null)
          field
        else
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [field, trailing],
          ),
        const SizedBox(height: 4),
      ],
    );
  }

  Widget _buildStartRow(
    BuildContext context,
    SetupController controller,
    bool w1,
  ) {
    final colors = context.colors;
    final start = FilledButton.icon(
      key: const ValueKey('setup-start'),
      onPressed: _starting || _importing ? null : _start,
      icon: const Icon(Icons.play_arrow),
      label: const Text(AppStrings.startExam),
    );
    final hint = Text(
      AppStrings.pressEnter,
      softWrap: true,
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: colors.muted),
    );
    if (w1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [start, const SizedBox(height: 6), hint],
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        spacing: 12,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [start, hint],
      ),
    );
  }
}
