import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Responsive card grid: lays children out in equal-width columns, as many as fit for
/// [minItemWidth], like `ui/widgets.py::FlowFrame`. Children keep their intrinsic height per row.
class FlowGrid extends StatelessWidget {
  const FlowGrid({
    super.key,
    required this.children,
    this.minItemWidth = 190,
    this.spacing = 10,
    this.runSpacing = 10,
  });

  final List<Widget> children;
  final double minItemWidth;
  final double spacing;
  final double runSpacing;

  /// Number of columns for a given available width. Exposed for tests.
  static int columnsFor(
    double width,
    double minItemWidth, {
    double spacing = 10,
    int itemCount = 1 << 20,
  }) {
    if (width.isInfinite || width.isNaN || width <= 0) return 1;
    final cols = math.max(
      1,
      ((width + spacing) / (minItemWidth + spacing)).floor(),
    );
    return math.min(cols, math.max(1, itemCount));
  }

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = columnsFor(
          constraints.maxWidth,
          minItemWidth,
          spacing: spacing,
          itemCount: children.length,
        );
        final rows = <Widget>[];
        for (var start = 0; start < children.length; start += cols) {
          final slice = children.sublist(
            start,
            math.min(start + cols, children.length),
          );
          rows.add(
            Padding(
              padding: EdgeInsets.only(
                bottom: start + cols < children.length ? runSpacing : 0,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < cols; i++) ...[
                    if (i > 0) SizedBox(width: spacing),
                    Expanded(
                      child: i < slice.length
                          ? slice[i]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: rows,
        );
      },
    );
  }
}
