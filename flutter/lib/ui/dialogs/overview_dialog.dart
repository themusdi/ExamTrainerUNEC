import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../strings.dart';
import '../theme/app_colors.dart';
import '../widgets/app_focus_ring.dart';
import 'adaptive_dialog.dart';

bool _overviewVisible = false;

/// Opens the exam Overview grid (D-04) once. A second call while it is open does nothing.
///
/// [answered] and [marked] are zero-based question positions in the exam order. Tapping a tile
/// or pressing Enter jumps to that position and closes the dialog.
Future<void> showExamOverviewDialog(
  BuildContext context, {
  required int count,
  required int current,
  required Set<int> answered,
  required Set<int> marked,
  required ValueChanged<int> onJump,
}) {
  if (_overviewVisible) return Future<void>.value();
  _overviewVisible = true;
  return showAppDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (_) => ExamOverviewDialog(
      count: count,
      current: current,
      answered: answered,
      marked: marked,
      onJump: onJump,
      onDisposed: () => _overviewVisible = false,
    ),
  ).whenComplete(() => _overviewVisible = false);
}

class ExamOverviewDialog extends StatefulWidget {
  const ExamOverviewDialog({
    super.key,
    required this.count,
    required this.current,
    required this.answered,
    required this.marked,
    required this.onJump,
    this.onDisposed,
  });

  final int count;
  final int current;
  final Set<int> answered;
  final Set<int> marked;
  final ValueChanged<int> onJump;

  /// Called when the dialog state is disposed, so the single-instance guard resets even when
  /// the route is removed with its navigator.
  final VoidCallback? onDisposed;

  @override
  State<ExamOverviewDialog> createState() => _ExamOverviewDialogState();
}

class _ExamOverviewDialogState extends State<ExamOverviewDialog> {
  late int _focusIndex;
  late final List<FocusNode> _focusNodes;

