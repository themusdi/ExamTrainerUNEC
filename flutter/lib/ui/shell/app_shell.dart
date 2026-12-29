import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../controllers/task_controller.dart';
import '../dialogs/help_dialog.dart';
import '../strings.dart';
import '../theme/app_colors.dart';
import '../widgets/app_focus_ring.dart';
import 'navigation_destinations.dart';
import 'task_progress_strip.dart';

enum _PhoneAction { help, theme, fullscreen }

/// Responsive application chrome (RESPONSIVE_UI_SPEC.md section 1.9):
/// * W1/W2 phones and short W3 windows (H1): bottom navigation bar with 4 destinations + More
///   sheet; header actions collapse into an overflow menu.
/// * W3/W4 (600..1199 dp, not short): navigation rail with all 8 labelled destinations.
/// * W5/W6 (>= 1200 dp): fixed sidebar with all 8 labelled destinations and a header with Help,
///   theme and fullscreen controls.
///
/// Every destination always has a visible text label. The app-level task progress strip sits
/// below the content, above the phone navigation bar.
class AppShell extends StatelessWidget {
  const AppShell({
    super.key,
    required this.destination,
    this.title,
    required this.onNavigate,
    required this.onToggleTheme,
    required this.onHelp,
    this.onToggleFullscreen,
    this.tasks,
    required this.child,
  });

  /// Selected destination. Null for screens outside the eight navigation entries
  /// (Results), where no entry is highlighted.
  final AppDestination? destination;

  /// Optional app-bar title override (Results).
  final String? title;
  final ValueChanged<AppDestination> onNavigate;
  final VoidCallback onToggleTheme;
  final VoidCallback onHelp;
  final VoidCallback? onToggleFullscreen;
  final TaskController? tasks;
  final Widget child;

  static const double phoneBreakpoint = 600;
  static const double desktopBreakpoint = 1200;
  static const double railMinHeight = 480;
  static const double sidebarWidth = 232;

  /// Key of the rail container (the standard or the short-height scrollable rail).
  static const Key railKey = ValueKey<String>('app-rail');

  static bool usesBottomBar(double width, double height) =>
      width < phoneBreakpoint || (width < 840 && height < railMinHeight);

  static bool usesRail(double width, double height) =>
      width >= phoneBreakpoint &&
      width < desktopBreakpoint &&
      !usesBottomBar(width, height);

