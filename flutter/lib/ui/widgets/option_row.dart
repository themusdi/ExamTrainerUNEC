import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'app_focus_ring.dart';
import 'question_content.dart';

/// Visual state of one answer option, matching `ui/widgets.py::option_row`.
enum OptionState { normal, selected, correct, wrong }

/// Letters used for answer variants (`A`..`H`, as in Python `LETTERS`).
const String optionLetters = 'ABCDEFGH';

/// One clickable answer option row.
///
/// * Whole row is one focusable/tappable control with a minimum height of 48 dp.
/// * Letter badge on the left, wrapping question blocks, optional state icon on the right.
/// * Normal / selected / correct / wrong colours come from [AppColors].
/// * Focus shows an accent ring; hover highlight only applies to pointer devices.
/// * Semantics announce the option text and its state.
class OptionRow extends StatefulWidget {
  const OptionRow({
    super.key,
    required this.letter,
    required this.blocks,
    this.state = OptionState.normal,
    this.onTap,
    this.semanticLabel,
    this.autofocus = false,
    this.focusNode,
  });

  final String letter;
  final List<QuestionBlock> blocks;
  final OptionState state;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final bool autofocus;
  final FocusNode? focusNode;

  @override
  State<OptionRow> createState() => _OptionRowState();
}

class _OptionRowState extends State<OptionRow> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final interactive = widget.onTap != null;
    final state = widget.state;

    final background = switch (state) {
      OptionState.normal => colors.card,
      OptionState.selected => colors.sel,
      OptionState.correct => colors.ok,
      OptionState.wrong => colors.bad,
    };
    final borderColor = switch (state) {
      OptionState.normal => colors.border,
      OptionState.selected => colors.accent,
      OptionState.correct => colors.okb,
      OptionState.wrong => colors.badb,
    };
    final badgeColor = switch (state) {
      OptionState.normal => colors.badge,
      OptionState.selected => colors.accentFill,
      OptionState.correct => colors.okFill,
      OptionState.wrong => colors.badFill,
    };
    final borderWidth = state == OptionState.normal ? 1.0 : 2.0;
    final stateText = switch (state) {
      OptionState.normal => '',
      OptionState.selected => 'selected',
      OptionState.correct => 'correct answer',
      OptionState.wrong => 'wrong answer',
    };
    final blockText = widget.blocks
        .map(
          (b) => switch (b) {
            QuestionTextBlock(:final text) => text,
            QuestionImageBlock() => 'picture',
          },
        )
        .join(' ');
    final label =
        widget.semanticLabel ??
        'Option ${widget.letter}: $blockText${stateText.isEmpty ? '' : '. $stateText'}';

    final stateIcon = switch (state) {
      OptionState.correct => Icon(
        Icons.check_circle,
        color: colors.okb,
        semanticLabel: 'Correct',
      ),
      OptionState.wrong => Icon(
        Icons.cancel,
        color: colors.badb,
        semanticLabel: 'Wrong',
      ),
      _ => null,
    };

    final radius = BorderRadius.circular(8);
    final content = LayoutBuilder(
      builder: (context, constraints) {
        final iconSpace = stateIcon == null ? 0.0 : 42.0;
        final innerWidth = (constraints.maxWidth - 10 - 48 - 8 - 10 - iconSpace)
            .clamp(0.0, double.infinity)
            .toDouble();
        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    widget.letter,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.onFill,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: QuestionBlocks(
                      blocks: widget.blocks,
                      maxWidth: innerWidth,
                    ),
                  ),
                ),
                if (stateIcon != null) ...[
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: stateIcon,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );

    return Semantics(
      container: true,
      button: interactive,
      selected: state == OptionState.selected,
      enabled: true,
      label: label,
      child: AppFocusRing(
        focused: _focused && interactive,
        borderRadius: radius,
        child: Material(
          color: background,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: borderColor, width: borderWidth),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            focusNode: widget.focusNode,
            autofocus: widget.autofocus,
            canRequestFocus: interactive,
            onTap: widget.onTap,
            onFocusChange: (focused) {
              if (_focused == focused) return;
              setState(() => _focused = focused);
            },
            hoverColor: state == OptionState.normal
                ? colors.hover
                : Colors.transparent,
            focusColor: Colors.transparent,
            splashColor: colors.sel.withValues(alpha: 0.4),
            highlightColor: Colors.transparent,
            customBorder: RoundedRectangleBorder(borderRadius: radius),
            child: ExcludeSemantics(child: content),
          ),
        ),
      ),
    );
  }
}
