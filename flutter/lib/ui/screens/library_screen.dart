import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../controllers/exam_flow_controller.dart';
import '../../controllers/library_controller.dart';
import '../../core/result.dart';
import '../../data/models/db_models.dart';
import '../../data/models/open_data.dart';
import '../../pdf/question_bank.dart';
import '../../services/export/json_exporter.dart';
import '../../services/library_service.dart';
import '../../services/task_service.dart';
import '../dialogs/category_dialog.dart';
import '../dialogs/confirm_dialogs.dart';
import '../dialogs/text_prompt_dialog.dart';
import '../shell/app_shell.dart';
import '../shell/navigation_destinations.dart';
import '../strings.dart';
import '../theme/app_colors.dart';
import '../widgets/app_card.dart';
import '../widgets/app_chip.dart';
import '../widgets/app_search_field.dart';
import '../widgets/empty_state.dart';
import '../widgets/page_body.dart';
import '../widgets/section_heading.dart';
import 'import_feedback.dart';

/// PDF Library (`ui/library_screen.py::LibraryScreen`).
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, this.args});

  final LibraryArgs? args;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  LibraryController? _controller;
  bool _unavailable = false;
  bool _adding = false;
  final TextEditingController _searchController = TextEditingController();
  Timer? _addTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null || _unavailable) return;
    final state = AppScope.read(context);
    final db = state.database;
    final library = state.library;
    final imports = state.importService;
    final picker = state.filePicker;
    if (db == null || library == null || imports == null || picker == null) {
      _unavailable = true;
      return;
    }
    final controller = LibraryController(
      db: db,
      library: library,
      imports: imports,
      filePicker: picker,
    );
    _controller = controller;
    unawaited(controller.load());
    final args = widget.args ?? const LibraryArgs();
    if (args.add) {
      _addTimer = Timer(const Duration(milliseconds: 150), () {
        if (mounted) unawaited(_add());
      });
    }
  }

  @override
  void dispose() {
    _addTimer?.cancel();
    _controller?.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      return const ShellScaffold(
        destination: AppDestination.library,
        child: PageBody(
          child: SectionHeading(
            title: AppStrings.pdfLibraryTitle,
            subtitle: AppStrings.librarySubtitle,
          ),
        ),
      );
    }
    return ShellScaffold(
      destination: AppDestination.library,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          if (controller.loading &&
              controller.rows.isEmpty &&
              !controller.hasAny) {
            return const PageBody(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              ),
            );
          }
          return PageBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeading(
                  title: AppStrings.pdfLibraryTitle,
                  subtitle: AppStrings.librarySubtitle,
                ),
                _buildToolbar(context, controller),
                const SizedBox(height: 14),
                if (controller.error != null)
                  AppCard(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            controller.error!,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton(
                          onPressed: controller.load,
                          child: const Text(AppStrings.ok),
                        ),
                      ],
                    ),
                  ),
                _buildBody(context, controller),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildToolbar(BuildContext context, LibraryController controller) {
    final search = AppSearchField(
      key: const ValueKey('library-search'),
      controller: _searchController,
      hintText: AppStrings.searchHint,
      label: AppStrings.librarySearchLabel,
      onChanged: controller.setSearch,
    );
    final dropdown = _CategoryDropdown(controller: controller);
    final buttons = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        FilledButton(
          key: const ValueKey('library-add'),
          onPressed: _adding ? null : _add,
          child: const Text(AppStrings.addPdfs),
        ),
        OutlinedButton(
          key: const ValueKey('library-categories'),
          onPressed: () => _manageCategories(controller),
          child: const Text(AppStrings.categoriesEllipsis),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 820) {
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              buttons,
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    AppStrings.librarySearchLabel,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: context.colors.muted),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(width: 240, child: search),
                ],
              ),
              SizedBox(width: 230, child: dropdown),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            buttons,
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  AppStrings.librarySearchLabel,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: context.colors.muted),
                ),
                const SizedBox(width: 8),
                Expanded(child: search),
              ],
            ),
            const SizedBox(height: 10),
            dropdown,
          ],
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, LibraryController controller) {
    if (controller.rows.isEmpty) {
      if (controller.hasAny) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: EmptyState(
            icon: Icons.search,
            title: AppStrings.nothingMatchesTitle,
            message: AppStrings.nothingMatchesMessage,
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: EmptyState(
          icon: Icons.menu_book_outlined,
          title: AppStrings.emptyLibraryTitle,
          message: AppStrings.libraryEmptyMessage,
          actionLabel: AppStrings.addPdfs,
          onAction: _adding ? null : _add,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (controller.showsRecent) _buildRecent(context, controller),
        for (final pdf in controller.rows) _buildRow(context, controller, pdf),
      ],
    );
  }

  Widget _buildRecent(BuildContext context, LibraryController controller) {
    return AppCard(
      key: const ValueKey('library-recent'),
      margin: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppStrings.recentlyOpened,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final pdf in controller.recent)
                OutlinedButton(
                  key: ValueKey('library-recent-${pdf.id}'),
                  onPressed: () => _start(pdf),
                  child: Text(
                    AppStrings.recentPdfButton(pdf.name),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRow(
    BuildContext context,
    LibraryController controller,
    PdfRow pdf,
  ) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final status = AppScope.read(context).library?.status(pdf) ?? 'missing';
    final statusText = switch (status) {
      'ok' => AppStrings.statusOk,
      'missing' => AppStrings.statusMissing,
      _ => AppStrings.statusModified,
    };
    final statusColor = switch (status) {
      'ok' => colors.okb,
      'missing' => colors.badb,
      _ => colors.warn,
    };
    final lastRaw = (pdf.lastOpened ?? '').replaceAll('T', ' ');
    final last = lastRaw.isEmpty ? AppStrings.lastNever : _first(lastRaw, 16);
    final meta = AppStrings.libraryMeta(
      pdf.qCount,
      AppStrings.fileSize(pdf.size),
      last,
    );
    final missing = status == 'missing';
    final actions = <Widget>[
      FilledButton(
        key: ValueKey('library-start-${pdf.id}'),
        onPressed: missing ? null : () => _start(pdf),
        child: const Text(AppStrings.newExamButton),
      ),
      OutlinedButton(
        key: ValueKey('library-rename-${pdf.id}'),
        onPressed: () => _rename(controller, pdf),
        child: const Text(AppStrings.rename),
      ),
      _CategoryMenuButton(controller: controller, pdf: pdf),
      if (missing)
        FilledButton(
          key: ValueKey('library-locate-${pdf.id}'),
          onPressed: () => _locate(controller, pdf),
          child: const Text(AppStrings.locateFile),
        )
      else
        OutlinedButton(
          key: ValueKey('library-reread-${pdf.id}'),
          onPressed: () => _reread(controller, pdf),
          child: const Text(AppStrings.reread),
        ),
      OutlinedButton(
        key: ValueKey('library-export-${pdf.id}'),
        onPressed: () => _exportJson(controller, pdf),
        child: const Text(AppStrings.exportJson),
      ),
      OutlinedButton(
        key: ValueKey('library-remove-${pdf.id}'),
        style: destructiveButtonStyle(context),
        onPressed: () => _remove(controller, pdf),
        child: const Text(AppStrings.remove),
      ),
    ];
    return AppCard(
      key: ValueKey('library-row-${pdf.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                pdf.name,
                style: theme.textTheme.titleMedium,
                softWrap: true,
              ),
              if ((pdf.category ?? '').isNotEmpty) AppChip(pdf.category!),
              Text(
                statusText,
                key: ValueKey('library-status-${pdf.id}'),
                style: theme.textTheme.bodySmall?.copyWith(color: statusColor),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            meta,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
          ),
          const SizedBox(height: 2),
          Text(
            pdf.path,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
            softWrap: true,
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: actions),
        ],
      ),
    );
  }

  static String _first(String text, int max) {
    final runes = text.runes.toList();
    if (runes.length <= max) return text;
    return String.fromCharCodes(runes.take(max));
  }

  // ------------------------------------------------------------ actions
  void _start(PdfRow pdf) {
    Navigator.of(context)
        .pushReplacementNamed(AppRoutes.setup, arguments: {'pdf_id': pdf.id});
  }

  Future<void> _add() async {
    final controller = _controller;
    if (controller == null || _adding) return;
    setState(() => _adding = true);
    try {
      final paths = await controller.filePicker.pickPdfPaths();
      if (paths.isEmpty) return;
      final outcome = await controller.importPaths(paths);
      if (!mounted) return;
      await showImportOutcome(context, outcome);
      if (!mounted) return;
      await controller.refresh();
    } on TaskBusyException catch (e) {
      if (mounted) showAppToast(context, e.message);
    } catch (e) {
      if (mounted) {
        await showAppMessageDialog(
          context,
          title: AppStrings.importTitle,
          message: appErrorText(e),
          kind: AppMessageKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<void> _rename(LibraryController controller, PdfRow pdf) async {
    final name = await showRenamePdfDialog(context, currentName: pdf.name);
    if (name == null || !mounted) return;
    await controller.rename(pdf, name);
  }

  Future<void> _manageCategories(LibraryController controller) async {
    final db = controller.db;
    await showCategoryDialog(
      context,
      load: () async {
        final cats = await db.categoriesDao.listCategories();
        return [
          for (final c in cats)
            CategoryItem(id: c.id, name: c.name, count: c.count),
        ];
      },
      add: (name) async {
        await db.categoriesDao.addCategory(name);
      },
      rename: (id, name) async {
        await db.categoriesDao.renameCategory(id, name);
      },
      delete: (id) async {
        await db.categoriesDao.deleteCategory(id);
      },
      onChanged: () {
        unawaited(controller.manageCategoriesChanged());
      },
    );
  }

  Future<void> _reread(LibraryController controller, PdfRow pdf) async {
    final state = AppScope.read(context);
    final library = state.library!;
    final tasks = state.tasks;
    final TaskHandle<({QuestionBank bank, ReconcileReport report})> handle;
    try {
      handle = tasks.start<({QuestionBank bank, ReconcileReport report})>(
        label: AppStrings.rereadLabel(pdf.name),
        work: (progress) async {
          final data = library.prepare(
            pdf.path,
            known: null,
            progress: (f, t) => progress(f, t),
            useCache: false,
          );
          final opened = await library.completeOpen(pdf.id, data);
          return (bank: opened.bank, report: opened.report);
        },
      );
    } on TaskBusyException catch (e) {
      showAppToast(context, e.message);
      return;
    }
    try {
      final result = await handle.future;
      if (!mounted) return;
      final report = result.report;
      final numbers = result.bank.numbers.length;
      final msg = describeReport(report);
      await showAppMessageDialog(
        context,
        title: pdf.name,
        message: msg.isEmpty ? AppStrings.rereadDone(numbers) : msg,
      );
      if (mounted) await controller.refresh();
    } on CancelledError {
      return;
    } catch (e) {
      if (!mounted) return;
      await showAppMessageDialog(
        context,
        title: AppStrings.rereadFailed,
        message: appErrorText(e),
        kind: AppMessageKind.error,
      );
    }
  }

  Future<void> _locate(LibraryController controller, PdfRow pdf) async {
    final state = AppScope.read(context);
    final paths = await state.filePicker?.pickPdfPaths() ?? const [];
    if (paths.isEmpty || !mounted) return;
    final path = paths.first;
    final library = state.library!;
    final tasks = state.tasks;
    final TaskHandle<OpenData> handle;
    try {
      handle = tasks.start<OpenData>(
        label: AppStrings.locateChecking,
        work: (progress) {
          return library.prepare(path, progress: (f, t) => progress(f, t));
        },
      );
    } on TaskBusyException catch (e) {
      showAppToast(context, e.message);
      return;
    }
    try {
      final data = await handle.future;
      if (!mounted) return;
      ReconcileReport report;
      try {
        report = await library.relink(pdf.id, path, data);
      } on ValueError catch (e) {
        if (!mounted) return;
        await showAppMessageDialog(
          context,
          title: AppStrings.locateFileTitle,
          message: e.message,
          kind: AppMessageKind.warning,
        );
        return;
      }
      if (!mounted) return;
      final msg = describeReport(report);
      await showAppMessageDialog(
        context,
        title: pdf.name,
        message: msg.isEmpty ? AppStrings.locateFoundAgain : msg,
      );
      if (mounted) await controller.refresh();
    } on CancelledError {
      return;
    } catch (e) {
      if (!mounted) return;
      await showAppMessageDialog(
        context,
        title: AppStrings.locateFileTitle,
        message: appErrorText(e),
        kind: AppMessageKind.error,
      );
    }
  }

  Future<void> _exportJson(LibraryController controller, PdfRow pdf) async {
    final state = AppScope.read(context);
    final savePicker = state.fileSavePicker;
    if (savePicker == null) return;
    final suggested = '${pdf.name}.json'.replaceAll('/', '-');
    final path = await savePicker.pickSavePath(
      title: AppStrings.exportJsonTitle,
      suggestedName: suggested,
      typeLabel: AppStrings.exportJsonType,
      extensions: const ['json'],
      defaultExtension: 'json',
    );
    if (path == null || path.isEmpty || !mounted) return;
    final flow = state.examFlow;
    if (flow == null) return;
    final QuestionBank openedBank;
    try {
      final result = await flow.openBank(pdf.id);
      openedBank = result.bank;
      if (result.noticeMessage != null && mounted) {
        await showAppMessageDialog(
          context,
          title: result.noticeTitle ?? AppStrings.changedPdfTitle(pdf.name),
          message: result.noticeMessage!,
        );
      }
    } catch (e) {
      if (!mounted) return;
      final gone =
          e is DatabaseError && e.message == AppStrings.pdfNotInLibrary;
      await showAppMessageDialog(
        context,
        title: gone
            ? AppStrings.pdfLibraryTitle
            : AppStrings.cannotOpenPdf(pdf.name),
        message: appErrorText(e),
        kind: AppMessageKind.error,
      );
      return;
    }
    if (!mounted) return;
    try {
      final qstates = await controller.db.qStateDao.qstates(pdf.id);
      final n = await exportBankJson(
        path,
        openedBank,
        pdf.name,
        qstates: qstates,
      );
      if (!mounted) return;
      showAppToast(context, AppStrings.exportedQuestions(n, p.basename(path)));
    } catch (e) {
      if (!mounted) return;
      await showAppMessageDialog(
        context,
        title: AppStrings.exportTitle,
        message: AppStrings.exportWriteError(e),
        kind: AppMessageKind.error,
      );
    }
  }

  Future<void> _remove(LibraryController controller, PdfRow pdf) async {
    final ok = await showAppConfirmDialog(
      context,
      title: AppStrings.removeFromLibraryTitle,
      message: AppStrings.removeFromLibraryMessage(pdf.name),
      confirmLabel: AppStrings.remove,
      destructive: true,
    );
    if (!ok || !mounted) return;
    await controller.remove(pdf);
  }
}

class _CategoryDropdown extends StatelessWidget {
  const _CategoryDropdown({required this.controller});

  final LibraryController controller;

  @override
  Widget build(BuildContext context) {
    final filter = controller.categoryFilter;
    final value = filter ?? -1;
    return KeyedSubtree(
      key: const ValueKey('library-category'),
      child: DropdownButtonFormField<int>(
        key: ValueKey(
          'library-category-$value-${controller.categories.length}',
        ),
        initialValue: value,
        isExpanded: true,
        itemHeight: 48,
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          constraints: BoxConstraints(minHeight: 48),
        ),
        items: [
          const DropdownMenuItem<int>(
            value: -1,
            child: Text(
              AppStrings.allCategories,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const DropdownMenuItem<int>(
            value: 0,
            child: Text(
              AppStrings.uncategorised,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          for (final c in controller.categories)
            DropdownMenuItem<int>(
              value: c.id,
              child: Text(c.name, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) =>
            controller.setCategoryFilter(v == null || v < 0 ? null : v),
      ),
    );
  }
}

class _CategoryMenuButton extends StatelessWidget {
  const _CategoryMenuButton({required this.controller, required this.pdf});

  final LibraryController controller;
  final PdfRow pdf;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<int>(
      key: ValueKey('library-category-menu-${pdf.id}'),
      tooltip: AppStrings.categoryButton,
      padding: EdgeInsets.zero,
      onSelected: (value) async {
        if (value == -2) {
          await _newCategory(context);
        } else {
          await controller.setCategory(pdf, value < 0 ? null : value);
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem<int>(value: -1, child: Text(AppStrings.noCategory)),
        for (final c in controller.categories)
          PopupMenuItem<int>(value: c.id, child: Text(c.name)),
        const PopupMenuDivider(),
        const PopupMenuItem<int>(
          value: -2,
          child: Text(AppStrings.newCategoryMenu),
        ),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.colors.border),
          ),
          child: const Text(AppStrings.categoryButton),
        ),
      ),
    );
  }

  Future<void> _newCategory(BuildContext context) async {
    final name = await showTextPromptDialog(
      context,
      title: AppStrings.newCategoryTitle,
      label: AppStrings.newCategoryPrompt,
    );
    if (name == null || name.isEmpty || !context.mounted) return;
    try {
      await controller.newCategoryFor(pdf, name);
    } on ValueError catch (e) {
      if (!context.mounted) return;
      await showAppMessageDialog(
        context,
        title: AppStrings.categoryErrorTitle,
        message: e.message,
        kind: AppMessageKind.warning,
      );
    }
    await controller.refresh();
  }
}
