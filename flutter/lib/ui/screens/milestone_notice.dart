import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../widgets/app_card.dart';

/// Shown on screens that are wired into routing during M0 but whose feature content is built in
/// a later milestone (M5-M9). It makes the unfinished state visible instead of faking features.
class MilestoneNotice extends StatelessWidget {
  const MilestoneNotice({
    super.key,
    required this.milestone,
    required this.summary,
  });

  final String milestone;
  final String summary;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.construction_outlined, color: colors.muted),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Screen route is active in M0. $summary Implemented in $milestone.',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: colors.muted),
            ),
          ),
        ],
      ),
    );
  }
}
