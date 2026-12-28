/// State and validation for the New exam (Setup) screen (`ui/setup_screen.py`).
///
/// Keeps mode, range/count inputs and the preset across mode switches and rebuilds. Bank loading
/// and the start/resume workflow are delegated to [ExamFlowController]; dialogs are returned as
/// values/callbacks so the validation and settings logic stays unit-testable.
library;

import 'package:flutter/widgets.dart';

import '../data/database.dart';
import '../data/models/db_models.dart';
import '../data/models/exam_models.dart';
import '../pdf/question_bank.dart';
import '../services/settings_service.dart';
import 'exam_flow_controller.dart';

/// Fixed question preset passed from Revision/Bookmarks (Python `SetupScreen.kw['preset']`).
class SetupPreset {
  const SetupPreset({
    required this.pool,
    this.source = 'revision',
    this.sourceLabel = '',
    this.revision = false,
  });

  final List<int> pool;
  final String source;
  final String sourceLabel;
  final bool revision;

  static SetupPreset? fromObject(Object? raw) {
    if (raw is SetupPreset) return raw;
    if (raw is! Map) return null;
    final poolRaw = raw['pool'];
    final pool = <int>[
      if (poolRaw is List)
        for (final value in poolRaw)
          if (value is num) value.toInt(),
    ];
    return SetupPreset(
      pool: pool,
      source: raw['source']?.toString() ?? 'revision',
      sourceLabel: raw['source_label']?.toString() ?? '',
      revision: raw['revision'] == true,
    );
  }
}

/// Optional route arguments for Setup.
class SetupArgs {
  const SetupArgs({this.pdfId, this.mode, this.preset});

  final int? pdfId;
  final String? mode;
  final SetupPreset? preset;

  static SetupArgs fromObject(Object? raw) {
    if (raw is SetupArgs) return raw;
    if (raw is! Map) return const SetupArgs();
    final pdf = raw['pdf_id'];
    final mode = raw['mode'];
    return SetupArgs(
      pdfId: pdf is num ? pdf.toInt() : null,
      mode: mode is String ? mode : null,
      preset: SetupPreset.fromObject(raw['preset']),
    );
  }
}

/// Result of validation: either a warning, or a ready plan with an optional pool-capping info.
class SetupStartCheck {
  const SetupStartCheck._({
    this.ready = false,
    this.warningMessage,
    this.infoMessage,
    this.plan,
  });

  const SetupStartCheck.idle() : this._();
  const SetupStartCheck.warning(String message)
    : this._(warningMessage: message);
  const SetupStartCheck.ready(SetupStartPlan plan, {String? infoMessage})
    : this._(ready: true, plan: plan, infoMessage: infoMessage);

  final bool ready;
  final String? warningMessage;
  final String? infoMessage;
  final SetupStartPlan? plan;
}

class SetupStartPlan {
  const SetupStartPlan({required this.config});

  final ExamConfig config;
}

class SetupController extends ChangeNotifier {
  SetupController({
    required this.db,
    required this.flow,
    this.settings,
    int? pdfId,
    String? mode,
    this.preset,
  }) {
    initializedRange = settings?.lastRange ?? '';
    rangeController = TextEditingController(text: initializedRange);
    countController = TextEditingController(
      text: '${settings?.defaultCount ?? 30}',
    );
    minutesController = TextEditingController(text: '30');
    livesController = TextEditingController(text: '1');
    shuffle = settings?.defaultShuffle ?? false;
    final wantedMode = mode ?? settings?.defaultMode ?? 'standard';
    this.mode = modes.containsKey(wantedMode) ? wantedMode : 'standard';
    _initialPdfId = pdfId ?? settings?.lastPdfId;
    rangeController.addListener(_onRangeChanged);
  }

  final AppDatabase db;
  final ExamFlowController flow;
  final SettingsService? settings;
  final SetupPreset? preset;

  late final String initializedRange;
  late final TextEditingController rangeController;
  late final TextEditingController countController;
  late final TextEditingController minutesController;
  late final TextEditingController livesController;

  int? _initialPdfId;
  bool _initialized = false;
  bool get initialized => _initialized;

  String mode = 'standard';
  bool shuffle = false;

  List<PdfRow> pdfs = [];
  PdfRow? selectedPdf;
  QuestionBank? bank;

  bool loadingBank = false;
  String loadStatus = '';
  bool loadError = false;
  String? lastErrorTitle;
  String? lastErrorMessage;

  List<int> pool = [];
  List<String> badTokens = [];
  String poolFeedback = '';
  bool poolError = false;

