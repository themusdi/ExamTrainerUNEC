import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'app_card.dart';
import 'question_content.dart';

/// Card with a question stem, optional header/tools, note and footer.
///
/// Mirrors `ui/widgets.py::question_card` and the result/question-list cards:
/// * header and tools stack on narrow widths and sit on one row on desktop;
/// * stem and note wrap to the available width;
/// * tools wrap and never push the stem off-screen.
class QuestionCard extends StatelessWidget {
  const QuestionCard({
    super.key,
    required this.stem,
    this.header,
    this.headerTrailing = const <Widget>[],
    this.note,
    this.footer,
    this.padding,
    this.color,
    this.headerStyle,
    this.onHeaderTap,
  });

  final List<QuestionBlock> stem;
  final String? header;
  final List<Widget> headerTrailing;
  final String? note;
  final Widget? footer;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final TextStyle? headerStyle;
  final VoidCallback? onHeaderTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final hasHeader = header != null || headerTrailing.isNotEmpty;
    final hasNote = note != null && note!.isNotEmpty;
    return AppCard(
      color: color,
      padding: padding ?? const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final compact = width < 600;
          final headerText = header == null
              ? null
              : Text(
                  header!,
                  softWrap: true,
                  style:
                      headerStyle ??
                      theme.textTheme.labelLarge?.copyWith(color: colors.muted),
                );
          Widget? headerRow;
          if (hasHeader) {
            final tools = Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: headerTrailing,
            );
            if (compact) {
              headerRow = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (headerText != null)
                    onHeaderTap == null
                        ? headerText
                        : InkWell(onTap: onHeaderTap, child: headerText),
                  if (headerTrailing.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    tools,
                  ],
                ],
              );
            } else {
              headerRow = Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (headerText != null)
                    Expanded(
                      child: onHeaderTap == null
                          ? headerText
                          : InkWell(onTap: onHeaderTap, child: headerText),
                    ),
                  if (headerTrailing.isNotEmpty) ...[
                    if (headerText != null) const SizedBox(width: 8),
                    Flexible(child: tools),
                  ],
                ],
              );
            }
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (headerRow != null) ...[headerRow, const SizedBox(height: 8)],
              QuestionBlocks(blocks: stem, maxWidth: width),
              if (hasNote) ...[
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.edit_note,
                        size: 18,
                        color: colors.muted,
                        semanticLabel: 'Note',
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        note!,
                        softWrap: true,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (footer != null) ...[const SizedBox(height: 10), footer!],
            ],
          );
        },
      ),
    );
  }
}
