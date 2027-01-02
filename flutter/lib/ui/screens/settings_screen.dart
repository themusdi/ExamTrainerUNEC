import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/app_state.dart';
import '../../controllers/settings_controller.dart';
import '../../core/config.dart';
import '../../data/models/exam_models.dart';
import '../dialogs/confirm_dialogs.dart';
import '../shell/app_shell.dart';
import '../shell/navigation_destinations.dart';
import '../strings.dart';
import '../theme/app_colors.dart';
import '../widgets/app_card.dart';
import '../widgets/page_body.dart';
import '../widgets/section_heading.dart';

/// Settings (`ui/settings_screen.py`): appearance, exam defaults and data operations.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  SettingsController? _controller;
  final TextEditingController _count = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    final state = AppScope.read(context);
    final controller = SettingsController(state: state);
    _controller = controller;
    _count.text = '${controller.defaultCount}';
  }

  @override
  void dispose() {
    _controller?.dispose();
    _count.dispose();
    super.dispose();
  }

  Future<void> _commitCount() async {
    final controller = _controller;
    if (controller == null) return;
    final ok = await controller.setDefaultCountText(_count.text);
    if (!mounted) return;
    if (!ok) {
      _count.text = '${controller.defaultCount}';
    }
  }

  Future<void> _backup() async {
    await _controller?.backupNow();
  }

  Future<void> _openFolder() async {
    final controller = _controller;
    if (controller == null) return;
    final error = await controller.openDataFolder();
    if (error == null || !mounted) return;
    await showAppMessageDialog(
      context,
      title: AppStrings.settingsFolderTitle,
      message: '${controller.dataDir ?? ''}\n\n($error)',
    );
  }

  Future<void> _openUpdateUrl(String url) async {
    final controller = _controller;
    if (controller == null) return;
    final ok = await controller.openUpdateUrl(url);
    if (ok || !mounted) return;
    await showAppMessageDialog(
      context,
      title: AppStrings.settingsUpdates,
      message: '${AppStrings.settingsOpenDownloadFailed}\n\n$url',
    );
  }

  Future<void> _clearHistory() async {
    final controller = _controller;
    if (controller == null) return;
    final first = await showAppConfirmDialog(
      context,
      title: AppStrings.settingsClearHistoryTitle,
      message: AppStrings.settingsClearHistoryMessage,
      confirmLabel: AppStrings.yes,
      cancelLabel: AppStrings.no,
      destructive: true,
    );
    if (!first || !mounted) return;
    final second = await showAppConfirmDialog(
      context,
      title: AppStrings.settingsClearHistoryTitle,
      message: AppStrings.settingsClearHistoryConfirm,
      confirmLabel: AppStrings.yes,
      cancelLabel: AppStrings.no,
      destructive: true,
    );
    if (!second || !mounted) return;
    await controller.clearHistory();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final controller = _controller;
    return ShellScaffold(
      destination: AppDestination.settings,
      child: AnimatedBuilder(
        animation: controller ?? const AlwaysStoppedAnimation(0),
        builder: (context, _) {
          if (controller == null) return const SizedBox.shrink();
          return PageBody(child: _content(context, state, controller));
        },
      ),
    );
  }

  Widget _content(
    BuildContext context,
    AppState state,
    SettingsController controller,
  ) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final countField = SizedBox(
      width: 130,
      child: Focus(
        onFocusChange: (hasFocus) {
          if (!hasFocus) unawaited(_commitCount());
        },
        child: TextField(
          key: const ValueKey('settings-default-count'),
          controller: _count,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => unawaited(_commitCount()),
          decoration: const InputDecoration(
            isDense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            constraints: BoxConstraints(minHeight: 48),
          ),
        ),
      ),
    );
    final modeField = SizedBox(
      width: 220,
      child: DropdownButtonFormField<String>(
        key: ValueKey('settings-default-mode-${controller.defaultMode}'),
        initialValue: controller.defaultMode,
        isExpanded: true,
        itemHeight: 48,
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          constraints: BoxConstraints(minHeight: 48),
        ),
        items: [
          for (final mode in modeOrder)
            DropdownMenuItem<String>(
              value: mode,
              child: Text(modeLabel(mode), overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (value) {
          if (value != null) unawaited(controller.setDefaultMode(value));
        },
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeading(
          title: AppStrings.settings,
          subtitle: '${AppConfig.appName} ${AppConfig.appVersion}',
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppStrings.settingsAppearance,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    key: const ValueKey('settings-theme-light'),
                    avatar: const Icon(Icons.light_mode_outlined, size: 18),
                    showCheckmark: false,
                    label: const Text(AppStrings.settingsLight),
                    selected: controller.theme == 'light',
                    onSelected: (_) => controller.setTheme('light'),
                  ),
                  ChoiceChip(
                    key: const ValueKey('settings-theme-dark'),
                    avatar: const Icon(Icons.dark_mode_outlined, size: 18),
                    showCheckmark: false,
                    label: const Text(AppStrings.settingsDark),
                    selected: controller.theme == 'dark',
                    onSelected: (_) => controller.setTheme('dark'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    AppStrings.settingsFontSize,
                    style: theme.textTheme.bodyMedium,
                  ),
                  Semantics(
                    label: AppStrings.settingsSmallerText,
                    button: true,
                    child: OutlinedButton(
                      key: const ValueKey('settings-font-dec'),
                      onPressed: state.fontSize > AppConfig.minFontSize
                          ? () => controller.setFontSize(state.fontSize - 1)
                          : null,
                      child: const Text('−'),
                    ),
                  ),
                  Text(
                    '${state.fontSize} pt',
                    style: theme.textTheme.labelLarge,
                  ),
                  Semantics(
                    label: AppStrings.settingsBiggerText,
                    button: true,
                    child: OutlinedButton(
                      key: const ValueKey('settings-font-inc'),
                      onPressed: state.fontSize < AppConfig.maxFontSize
                          ? () => controller.setFontSize(state.fontSize + 1)
                          : null,
                      child: const Text('+'),
                    ),
                  ),
                  Text(
                    AppStrings.settingsFontHint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.muted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppStrings.settingsExams,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              _settingCheckbox(
                context,
                key: 'settings-fullscreen-exams',
                settingKey: 'fullscreen_exams',
                label: AppStrings.settingsFullscreenExams,
                value: controller.fullscreenExams,
              ),
              _settingCheckbox(
                context,
                key: 'settings-confirm-finish',
                settingKey: 'confirm_finish',
                label: AppStrings.settingsConfirmFinish,
                value: controller.confirmFinish,
              ),
              _settingCheckbox(
                context,
                key: 'settings-autosave-sessions',
                settingKey: 'autosave_sessions',
                label: AppStrings.settingsAutosaveSessions,
                value: controller.autosaveSessions,
              ),
              _settingCheckbox(
                context,
                key: 'settings-default-shuffle',
                settingKey: 'default_shuffle',
                label: AppStrings.settingsDefaultShuffle,
                value: controller.defaultShuffle,
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final narrow = constraints.maxWidth < 720;
                  Widget labelled(String label, Widget field) {
                    if (narrow) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label, style: theme.textTheme.bodyMedium),
                          const SizedBox(height: 4),
                          field,
                        ],
                      );
                    }
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(label, style: theme.textTheme.bodyMedium),
                        const SizedBox(width: 10),
                        field,
                      ],
                    );
                  }

                  final mode = labelled(
                    AppStrings.settingsDefaultMode,
                    modeField,
                  );
                  final count = labelled(
                    AppStrings.settingsDefaultCount,
                    countField,
                  );
                  if (narrow) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [mode, const SizedBox(height: 10), count],
                    );
                  }
                  return Wrap(
                    spacing: 24,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [mode, count],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppStrings.settingsYourData,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              SelectableText(
                AppStrings.settingsStoredIn(controller.dataDir ?? ''),
                key: const ValueKey('settings-data-path'),
                style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
              ),
              const SizedBox(height: 4),
              Text(
                AppStrings.settingsDataExplanation,
                style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
                softWrap: true,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    key: const ValueKey('settings-backup'),
                    onPressed: _backup,
                    child: const Text(AppStrings.settingsBackupNow),
                  ),
                  OutlinedButton(
                    key: const ValueKey('settings-open-folder'),
                    onPressed: _openFolder,
                    child: const Text(AppStrings.settingsOpenFolder),
                  ),
                  OutlinedButton(
                    key: const ValueKey('settings-clear-history'),
                    style: destructiveButtonStyle(context),
                    onPressed: _clearHistory,
                    child: const Text(AppStrings.settingsClearHistory),
                  ),
                ],
              ),
              if (controller.statusMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  controller.statusMessage!,
                  key: const ValueKey('settings-data-status'),
                  softWrap: true,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: controller.statusIsError ? colors.badb : colors.okb,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        _updatesCard(context, theme, colors, controller),
      ],
    );
  }

  Widget _updatesCard(
    BuildContext context,
    ThemeData theme,
    AppColors colors,
    SettingsController controller,
  ) {
    final result = controller.updateResult;
    return AppCard(
      key: const ValueKey('settings-updates-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppStrings.settingsUpdates, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            AppStrings.settingsCurrentVersion(controller.currentVersion),
            key: const ValueKey('settings-current-version'),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 4),
          Text(
            AppStrings.settingsUpdatesPrivacy,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
            softWrap: true,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                key: const ValueKey('settings-check-updates'),
                onPressed: controller.checkingUpdates
                    ? null
                    : () => unawaited(controller.checkForUpdates()),
                child: Text(
                  controller.checkingUpdates
                      ? AppStrings.settingsCheckingUpdates
                      : AppStrings.settingsCheckUpdates,
                ),
              ),
            ],
          ),
          if (result != null) ...[
            const SizedBox(height: 8),
            Text(
              result.statusText,
              key: const ValueKey('settings-update-status'),
              softWrap: true,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: result.isError ? colors.badb : colors.okb,
              ),
            ),
            if (result.updateAvailable && result.release != null) ...[
              const SizedBox(height: 4),
              Text(
                AppStrings.settingsAvailableVersion(
                  result.latestVersion!.toString(),
                ),
                key: const ValueKey('settings-available-version'),
                style: theme.textTheme.bodyMedium,
              ),
              if (result.release!.notes.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  AppStrings.settingsReleaseNotes,
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 180),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      result.release!.notes.trim(),
                      key: const ValueKey('settings-update-notes'),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Text(
                result.downloadHint,
                style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
                softWrap: true,
              ),
              if (result.downloadUrl != null)
                OutlinedButton(
                  key: const ValueKey('settings-open-update'),
                  onPressed: () =>
                      unawaited(_openUpdateUrl(result.downloadUrl!)),
                  child: const Text(AppStrings.settingsOpenDownload),
                ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _settingCheckbox(
    BuildContext context, {
    required String key,
    required String settingKey,
    required String label,
    required bool value,
  }) {
    final controller = _controller!;
    return Material(
      type: MaterialType.transparency,
      child: CheckboxListTile(
        key: ValueKey(key),
        value: value,
        onChanged: (next) =>
            unawaited(controller.setBool(settingKey, next ?? false)),
        title: Text(label, softWrap: true),
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.padded,
      ),
    );
  }
}
