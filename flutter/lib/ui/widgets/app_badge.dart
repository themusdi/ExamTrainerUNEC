import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Numbered step badge. The circle grows with the system text scale so digits never clip
/// (audit finding U-8).
class AppBadge extends StatelessWidget {
  const AppBadge(this.label, {super.key, this.diameter = 26, this.color});

  final String label;
  final double diameter;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final scaler = MediaQuery.textScalerOf(context);
    final scale = (scaler.scale(14) / 14).clamp(1.0, 2.0);
    final size = diameter * scale;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color ?? colors.accentFill,
        shape: BoxShape.circle,
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.clip,
        style: Theme.of(context).textTheme.labelLarge
            ?.copyWith(color: colors.onFill, height: 1),
      ),
    );
  }
}