  int _loadToken = 0;
  Future<void> Function(String title, String message)? _noticeHandler;
  void Function(String title, String message)? _errorHandler;

  bool get poolFromPreset => preset != null;

  static String pdfLabel(PdfRow p) =>
      '${p.name}   (${p.qCount} questions)'
      '${p.category != null ? '   [${p.category}]' : ''}';

  String get presetPoolLabel {
    final label = preset?.sourceLabel ?? '';
    final shown = label.isEmpty ? 'Selected questions' : label;
    return '$shown  -  ${pool.length} questions';
  }

  @override
  void dispose() {
    rangeController.removeListener(_onRangeChanged);
    rangeController.dispose();
    countController.dispose();
    minutesController.dispose();
    livesController.dispose();
    super.dispose();
  }

  void _onRangeChanged() {
    if (!_initialized || bank == null || poolFromPreset) return;
    updatePool(notify: true);
  }

  /// Loads the PDF list and starts reading the selected PDF.
  ///
  /// Callers may `await` this to get the loaded bank, or call it unawaited while listening to
  /// [loadStatus]/[loadingBank] to show the "Reading the PDF…" state.
  Future<void> init({
    Future<void> Function(String title, String message)? onNotice,
    void Function(String title, String message)? onError,
  }) async {
    _noticeHandler = onNotice;
    _errorHandler = onError;
    pdfs = await db.pdfDao.listPdfs();
    _initialized = true;
    if (pdfs.isEmpty) {
      selectedPdf = null;
      bank = null;
      loadStatus = '';
      notifyListeners();
      return;
    }
    final wanted = _initialPdfId;
    var index = wanted == null ? -1 : pdfs.indexWhere((p) => p.id == wanted);
    if (index < 0) index = 0;
    selectedPdf = pdfs[index];
    bank = null;
    pool = [];
    notifyListeners();
    await _loadSelected(onNotice: onNotice, onError: onError);
  }

  void selectMode(String next) {
    if (!modes.containsKey(next) || next == mode) return;
    mode = next;
    notifyListeners();
  }

  void setShuffle(bool value) {
    if (shuffle == value) return;
    shuffle = value;
    notifyListeners();
  }

  void selectPdf(int? pdfId) {
    if (pdfId == null || selectedPdf?.id == pdfId) return;
    final match = pdfs.where((p) => p.id == pdfId);
    if (match.isEmpty) return;
    selectedPdf = match.first;
    bank = null;
    pool = [];
    badTokens = [];
    poolFeedback = '';
    poolError = false;
    loadError = false;
    notifyListeners();
    // Fire-and-forget; the screen listens for the status change.
    _loadSelected();
  }

  Future<void> _loadSelected({
    Future<void> Function(String title, String message)? onNotice,
    void Function(String title, String message)? onError,
  }) async {
    final pdf = selectedPdf;
    if (pdf == null) return;
    final noticeHandler = onNotice ?? _noticeHandler;
    final errorHandler = onError ?? _errorHandler;
    final token = ++_loadToken;
    bank = null;
    loadingBank = true;
    loadError = false;
    lastErrorTitle = null;
    lastErrorMessage = null;
    loadStatus = 'Reading the PDF…';
    notifyListeners();
    try {
      final opened = await flow.openBank(pdf.id);
      if (token != _loadToken || selectedPdf?.id != pdf.id) return;
      if (opened.noticeMessage != null && noticeHandler != null) {
        await noticeHandler(
          opened.noticeTitle ?? '"${pdf.name}" has changed',
          opened.noticeMessage!,
        );
      }
      if (token != _loadToken || selectedPdf?.id != pdf.id) return;
      bank = opened.bank;
      loadStatus = bank!.numbers.isEmpty
          ? '✔  0 questions'
          : '✔  ${bank!.numbers.length} questions  '
                '(#${bank!.numbers.first} – #${bank!.numbers.last})';
      loadingBank = false;
      _refreshPool();
      notifyListeners();
    } catch (e) {
      if (token != _loadToken || selectedPdf?.id != pdf.id) return;
      loadingBank = false;
      bank = null;
      pool = [];
      badTokens = [];
      poolFeedback = '';
      poolError = false;
      loadError = true;
      loadStatus = '';
      lastErrorTitle = 'Cannot open "${pdf.name}"';
      lastErrorMessage = appErrorText(e);
      notifyListeners();
      errorHandler?.call(lastErrorTitle!, lastErrorMessage!);
    }
  }