  static bool usesSidebar(double width) => width >= desktopBreakpoint;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    if (usesBottomBar(size.width, size.height)) {
      return _buildPhone(context);
    }
    if (usesRail(size.width, size.height)) {
      return _buildRail(context, size);
    }
    return _buildDesktop(context);
  }

  Widget? _taskStrip() {
    final controller = tasks;
    if (controller == null) return null;
    return TaskProgressStrip(controller: controller);
  }

  // ------------------------------------------------------------------ phone (bottom bar)
  Widget _buildPhone(BuildContext context) {
    final dest = destination;
    final info = dest == null ? null : destinationInfo(dest);
    final colors = context.colors;
    const primary = primaryPhoneDestinations;
    final primaryIndex = dest == null ? -1 : primary.indexOf(dest);
    final inMore = primaryIndex < 0;
    final selectedIndex = inMore ? primary.length : primaryIndex;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 54,
        title: Text(title ?? info?.label ?? AppStrings.appName),
        actions: [
          PopupMenuButton<_PhoneAction>(
            tooltip: 'More actions',
            icon: const Icon(Icons.more_vert),
            onSelected: (action) {
              switch (action) {
                case _PhoneAction.help:
                  onHelp();
                case _PhoneAction.theme:
                  onToggleTheme();
                case _PhoneAction.fullscreen:
                  onToggleFullscreen?.call();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem<_PhoneAction>(
                value: _PhoneAction.help,
                height: 48,
                child: _MenuActionRow(
                  icon: Icons.help_outline,
                  label: AppStrings.helpMenuLabel,
                ),
              ),
              PopupMenuItem<_PhoneAction>(
                value: _PhoneAction.theme,
                height: 48,
                child: _MenuActionRow(
                  icon: colors.brightness == Brightness.dark
                      ? Icons.light_mode
                      : Icons.dark_mode,
                  label: AppStrings.themeMenuLabel,
                ),
              ),
              const PopupMenuItem<_PhoneAction>(
                value: _PhoneAction.fullscreen,
                height: 48,
                child: _MenuActionRow(
                  icon: Icons.fullscreen,
                  label: AppStrings.fullscreenMenuLabel,
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(child: child),
          ?_taskStrip(),
        ],
      ),
      bottomNavigationBar: _buildPhoneBar(
        context,
        colors,
        selectedIndex,
        inMore,
      ),
    );
  }

  Widget _buildPhoneBar(
    BuildContext context,
    AppColors colors,
    int selectedIndex,
    bool inMore,
  ) {
    const primary = primaryPhoneDestinations;
    final bar = NavigationBar(
      backgroundColor: colors.side,
      selectedIndex: selectedIndex,
      onDestinationSelected: (i) {
        if (i < primary.length) {
          onNavigate(primary[i]);
        } else {
          _showMoreSheet(context);
        }
      },
      destinations: [
        for (final id in primary)
          NavigationDestination(
            icon: Icon(destinationInfo(id).icon),
            selectedIcon: Icon(destinationInfo(id).selectedIcon),
            label: destinationInfo(id).shortLabel,
            tooltip: destinationInfo(id).label,
          ),
        NavigationDestination(
          icon: Icon(inMore ? Icons.more : Icons.more_horiz),
          selectedIcon: const Icon(Icons.more),
          label: AppStrings.more,
          tooltip: AppStrings.moreTooltip,
        ),
      ],
    );
    if (destination != null) return bar;
    // No destination is selected on Results: hide the selection indicator and keep
    // every label neutral so the bar does not suggest an active page.
    final theme = Theme.of(context);
    return NavigationBarTheme(
      data: theme.navigationBarTheme.copyWith(
        indicatorColor: Colors.transparent,
        iconTheme: WidgetStatePropertyAll(
          IconThemeData(color: colors.muted, size: 22),
        ),
        labelTextStyle: WidgetStatePropertyAll(
          theme.textTheme.bodySmall?.copyWith(color: colors.muted),
        ),
      ),
      child: bar,
    );
  }

  Future<void> _showMoreSheet(BuildContext context) {
    final colors = context.colors;
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: colors.card,
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                  child: Text(
                    AppStrings.more,
                    style: Theme.of(sheetContext).textTheme.titleMedium,
                  ),
                ),
                for (final id in moreDestinations)
                  ListTile(
                    leading: Icon(destinationInfo(id).icon, color: colors.text),
                    title: Text(destinationInfo(id).label),
                    selected: id == destination,
                    selectedTileColor: colors.sel,
                    selectedColor: colors.accent,
                    minTileHeight: 48,
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      onNavigate(id);
                    },
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------------ tablet / narrow desktop (rail)
  Widget _buildRail(BuildContext context, Size size) {
    final colors = context.colors;
    final extended = size.width >= 840;
    final dest = destination;
    final info = dest == null ? null : destinationInfo(dest);
    // A short window (H1) cannot fit 8 NavigationRail destinations; use a scrollable rail
    // with the same icon + label entries so all destinations stay reachable.
    final scrollRail = size.height < 660;
    final Widget rail = scrollRail
        ? _ScrollableRail(
            destination: destination,
            extended: extended,
            onNavigate: onNavigate,
          )
        : Material(
            color: colors.side,
            child: SafeArea(
              top: false,
              right: false,
              child: NavigationRail(
                backgroundColor: colors.side,
                selectedIndex: destination?.index,
                extended: extended,
                minWidth: 72,
                minExtendedWidth: 192,
                labelType: extended
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.all,
                groupAlignment: -0.9,
                onDestinationSelected: (i) =>
                    onNavigate(AppDestination.values[i]),
                destinations: [
                  for (final d in appDestinations)
                    NavigationRailDestination(
                      icon: Icon(d.icon),
                      selectedIcon: Icon(d.selectedIcon),
                      label: Text(d.shortLabel),
                    ),
                ],
              ),
            ),
          );
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 54,
        title: Text(
          title ??
              (destination == AppDestination.home
                  ? AppStrings.appName
                  : info?.label ?? AppStrings.appName),
        ),
        actions: [
          IconButton(
            tooltip: AppStrings.helpTooltip,
            icon: const Icon(Icons.help_outline),
            onPressed: onHelp,
          ),
          IconButton(
            tooltip: AppStrings.themeTooltip,
            icon: Icon(
              colors.brightness == Brightness.dark
                  ? Icons.light_mode
                  : Icons.dark_mode,
            ),
            onPressed: onToggleTheme,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                KeyedSubtree(key: AppShell.railKey, child: rail),
                VerticalDivider(width: 1, color: colors.border),
                Expanded(child: child),
              ],
            ),
          ),
          ?_taskStrip(),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ desktop (header + sidebar)
  Widget _buildDesktop(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _DesktopHeader(
              onToggleTheme: onToggleTheme,
              onHelp: onHelp,
              onToggleFullscreen: onToggleFullscreen,
            ),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Sidebar(destination: destination, onNavigate: onNavigate),
                  VerticalDivider(width: 1, color: colors.border),
                  Expanded(child: child),
                ],
              ),
            ),
            ?_taskStrip(),
          ],
        ),
      ),
    );
  }
}

