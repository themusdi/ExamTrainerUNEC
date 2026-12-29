import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Bordered surface used for every grouped block of content (mirrors `ui/widgets.py::card`).
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
    this.margin = EdgeInsets.zero,
    this.color,
    this.borderColor,
    this.borderWidth = 1,
    this.borderRadius = 10,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? color;
  final Color? borderColor;
  final double borderWidth;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? colors.card,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: borderColor ?? colors.border,
          width: borderWidth,
        ),
      ),
      child: child,
    );
  }
}
