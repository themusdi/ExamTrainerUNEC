import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../strings.dart';
import '../theme/app_colors.dart';
import '../widgets/app_focus_ring.dart';
import '../widgets/empty_state.dart';
import 'adaptive_dialog.dart';
import 'confirm_dialogs.dart';
import 'text_prompt_dialog.dart';

/// One row in the category dialog: name and number of active PDFs.
class CategoryItem {
  const CategoryItem({
    required this.id,
    required this.name,
    required this.count,
  });

  final int id;
  final String name;
  final int count;
}

/// Opens the Categories dialog (D-05) on top of callbacks supplied by the library controller.
Future<void> showCategoryDialog(
  BuildContext context, {
  required FutureOr<List<CategoryItem>> Function() load,
  required FutureOr<void> Function(String name) add,
  required FutureOr<void> Function(int id, String name) rename,
  required FutureOr<void> Function(int id) delete,
  VoidCallback? onChanged,
}) {
  return showAppDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (_) => CategoryDialog(
      load: load,
      add: add,
      rename: rename,
      delete: delete,
      onChanged: onChanged,
    ),
  );
}

/// Dialog for listing, adding, renaming and deleting categories.
///
/// Deleting a category keeps its PDFs (the callback makes them uncategorised), matching
/// `LibraryScreen.CategoryDialog`. Validation errors from the callbacks are shown in a warning
/// dialog with the exact error text (title "Category").
class CategoryDialog extends StatefulWidget {
  const CategoryDialog({
    super.key,
    required this.load,
    required this.add,
    required this.rename,
    required this.delete,
    this.onChanged,
  });

  final FutureOr<List<CategoryItem>> Function() load;
  final FutureOr<void> Function(String name) add;
  final FutureOr<void> Function(int id, String name) rename;
  final FutureOr<void> Function(int id) delete;
  final VoidCallback? onChanged;

  @override
  State<CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<CategoryDialog> {
  List<CategoryItem> _items = const [];
  int? _selectedId;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _reload() async {
    try {
      final items = await Future<List<CategoryItem>>.sync(widget.load);
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
        if (_selectedId != null &&
            !items.any((item) => item.id == _selectedId)) {
          _selectedId = null;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      await showAppMessageDialog(
        context,
        title: AppStrings.categoryErrorTitle,
        message: '$e',
        kind: AppMessageKind.warning,
      );
    }
  }

  Future<void> _changed() async {
    widget.onChanged?.call();
    await _reload();
  }

  Future<void> _attempt(FutureOr<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (!mounted) return;
      await showAppMessageDialog(
        context,
        title: AppStrings.categoryErrorTitle,
        message: '$e',
        kind: AppMessageKind.warning,
      );
    }
    if (mounted) await _changed();
  }

  Future<void> _newCategory() async {
    final name = await showTextPromptDialog(
      context,
      title: AppStrings.newCategoryTitle,
      label: AppStrings.newCategoryPrompt,
    );
    if (name == null || !mounted) return;
    await _attempt(() => widget.add(name));
  }

  Future<void> _renameCategory() async {
    final id = _selectedId;
    final current = _items.where((item) => item.id == id).firstOrNull;
    if (id == null || current == null) return;
    final name = await showTextPromptDialog(
      context,
      title: AppStrings.renameCategoryTitle,
      label: AppStrings.renameCategoryPrompt,
      initialValue: current.name,
    );
    if (name == null || !mounted) return;
    await _attempt(() => widget.rename(id, name));
  }

  Future<void> _deleteCategory() async {
    final id = _selectedId;
    if (id == null) return;
    final ok = await showAppConfirmDialog(
      context,
      title: AppStrings.deleteCategoryTitle,
      message: AppStrings.deleteCategoryMessage,
      confirmLabel: AppStrings.deleteLabel,
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _attempt(() => widget.delete(id));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final fullScreen = dialogIsFullScreen(context);
    final media = MediaQuery.sizeOf(context);
    final selectedId = _selectedId;
    return AppDialogFrame(
      title: AppStrings.categoriesTitle,
      fullScreen: fullScreen,
      width: 420,
      height: fullScreen ? null : math.min(380, media.height - 48),
      bodyPadding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      actions: [
        OutlinedButton(
          onPressed: _newCategory,
          child: const Text(AppStrings.newCategoryEllipsis),
        ),
        OutlinedButton(
          onPressed: selectedId == null ? null : _renameCategory,
          child: const Text(AppStrings.renameCategoryEllipsis),
        ),
        OutlinedButton(
          style: destructiveButtonStyle(context),
          onPressed: selectedId == null ? null : _deleteCategory,
          child: const Text(AppStrings.deleteLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(AppStrings.close),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Category',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.muted,
                    ),
                  ),
                ),
                Text(
                  'PDFs',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.muted,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _items.isEmpty
                ? const EmptyState(
                    icon: Icons.folder_outlined,
                    title: 'No categories yet',
                    message: 'Create a category to group PDFs in the library.',
                  )
                : Scrollbar(
                    child: ListView.separated(
                      itemCount: _items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 6),
                      itemBuilder: (context, index) {
                        final item = _items[index];
                        return _CategoryRow(
                          item: item,
                          selected: item.id == selectedId,
                          onTap: () => setState(() => _selectedId = item.id),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final CategoryItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    return AppFocusSurface(
      onTap: onTap,
      selected: selected,
      color: colors.card,
      borderColor: colors.border,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      semanticsLabel: '${item.name}, ${item.count} PDFs',
      child: Row(
        children: [
          Expanded(
            child: Tooltip(
              message: item.name,
              child: Text(
                item.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${item.count}',
            style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
          ),
        ],
      ),
    );
  }
}