/// Scrollable navigation rail for short windows (H1), where the Material NavigationRail
/// would overflow vertically. It keeps icon + visible text labels for all 8 destinations.
class _ScrollableRail extends StatefulWidget {
  const _ScrollableRail({
    required this.destination,
    required this.extended,
    required this.onNavigate,
  });

  final AppDestination? destination;
  final bool extended;
  final ValueChanged<AppDestination> onNavigate;

  @override
  State<_ScrollableRail> createState() => _ScrollableRailState();
}

class _ScrollableRailState extends State<_ScrollableRail> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final width = widget.extended ? 192.0 : 84.0;
    return Material(
      color: colors.side,
      child: SizedBox(
        width: width,
        child: SafeArea(
          top: false,
          right: false,
          child: Scrollbar(
            controller: _scrollController,
            child: SingleChildScrollView(
              controller: _scrollController,
              primary: false,
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final d in appDestinations)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: _ScrollRailItem(
                        info: d,
                        selected: d.id == widget.destination,
                        extended: widget.extended,
                        onTap: () => widget.onNavigate(d.id),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScrollRailItem extends StatelessWidget {
  const _ScrollRailItem({
    required this.info,
    required this.selected,
    required this.extended,
    required this.onTap,
  });

  final DestinationInfo info;
  final bool selected;
  final bool extended;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final content = extended
        ? Row(
            children: [
              Icon(
                selected ? info.selectedIcon : info.icon,
                size: 20,
                color: selected ? colors.accent : colors.text,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  info.shortLabel,
                  softWrap: true,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: selected ? colors.accent : colors.text,
                  ),
                ),
              ),
            ],
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected ? info.selectedIcon : info.icon,
                size: 22,
                color: selected ? colors.accent : colors.text,
              ),
              const SizedBox(height: 2),
              Text(
                info.shortLabel,
                textAlign: TextAlign.center,
                softWrap: true,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: selected ? colors.accent : colors.text,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ],
          );
    return AppFocusSurface(
      onTap: onTap,
      selected: selected,
      selectedColor: colors.sel,
      color: Colors.transparent,
      borderColor: Colors.transparent,
      selectedBorderColor: Colors.transparent,
      borderWidth: 0,
      borderRadius: 12,
      minHeight: 48,
      padding: EdgeInsets.symmetric(horizontal: extended ? 12 : 4, vertical: 8),
      semanticsLabel: info.label,
      child: content,
    );
  }
}

class _MenuActionRow extends StatelessWidget {
  const _MenuActionRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      children: [
        Icon(icon, size: 20, color: colors.text),
        const SizedBox(width: 12),
        Flexible(child: Text(label)),
      ],
    );
  }
}

