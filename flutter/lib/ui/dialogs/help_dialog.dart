import 'package:material_ui/material_ui.dart';

import '../strings.dart';
import '../theme/app_colors.dart';
import '../widgets/app_badge.dart';
import 'adaptive_dialog.dart';
import 'help_content.dart';

bool _helpVisible = false;

/// Opens the "How to use" guide once (single instance, like `App.show_help` in Tk).
/// Phones get a full-screen dialog, tablets/desktop a clamped 760x680 dialog
/// (RESPONSIVE_UI_SPEC.md section 2.10).
Future<void> showHelpDialog(BuildContext context) {
  if (_helpVisible) return Future<void>.value();
  final size = MediaQuery.sizeOf(context);
  final fullScreen = size.width < 600 || size.height < 480;
  _helpVisible = true;
  final future = showAppDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _HelpLifecycle(
      onDisposed: () => _helpVisible = false,
      child: HelpDialog(fullScreen: fullScreen),
    ),
  );
  return future.whenComplete(() => _helpVisible = false);
}

class _HelpLifecycle extends StatefulWidget {
  const _HelpLifecycle({required this.child, required this.onDisposed});

  final Widget child;
  final VoidCallback onDisposed;

  @override
  State<_HelpLifecycle> createState() => _HelpLifecycleState();
}

class _HelpLifecycleState extends State<_HelpLifecycle> {
  @override
  void dispose() {
    widget.onDisposed();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The Help dialog content. Exposed separately so widget/golden tests can pump it directly.
class HelpDialog extends StatelessWidget {
  const HelpDialog({super.key, this.fullScreen = false});

  final bool fullScreen;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: AppDialogFrame(
        title: AppStrings.helpTitle,
        fullScreen: fullScreen,
        width: 760,
        height: 680,
        titleStyle: Theme.of(context).textTheme.headlineSmall,
        bodyPadding: EdgeInsets.zero,
        actions: [
          FilledButton(
            key: const ValueKey('help-got-it'),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(AppStrings.gotIt),
          ),
        ],
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                Tab(text: AppStrings.gettingStarted),
                Tab(text: AppStrings.keyboardAndMouse),
                Tab(text: AppStrings.tips),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [_GettingStartedTab(), _KeyboardTab(), _TipsTab()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScrollTab extends StatefulWidget {
  const _ScrollTab({required this.child});
  final Widget child;

  @override
  State<_ScrollTab> createState() => _ScrollTabState();
}

class _ScrollTabState extends State<_ScrollTab>
    with AutomaticKeepAliveClientMixin<_ScrollTab> {
  final ScrollController _scrollController = ScrollController();

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scrollbar(
      controller: _scrollController,
      child: SingleChildScrollView(
        controller: _scrollController,
        primary: false,
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
        child: widget.child,
      ),
    );
  }
}

class _GettingStartedTab extends StatelessWidget {
  const _GettingStartedTab();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    return _ScrollTab(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < helpSteps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppBadge('${i + 1}'),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          helpSteps[i].title,
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          helpSteps[i].text,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _KeyboardTab extends StatelessWidget {
  const _KeyboardTab();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _ScrollTab(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final section in helpKeySections) ...[
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 6),
              child: Text(section.title, style: theme.textTheme.titleMedium),
            ),
            for (final row in section.rows) _KeyRow(row: row),
          ],
        ],
      ),
    );
  }
}

class _KeyRow extends StatelessWidget {
  const _KeyRow({required this.row});
  final HelpKeyRow row;

  Widget _chips() {
    final sep = row.keys.first == 'Ctrl'
        ? '+'
        : (row.keys.every((k) => k.length == 1) ? '' : 'or');
    final children = <Widget>[];
    for (var i = 0; i < row.keys.length; i++) {
      if (i > 0) {
        if (sep.isNotEmpty) {
          children.add(_KeySeparator(text: sep));
        } else {
          children.add(const SizedBox(width: 4));
        }
      }
      children.add(_KeyChip(label: row.keys[i]));
    }
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: children,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Text(
      row.description,
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: colors.text),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 480) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [_chips(), const SizedBox(height: 4), text],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 2, child: _chips()),
              const SizedBox(width: 12),
              Expanded(flex: 5, child: text),
            ],
          );
        },
      ),
    );
  }
}

class _KeySeparator extends StatelessWidget {
  const _KeySeparator({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: context.colors.muted),
    );
  }
}

class _KeyChip extends StatelessWidget {
  const _KeyChip({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: colors.sel,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: colors.border),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: colors.accent),
      ),
    );
  }
}

class _TipsTab extends StatelessWidget {
  const _TipsTab();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    return _ScrollTab(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final tip in helpTips)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lightbulb_outline, size: 20, color: colors.muted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tip,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
