/// State and actions for the PDF Library screen (`ui/library_screen.py`).
///
/// The controller owns the list query (category filter + debounced search), categories and
/// the row actions that do not need dialogs. Dialogs and the save/open file pickers stay in
/// the screen and call these methods.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/database.dart';
import '../data/models/db_models.dart';
import '../services/import_service.dart';
import '../services/library_service.dart';

/// Route arguments for the Library screen. `add: true` opens the file picker right away
/// (Python `LibraryScreen.kw['add']`).
class LibraryArgs {
  const LibraryArgs({this.add = false});

  final bool add;

  static LibraryArgs fromObject(Object? raw) {
    if (raw is LibraryArgs) return raw;
    if (raw is Map) return LibraryArgs(add: raw['add'] == true);
    if (raw is bool) return LibraryArgs(add: raw);
    return const LibraryArgs();
  }
}

class LibraryController extends ChangeNotifier {
  LibraryController({
    required this.db,
    required this.library,
    required this.imports,
    required this.filePicker,
  });

  final AppDatabase db;
  final LibraryService library;
  final PdfImportService imports;
  final PdfFilePicker filePicker;

  bool _loading = true;
  bool get loading => _loading;

  String? _error;
  String? get error => _error;

  List<CategoryRow> _categories = const [];
  List<CategoryRow> get categories => _categories;

  List<PdfRow> _rows = const [];
  List<PdfRow> get rows => _rows;

  List<PdfRow> _recent = const [];
  List<PdfRow> get recent => _recent;

  bool _hasAny = false;
  bool get hasAny => _hasAny;

  String _search = '';
  String get search => _search;

  /// `null` = all categories, `0` = uncategorised, otherwise a category id.
  int? _categoryFilter;
  int? get categoryFilter => _categoryFilter;

  Timer? _searchTimer;
  bool _disposed = false;

  bool get showsRecent =>
      _recent.isNotEmpty && _search.trim().isEmpty && _categoryFilter == null;

  @override
  void dispose() {
    _disposed = true;
    _searchTimer?.cancel();
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Loads categories, the filtered rows and the recently opened list.
  Future<void> load() async {
    _loading = true;
    _error = null;
    _notify();
    try {
      await _read();
    } catch (e) {
      _error = e.toString();
    }
    _loading = false;
    _notify();
  }

  Future<void> _read() async {
    _categories = await db.categoriesDao.listCategories();
    final all = await db.pdfDao.listPdfs();
    _hasAny = all.isNotEmpty;
    final filtered = await db.pdfDao.listPdfs(
      categoryId: _categoryFilter,
      search: _search.trim().isEmpty ? null : _search.trim(),
    );
    _rows = filtered;
    if (_search.trim().isEmpty && _categoryFilter == null) {
      _recent = await db.pdfDao.recentPdfs(limit: 4);
    } else {
      _recent = const [];
    }
  }

  Future<void> refresh() async {
    try {
      await _read();
    } catch (e) {
      _error = e.toString();
    }
    _notify();
  }

  /// Updates the search text and re-queries after the 250 ms debounce (Python `_schedule_list`).
  void setSearch(String text) {
    _search = text;
    _notify();
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 250), () async {
      await refresh();
    });
  }

  Future<void> setSearchNow(String text) async {
    _search = text;
    _searchTimer?.cancel();
    await refresh();
  }

  Future<void> setCategoryFilter(int? value) async {
    _categoryFilter = value;
    _notify();
    await refresh();
  }

  /// Resets a filter whose category was deleted while the dialog was open.
  Future<void> manageCategoriesChanged() async {
    await refresh();
    final filter = _categoryFilter;
    if (filter != null &&
        filter > 0 &&
        !_categories.any((c) => c.id == filter)) {
      _categoryFilter = null;
      await refresh();
    }
  }

  // ------------------------------------------------------------ row actions
  Future<void> rename(PdfRow pdf, String rawName) async {
    final name = rawName.trim();
    if (name.isEmpty) return;
    final clipped = name.length > 120 ? name.substring(0, 120) : name;
    await db.pdfDao.updatePdf(pdf.id, name: clipped);
    library.forget(pdf.id);
    await refresh();
  }

  Future<void> setCategory(PdfRow pdf, int? categoryId) async {
    await db.pdfDao.updatePdf(pdf.id, categoryId: categoryId);
    await refresh();
  }

  /// Adds a category and assigns it to [pdf]. A [ValueError] from the DAO propagates so the
  /// screen can show the `Category` warning, exactly like Python.
  Future<void> newCategoryFor(PdfRow pdf, String name) async {
    final cid = await db.categoriesDao.addCategory(name);
    await db.pdfDao.updatePdf(pdf.id, categoryId: cid);
    await refresh();
  }

  Future<void> remove(PdfRow pdf) async {
    await db.pdfDao.removePdf(pdf.id);
    library.forget(pdf.id);
    await refresh();
  }

  /// Imports picked files. Files land in the active category filter when one is selected
  /// (`LibraryScreen.add`: `category_id=self._cat_filter() or None`).
  Future<ImportOutcome> importPaths(List<String> paths) async {
    final filter = _categoryFilter;
    final categoryId = filter != null && filter > 0 ? filter : null;
    return imports.importPaths(paths, categoryId: categoryId);
  }
}
