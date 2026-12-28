import 'package:material_ui/material_ui.dart';

/// The eight top-level destinations of the app (same order and names as the Tk sidebar).
enum AppDestination {
  home,
  setup,
  revision,
  library,
  bookmarks,
  history,
  stats,
  settings,
}

class DestinationInfo {
  const DestinationInfo({
    required this.id,
    required this.route,
    required this.label,
    required this.shortLabel,
    required this.icon,
    required this.selectedIcon,
  });

  final AppDestination id;
  final String route;
  final String label;

  /// Short label for narrow chrome (navigation rail / bottom bar).
  final String shortLabel;
  final IconData icon;
  final IconData selectedIcon;
}

const List<DestinationInfo> appDestinations = <DestinationInfo>[
  DestinationInfo(
    id: AppDestination.home,
    route: '/home',
    label: 'Home',
    shortLabel: 'Home',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home,
  ),
  DestinationInfo(
    id: AppDestination.setup,
    route: '/setup',
    label: 'New exam',
    shortLabel: 'New exam',
    icon: Icons.play_circle_outline,
    selectedIcon: Icons.play_circle,
  ),
  DestinationInfo(
    id: AppDestination.revision,
    route: '/revision',
    label: 'Revision',
    shortLabel: 'Revision',
    icon: Icons.replay_outlined,
    selectedIcon: Icons.replay,
  ),
  DestinationInfo(
    id: AppDestination.library,
    route: '/library',
    label: 'PDF Library',
    shortLabel: 'Library',
    icon: Icons.library_books_outlined,
    selectedIcon: Icons.library_books,
  ),
  DestinationInfo(
    id: AppDestination.bookmarks,
    route: '/bookmarks',
    label: 'Bookmarks',
    shortLabel: 'Bookmarks',
    icon: Icons.star_border,
    selectedIcon: Icons.star,
  ),
  DestinationInfo(
    id: AppDestination.history,
    route: '/history',
    label: 'History',
    shortLabel: 'History',
    icon: Icons.history,
    selectedIcon: Icons.history,
  ),
  DestinationInfo(
    id: AppDestination.stats,
    route: '/stats',
    label: 'Statistics',
    shortLabel: 'Statistics',
    icon: Icons.bar_chart_outlined,
    selectedIcon: Icons.bar_chart,
  ),
  DestinationInfo(
    id: AppDestination.settings,
    route: '/settings',
    label: 'Settings',
    shortLabel: 'Settings',
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings,
  ),
];

DestinationInfo destinationInfo(AppDestination id) =>
    appDestinations.firstWhere((d) => d.id == id);

/// Destinations reachable directly from the phone bottom bar; the rest live under "More"
/// (RESPONSIVE_UI_SPEC.md section 1.9).
const List<AppDestination> primaryPhoneDestinations = <AppDestination>[
  AppDestination.home,
  AppDestination.setup,
  AppDestination.revision,
  AppDestination.library,
];

const List<AppDestination> moreDestinations = <AppDestination>[
  AppDestination.bookmarks,
  AppDestination.history,
  AppDestination.stats,
  AppDestination.settings,
];