  /// Called after Browse/import: reloads the PDF list, selects [pdfId] (or the first PDF when
  /// null/not found, like Python `idx = next(..., 0)`) and reads it.
  Future<void> onPdfsImported(
    int? pdfId, {
    Future<void> Function(String title, String message)? onNotice,
    void Function(String title, String message)? onError,
  }) async {
    if (onNotice != null) _noticeHandler = onNotice;
    if (onError != null) _errorHandler = onError;
    pdfs = await db.pdfDao.listPdfs();
    if (pdfs.isEmpty) {
      selectedPdf = null;
      bank = null;
      notifyListeners();
      return;
    }
    var index = pdfId == null ? -1 : pdfs.indexWhere((p) => p.id == pdfId);
    if (index < 0) index = 0;
    selectedPdf = pdfs[index];
    bank = null;
    pool = [];
    loadError = false;
    notifyListeners();
    await _loadSelected(onNotice: onNotice, onError: onError);
  }

  void updatePool({bool notify = false}) {
    if (bank == null) {
      pool = [];
      badTokens = [];
      poolFeedback = '';
      poolError = false;
      if (notify) notifyListeners();
      return;
    }
    if (poolFromPreset) {
      pool = [
        for (final n in preset!.pool)
          if (bank!.q.containsKey(n)) n,
      ];
      badTokens = [];
      poolFeedback = '';
      poolError = false;
      if (notify) notifyListeners();
      return;
    }
    final result = buildPool(bank!, rangeController.text);
    pool = result.ids;
    badTokens = result.bad;
    var message = 'Pool: ${pool.length} question${pool.length == 1 ? '' : 's'}';
    if (badTokens.isNotEmpty) {
      final shown = badTokens.take(8).join(', ');
      final more = badTokens.length > 8 ? '…' : '';
      message += '      (not understood / not in file: $shown$more)';
    }
    poolFeedback = message;
    poolError = badTokens.isNotEmpty || pool.isEmpty;
    if (notify) notifyListeners();
  }

  void _refreshPool() => updatePool();

  void useAll() {
    if (bank == null) return;
    countController.text = '${pool.length}';
  }

  /// Applies the Python `SetupScreen.start` validation order and messages.
  SetupStartCheck validateForStart() {
    if (bank == null) return const SetupStartCheck.idle();
    if (pool.isEmpty) {
      return const SetupStartCheck.warning(
        'The question pool is empty - check the question numbers.',
      );
    }
    var count = 0;
    if (mode != 'endless') {
      final parsed = int.tryParse(countController.text.trim());
      if (parsed == null || parsed < 1) {
        return const SetupStartCheck.warning(
          'Please type a whole number (1 or more) for the number of '
          'questions.',
        );
      }
      count = parsed;
    }
    double? minutes;
    if (mode == 'timed') {
      final parsed = double.tryParse(
        minutesController.text.replaceAll(',', '.').trim(),
      );
      if (parsed == null || parsed <= 0) {
        return const SetupStartCheck.warning(
          'Please type the time limit in minutes (a number above 0).',
        );
      }
      minutes = parsed;
    }
    var lives = 1;
    if (mode == 'survival') {
      final parsed = int.tryParse(livesController.text.trim());
      if (parsed == null || parsed < 1 || parsed > 10) {
        return const SetupStartCheck.warning(
          'Lives must be a whole number between 1 and 10.',
        );
      }
      lives = parsed;
    }
    String? infoMessage;
    if (count > pool.length && mode != 'endless') {
      infoMessage =
          'Only ${pool.length} questions in the pool - using all of them.';
      count = pool.length;
    }
    final pre = preset;
    final config = ExamConfig(
      pdfId: bank!.pdfId,
      mode: mode,
      pool: List<int>.of(pool),
      count: count,
      shuffleOptions: shuffle,
      timeLimitMin: minutes,
      lives: lives,
      revision: pre?.revision ?? false,
      source: pre?.source ?? 'pool',
      sourceLabel: pre?.sourceLabel ?? '',
    );
    return SetupStartCheck.ready(
      SetupStartPlan(config: config),
      infoMessage: infoMessage,
    );
  }

  /// Persists the same settings keys/order as Python, just before the guard/start.
  Future<void> persistSettings(SetupStartPlan plan) async {
    final settingsService = settings;
    if (settingsService == null) return;
    final config = plan.config;
    await settingsService.set('last_pdf_id', bank?.pdfId);
    await settingsService.set('default_mode', config.mode);
    await settingsService.set('default_shuffle', config.shuffleOptions);
    if (config.mode != 'endless') {
      await settingsService.set('default_count', config.count);
    }
    if (!poolFromPreset) {
      await settingsService.set('last_range', rangeController.text.trim());
    }
  }
}
