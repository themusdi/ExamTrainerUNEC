import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'app_card.dart';

/// Number tile used on Home, Results and Statistics (mirrors `ui/widgets.py::stat_card`).
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.value,
    required this.caption,
    this.color,
    this.sub,
  });

  final String value;
  final String caption;
  final Color? color;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: theme.textTheme.displaySmall?.copyWith(
              color: color ?? colors.accent,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            caption,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
          ),
          if (sub != null) ...[
            const SizedBox(height: 2),
            Text(
              sub!,
              style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
            ),
          ],
        ],
      ),
    );
  }
}
