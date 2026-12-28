import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'app_focus_ring.dart';

/// One selectable exam mode card on the New exam screen.
///
/// The whole card is one focusable, tappable control (Enter/Space select it, the focus ring is
/// visible and the target is at least 48 dp high). Mirrors `ui/setup_screen.py::_mode_card`.
class ModeCard extends StatelessWidget {
  const ModeCard({
    super.key,
    required this.label,
    required this.description,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.focusNode,
  });

  final String label;
  final String description;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    return AppFocusSurface(
      onTap: onTap,
      selected: selected,
      color: colors.card,
      selectedColor: colors.sel,
      borderColor: colors.border,
      selectedBorderColor: colors.accent,
      borderWidth: 2,
      borderRadius: 10,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      semanticsLabel: '$label. $description',
      focusNode: focusNode,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                size: 20,
                color: selected ? colors.accent : colors.text,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  softWrap: true,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: selected ? colors.accent : colors.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            description,
            softWrap: true,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
          ),
        ],
      ),
    );
  }
}

/// Material icon for each engine mode (replacing the emoji-only icons of the Tk app).
IconData modeCardIcon(String mode) {
  return switch (mode) {
    'standard' => Icons.assignment_outlined,
    'timed' => Icons.timer_outlined,
    'practice' => Icons.track_changes_outlined,
    'sequential' => Icons.menu_book_outlined,
    'endless' => Icons.all_inclusive,
    'survival' => Icons.favorite_border,
    _ => Icons.quiz_outlined,
  };
}
