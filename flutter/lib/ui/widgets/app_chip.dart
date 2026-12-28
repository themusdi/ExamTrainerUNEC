import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'app_focus_ring.dart';

/// Small rounded label, used for categories, flags and example ranges.
///
/// A display chip is a plain container. When [onTap] is supplied the chip becomes an
/// interactive control with a 48 dp touch target, focus ring and selected semantics.
class AppChip extends StatelessWidget {
  const AppChip(
    this.label, {
    super.key,
    this.background,
    this.foreground,
    this.onTap,
    this.selected = false,
    this.tooltip,
  });

  final String label;
  final Color? background;
  final Color? foreground;
  final VoidCallback? onTap;
  final bool selected;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme.labelSmall;
    if (onTap == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: background ?? colors.sel,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: text?.copyWith(color: foreground ?? colors.accent),
        ),
      );
    }
    return AppFocusSurface(
      onTap: onTap,
      selected: selected,
      color: background ?? colors.card,
      selectedColor: colors.sel,
      borderColor: colors.border,
      borderRadius: 18,
      minHeight: 48,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      tooltip: tooltip,
      semanticsLabel: label,
      child: Text(
        label,
        style: text?.copyWith(color: foreground ?? colors.accent),
      ),
    );
  }
}