class _DesktopHeader extends StatelessWidget {
  const _DesktopHeader({
    required this.onToggleTheme,
    required this.onHelp,
    required this.onToggleFullscreen,
  });
  final VoidCallback onToggleTheme;
  final VoidCallback onHelp;
  final VoidCallback? onToggleFullscreen;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      constraints: const BoxConstraints(minHeight: 54),
      color: colors.header,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      child: Row(
        children: [
          Icon(Icons.edit_document, color: colors.onFill, size: 22),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Text(
              AppStrings.appName,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: colors.onFill),
            ),
          ),
          const SizedBox(width: 12),
          // The action area is bounded so that at 2x text the buttons wrap inside the
          // header instead of overflowing the row.
          Flexible(
            flex: 4,
            child: Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _HeaderAction(
                    icon: Icons.fullscreen,
                    label: AppStrings.fullscreenDesktopLabel,
                    onPressed: onToggleFullscreen,
                  ),
                  _HeaderAction(
                    icon: Icons.help_outline,
                    label: AppStrings.helpDesktopLabel,
                    onPressed: onHelp,
                  ),
                  _HeaderAction(
                    icon: colors.brightness == Brightness.dark
                        ? Icons.light_mode
                        : Icons.dark_mode,
                    label: AppStrings.themeDesktopLabel,
                    onPressed: onToggleTheme,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderAction extends StatelessWidget {
  const _HeaderAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: label,
      child: TextButton(
        onPressed: onPressed,
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) return colors.chip;
            if (states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.pressed)) {
              return colors.accentFill;
            }
            return colors.chip;
          }),
          foregroundColor: WidgetStatePropertyAll(colors.onFill),
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return BorderSide(color: colors.onFill, width: 2.5);
            }
            return BorderSide.none;
          }),
          minimumSize: const WidgetStatePropertyAll(Size(0, 36)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          textStyle: WidgetStatePropertyAll(
            theme.textTheme.labelLarge?.copyWith(color: colors.onFill),
          ),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: colors.onFill),
            const SizedBox(width: 6),
            Text(label),
          ],
        ),
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.destination, required this.onNavigate});
  final AppDestination? destination;
  final ValueChanged<AppDestination> onNavigate;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: AppShell.sidebarWidth,
      color: colors.side,
      child: Scrollbar(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final d in appDestinations)
                _SidebarItem(
                  info: d,
                  selected: d.id == destination,
                  onTap: () => onNavigate(d.id),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarItem extends StatefulWidget {
  const _SidebarItem({
    required this.info,
    required this.selected,
    required this.onTap,
  });

  final DestinationInfo info;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_SidebarItem> createState() => _SidebarItemState();
}

class _SidebarItemState extends State<_SidebarItem> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final selected = widget.selected;
    final textColor = selected ? colors.accent : colors.text;
    return Semantics(
      button: true,
      selected: selected,
      label: widget.info.label,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
        child: Material(
          color: selected ? colors.sideSel : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            onTap: widget.onTap,
            onFocusChange: (f) => setState(() => _focused = f),
            borderRadius: BorderRadius.circular(8),
            hoverColor: colors.hover,
            focusColor: Colors.transparent,
            child: Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _focused ? colors.focus : Colors.transparent,
                  width: 2,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    selected ? widget.info.selectedIcon : widget.info.icon,
                    size: 20,
                    color: textColor,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.info.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(color: textColor),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Wraps a top-level screen with the adaptive shell and handles navigation and the Android
/// back button (back returns to Home from any other destination).
class ShellScaffold extends StatelessWidget {
  const ShellScaffold({
    super.key,
    required this.destination,
    this.title,
    required this.child,
  });

  final AppDestination? destination;
  final String? title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    void go(AppDestination id) {
      if (id == destination) return;
      Navigator.of(context).pushReplacementNamed(destinationInfo(id).route);
    }

    return PopScope<Object?>(
      canPop: destination == AppDestination.home,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          Navigator.of(context).pushReplacementNamed(AppRoutes.home);
        }
      },
      child: AppShell(
        destination: destination,
        title: title,
        onNavigate: go,
        onToggleTheme: state.toggleTheme,
        onHelp: () => showHelpDialog(context),
        onToggleFullscreen: () => unawaited(state.toggleFullscreen()),
        tasks: state.tasks,
        child: child,
      ),
    );
  }
}