  @override
  void initState() {
    super.initState();
    _focusIndex = widget.count <= 0
        ? 0
        : widget.current.clamp(0, widget.count - 1);
    _focusNodes = List<FocusNode>.generate(
      widget.count,
      (i) => FocusNode(debugLabel: 'overview-${i + 1}'),
      growable: false,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _focusNodes.isEmpty) return;
      _focusNodes[_focusIndex].requestFocus();
    });
  }

  @override
  void dispose() {
    for (final node in _focusNodes) {
      node.dispose();
    }
    widget.onDisposed?.call();
    super.dispose();
  }

  void _jump(int index) {
    if (index < 0 || index >= widget.count) return;
    final callback = widget.onJump;
    Navigator.of(context).pop();
    callback(index);
  }

  int _columnsFor(BuildContext context, double available) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= 840) return 10;
    if (width >= 600) return 8;
    final landscape = MediaQuery.sizeOf(context).height < 480;
    if (landscape) return 5;
    if (width < 340) return 4;
    return 5;
  }

  KeyEventResult _handleGridKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || widget.count <= 0) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final width = MediaQuery.sizeOf(context).width;
    final cols = _columnsFor(context, width);
    var next = _focusIndex;
    if (key == LogicalKeyboardKey.arrowRight) {
      next = _focusIndex + 1;
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      next = _focusIndex - 1;
    } else if (key == LogicalKeyboardKey.arrowDown) {
      next = _focusIndex + cols;
    } else if (key == LogicalKeyboardKey.arrowUp) {
      next = _focusIndex - cols;
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space) {
      _jump(_focusIndex);
      return KeyEventResult.handled;
    } else {
      return KeyEventResult.ignored;
    }
    if (next < 0 || next >= widget.count) return KeyEventResult.handled;
    setState(() => _focusIndex = next);
    _focusNodes[next].requestFocus();
    return KeyEventResult.handled;
  }

  void _close() {
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final fullScreen = dialogIsFullScreen(context);
    final media = MediaQuery.sizeOf(context);
    final dialogWidth = media.width >= 1200
        ? math.min(900.0, media.width - 64)
        : math.min(720.0, media.width * 0.9);
    final dialogHeight = math.min(media.height - 48, 720.0);

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyO): _close,
        const SingleActivator(LogicalKeyboardKey.keyO, shift: true): _close,
      },
      child: AppDialogFrame(
        title: AppStrings.overviewTitle,
        fullScreen: fullScreen,
        width: fullScreen ? null : dialogWidth,
        height: fullScreen ? null : dialogHeight,
        bodyPadding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _LegendChip(
                    background: colors.ans,
                    border: colors.border,
                    child: Text(
                      AppStrings.legendAnswered,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.text,
                      ),
                    ),
                  ),
                  _LegendChip(
                    background: colors.flag,
                    border: colors.border,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.flag, size: 14, color: colors.text),
                        const SizedBox(width: 4),
                        Text(
                          AppStrings.legendMarked,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _LegendChip(
                    background: colors.card,
                    border: colors.border,
                    child: Text(
                      AppStrings.legendOpen,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: widget.count <= 0
                  ? Center(
                      child: Text(
                        'No questions in this exam.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.muted,
                        ),
                      ),
                    )
                  : Focus(
                      onKeyEvent: _handleGridKey,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final cols = _columnsFor(
                            context,
                            constraints.maxWidth,
                          );
                          final scale =
                              MediaQuery.textScalerOf(context).scale(14) / 14.0;
                          final digits = '${widget.count}'.length;
                          final minTile = math.max(
                            48.0,
                            20.0 + 10.0 * scale * digits,
                          );
                          const gap = 6.0;
                          const hPad = 12.0;
                          final available = math.max(
                            0.0,
                            constraints.maxWidth - hPad * 2,
                          );
                          final fitWidth =
                              (available - gap * (cols - 1)) / cols;
                          final tileWidth = math.max(minTile, fitWidth);
                          final gridWidth = cols * tileWidth + gap * (cols - 1);
                          final grid = SizedBox(
                            width: math.max(gridWidth, available),
                            child: Wrap(
                              spacing: gap,
                              runSpacing: gap,
                              children: [
                                for (var i = 0; i < widget.count; i++)
                                  _OverviewTile(
                                    index: i,
                                    width: tileWidth,
                                    focusNode: _focusNodes[i],
                                    current: i == widget.current,
                                    answered: widget.answered.contains(i),
                                    marked: widget.marked.contains(i),
                                    focused: i == _focusIndex,
                                    onTap: () => _jump(i),
                                    onFocus: () {
                                      if (_focusIndex != i) {
                                        setState(() => _focusIndex = i);
                                      }
                                    },
                                  ),
                              ],
                            ),
                          );
                          final scroller = SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(
                              hPad,
                              0,
                              hPad,
                              16,
                            ),
                            child: gridWidth > available + 0.5
                                ? SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: grid,
                                  )
                                : grid,
                          );
                          return Scrollbar(child: scroller);
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendChip extends StatelessWidget {
  const _LegendChip({
    required this.background,
    required this.border,
    required this.child,
  });

  final Color background;
  final Color border;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border),
      ),
      child: child,
    );
  }
}

class _OverviewTile extends StatelessWidget {
  const _OverviewTile({
    required this.index,
    required this.width,
    required this.focusNode,
    required this.current,
    required this.answered,
    required this.marked,
    required this.focused,
    required this.onTap,
    required this.onFocus,
  });

  final int index;
  final double width;
  final FocusNode focusNode;
  final bool current;
  final bool answered;
  final bool marked;
  final bool focused;
  final VoidCallback onTap;
  final VoidCallback onFocus;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final background = marked
        ? colors.flag
        : answered
        ? colors.ans
        : colors.card;
    final label =
        'Question ${index + 1}'
        '${marked ? ', marked' : ''}'
        '${answered ? ', answered' : ''}'
        '${current ? ', current' : ''}';
    return SizedBox(
      width: width,
      child: AppFocusSurface(
        focusNode: focusNode,
        onTap: onTap,
        onFocusChange: (hasFocus) {
          if (hasFocus) onFocus();
        },
        color: background,
        borderColor: current ? colors.accent : colors.border,
        borderWidth: current ? 2 : 1,
        borderRadius: 6,
        minHeight: 48,
        minWidth: 48,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        semanticsLabel: label,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                '${index + 1}',
                textAlign: TextAlign.center,
                softWrap: true,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.text,
                  fontWeight: current ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ),
            if (marked) ...[
              const SizedBox(width: 2),
              Icon(Icons.flag, size: 13, color: colors.text),
            ],
          ],
        ),
      ),
    );
  }
}
