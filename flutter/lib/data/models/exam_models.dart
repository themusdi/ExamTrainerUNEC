/// Exam configuration and running-session logic, ported from `exam_engine.py`.
library;

import 'dart:convert';
import 'dart:math';

import '../../core/python_json.dart';
import '../../core/result.dart';
import '../../pdf/pdf_parser.dart' show parseRanges;
import '../../pdf/question_bank.dart';

const Map<String, Map<String, String>> modes = {
  'standard': {
    'label': 'Standard',
    'icon': '📝',
    'desc': 'Random questions. Answers are checked when you finish.',
  },
  'timed': {
    'label': 'Timed',
    'icon': '⏳',
    'desc': 'Like Standard, but the whole exam has a time limit.',
  },
  'practice': {
    'label': 'Practice',
    'icon': '🎯',
    'desc': 'Right / wrong is shown immediately after each answer.',
  },
  'sequential': {
    'label': 'Sequential',
    'icon': '📖',
    'desc': 'Questions appear in their original order.',
  },
  'endless': {
    'label': 'Endless',
    'icon': '♾',
    'desc': 'Keeps serving new questions from the pool - no repeats until the pool is empty.',
  },
  'survival': {
    'label': 'Survival',
    'icon': '❤',
    'desc':
        'Immediate feedback. The session ends after the first wrong answer.',
  },
};

const List<String> modeOrder = [
  'standard',
  'timed',
  'practice',
  'sequential',
  'endless',
  'survival',
];

const List<String> feedbackModes = ['practice', 'survival'];
const List<String> dynamicModes = ['endless', 'survival'];

String modeLabel(String mode) {
  final info = modes[mode];
  if (info != null) return info['label']!;
  // Python `mode.title()`: capitalise every letter after a non-letter.
  final out = StringBuffer();
  var previousWasLetter = false;
  for (final rune in mode.runes) {
    final ch = String.fromCharCode(rune);
    final isLetter = RegExp(r'[A-Za-z]').hasMatch(ch);
    if (isLetter) {
      out.write(previousWasLetter ? ch.toLowerCase() : ch.toUpperCase());
    } else {
      out.write(ch);
    }
    previousWasLetter = isLetter;
  }
  return out.toString();
}

/// '1,5-61' -> sorted existing question numbers and unknown tokens.
({List<int> ids, List<String> bad}) buildPool(
  QuestionBank bank,
  String? rangeText,
) {
  final text = (rangeText ?? '').trim();
  if (text.isEmpty) return (ids: List<int>.of(bank.numbers), bad: const []);
  return parseRanges(text, bank.numbers.toSet());
}

int _intOr(Object? v, int fallback) {
  if (v == null) return fallback;
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? fallback;
  return fallback;
}

int? _intOrNull(Object? v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v);
  return null;
}

double? _doubleOrNull(Object? v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v);
  return null;
}

bool _truthy(Object? v) {
  if (v == null) return false;
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) return v.isNotEmpty;
  return true;
}

class ExamConfig {
  ExamConfig({
    this.pdfId,
    this.mode = 'standard',
    List<int>? pool,
    this.count = 30,
    this.shuffleOptions = false,
    this.timeLimitMin,
    this.lives = 1,
    this.revision = false,
    this.source = 'pool',
    this.sourceLabel = '',
  }) : pool = pool ?? <int>[];

  int? pdfId;
  String mode;
  List<int> pool;
  int count; // 0 = everything in the pool
  bool shuffleOptions;
  double? timeLimitMin; // timed mode
  int lives; // survival mode
  bool revision;
  String source;
  String sourceLabel;

  Map<String, Object?> toDict() => {
    'pdf_id': pdfId,
    'mode': mode,
    'pool': pool,
    'count': count,
    'shuffle_options': shuffleOptions,
    'time_limit_min': timeLimitMin,
    'lives': lives,
    'revision': revision,
    'source': source,
    'source_label': sourceLabel,
  };

  factory ExamConfig.fromDict(Object? raw) {
    final d = raw is Map ? raw : const <Object?, Object?>{};
    return ExamConfig(
      pdfId: _intOrNull(d['pdf_id']),
      mode: d['mode']?.toString() ?? 'standard',
      pool: d['pool'] is List
          ? [
              for (final n in d['pool'] as List)
                if (_intOrNull(n) != null) _intOrNull(n)!,
            ]
          : <int>[],
      count: _intOr(d['count'], 30),
      shuffleOptions: _truthy(d['shuffle_options']),
      timeLimitMin: _doubleOrNull(d['time_limit_min']),
      lives: _intOr(d['lives'], 1),
      revision: _truthy(d['revision']),
      source: d['source']?.toString() ?? 'pool',
      sourceLabel: d['source_label']?.toString() ?? '',
    );
  }

  ExamConfig copy() => ExamConfig.fromDict(toDict());
}

/// One running (or reviewed) exam. `ans[i]` is the ORIGINAL option index.
class Session {
  Session({
    required this.bank,
    required this.config,
    required List<int> ids,
    List<List<int>>? order,
    List<int?>? ans,
    List<int>? flags,
    List<int>? remaining,
    double elapsed = 0.0,
    String? startedAt,
    double Function()? monotonic,
    DateTime Function()? clock,
    Random? rng,
  }) : ids = List<int>.of(ids),
       _rng = rng ?? _defaultRng,
       order =
           order ??
           [
             for (final n in ids)
               _optOrderFor(bank, config, n, rng ?? _defaultRng),
           ],
       ans = ans ?? List<int?>.filled(ids.length, null, growable: true),
       flags = {...?flags},
       remaining = List<int>.of(remaining ?? const []),
       lives = max(1, config.lives),
       _base = elapsed.toDouble(),
       _monotonic = monotonic ?? _defaultMonotonic,
       _clock = clock ?? DateTime.now {
    this.startedAt = startedAt ?? isoSeconds(_clock());
  }

  static final Random _defaultRng = Random();
  static double _defaultMonotonic() =>
      DateTime.now().microsecondsSinceEpoch / 1000000.0;

  static String isoSeconds(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.year.toString().padLeft(4, '0')}-${two(t.month)}-${two(t.day)}'
        'T${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }

  static List<int> _optOrderFor(
    QuestionBank bank,
    ExamConfig config,
    int num,
    Random rng,
  ) {
    final idx = List<int>.generate(bank.q[num]!.opts.length, (i) => i);
    if (config.shuffleOptions) idx.shuffle(rng);
    return idx;
  }

  final QuestionBank bank;
  ExamConfig config;
  String get mode => config.mode;
  final List<int> ids;
  List<List<int>> order;
  List<int?> ans;
  Set<int> flags;
  List<int> remaining;
  int lives;
  int visitedMax = 0;
  late String startedAt;
  double _base;
  double? _t;
  bool finalized = false;
  int missing = 0;
  final double Function() _monotonic;
  final DateTime Function() _clock;
  final Random _rng;

  // ---------------------------------------------------------------- creation
  static Session create(
    QuestionBank bank,
    ExamConfig config, {
    Iterable<int> markedNumbers = const [],
    Random? rng,
    double Function()? monotonic,
    DateTime Function()? clock,
  }) {
    final random = rng ?? Random();
    final pool = <int>[];
    for (final n in config.pool) {
      if (!pool.contains(n) && bank.q.containsKey(n)) pool.add(n);
    }
    if (pool.isEmpty) {
      throw const ValueError('The question pool is empty.');
    }
    var count = config.count != 0 && config.count > 0
        ? config.count
        : pool.length;
    if (count > pool.length) count = pool.length;
    final dynamicMode = config.mode;
    var remaining = <int>[];
    late List<int> ids;
    if (dynamicMode == 'sequential') {
      final sorted = List<int>.of(pool)..sort();
      ids = sorted.sublist(0, count);
    } else if (dynamicMode == 'endless') {
      final shuffled = List<int>.of(pool)..shuffle(random);
      remaining = shuffled.reversed.toList();
      ids = [remaining.removeLast()];
    } else {
      // random sample without replacement
      final copy = List<int>.of(pool);
      final picked = <int>[];
      for (var i = 0; i < count; i++) {
        picked.add(copy.removeAt(random.nextInt(copy.length)));
      }
      ids = picked;
    }
    final marked = markedNumbers.toSet();
    final s = Session(
      bank: bank,
      config: config,
      ids: ids,
      remaining: remaining,
      flags: [
        for (var i = 0; i < ids.length; i++)
          if (marked.contains(ids[i])) i,
      ],
      monotonic: monotonic,
      clock: clock,
      rng: random,
    );
    s.resume();
    return s;
  }

  // ---------------------------------------------------------------- clock
  void resume() {
    _t ??= _monotonic();
  }

  void pause() {
    final t = _t;
    if (t != null) {
      _base += _monotonic() - t;
      _t = null;
    }
  }

  double elapsed() {
    final t = _t;
    return _base + (t != null ? _monotonic() - t : 0.0);
  }

  double? timeLimit() {
    if (mode == 'timed' &&
        config.timeLimitMin != null &&
        config.timeLimitMin != 0) {
      return config.timeLimitMin! * 60;
    }
    return null;
  }

  double? timeLeft() {
    final lim = timeLimit();
    if (lim == null) return null;
    final left = lim - elapsed();
    return left < 0 ? 0.0 : left;
  }

  bool timeUp() {
    final left = timeLeft();
    return left != null && left <= 0;
  }

  // ---------------------------------------------------------------- answering
  bool get feedback => feedbackModes.contains(mode);

  bool locked(int i) => feedback && ans[i] != null;

  bool answer(int i, int oi) {
    if (locked(i) || finalized) return false;
    ans[i] = (ans[i] == oi && !feedback) ? null : oi;
    return true;
  }

  bool isCorrect(int i) {
    final a = ans[i];
    return a != null && bank.q[ids[i]]!.opts[a].correct;
  }

  int score() => [
    for (var i = 0; i < ids.length; i++)
      if (isCorrect(i)) 1,
  ].fold<int>(0, (a, b) => a + b);

  int answered() => ans.where((a) => a != null).length;

  int unanswered() => ids.length - answered();

  int wrong() => answered() - score();

  double percent() => ids.isEmpty ? 0.0 : score() / ids.length * 100;

  String status(int i) {
    if (ans[i] == null) return 'skipped';
    return isCorrect(i) ? 'correct' : 'wrong';
  }

  List<int> wrongIds() => [
    for (var i = 0; i < ids.length; i++)
      if (!isCorrect(i)) ids[i],
  ];

  bool get gameOver => mode == 'survival' && wrong() >= lives;

  bool get poolExhausted => mode == 'endless' && remaining.isEmpty;

  void visit(int i) {
    if (i > visitedMax) visitedMax = i;
  }

  bool extend() {
    if (mode != 'endless' || remaining.isEmpty) return false;
    final n = remaining.removeLast();
    ids.add(n);
    order.add(_optOrderFor(bank, config, n, _rng));
    ans.add(null);
    return true;
  }

  // ---------------------------------------------------------------- finishing
  void finalize() {
    if (finalized) return;
    pause();
    if (dynamicModes.contains(mode)) {
      var keep = visitedMax + 1;
      for (var i = 0; i < ans.length; i++) {
        if (ans[i] != null && i + 1 > keep) keep = i + 1;
      }
      if (keep > ids.length) keep = ids.length;
      if (keep < ids.length) {
        ids.removeRange(keep, ids.length);
        order.removeRange(keep, order.length);
        ans.removeRange(keep, ans.length);
      }
      flags = flags.where((f) => f < keep).toSet();
    }
    finalized = true;
  }

  SessionSummary summary() {
    final n = ids.length;
    final c = score();
    final u = unanswered();
    return SessionSummary(
      n: n,
      correct: c,
      unanswered: u,
      wrong: n - c - u,
      percent: percent(),
      duration: elapsed(),
    );
  }

  List<Map<String, Object?>> results() => [
    for (var i = 0; i < ids.length; i++)
      {
        'num': ids[i],
        'fp': bank.fp(ids[i]),
        'status': status(i),
        'flagged': flags.contains(i),
      },
  ];

  List<Map<String, Object?>> answerRecords() => [
    for (var i = 0; i < ids.length; i++)
      {
        'pos': i,
        'qnum': ids[i],
        'fp': bank.fp(ids[i]),
        'chosen': ans[i],
        'correct': isCorrect(i),
        'flagged': flags.contains(i),
        'opt_order': List<int>.of(order[i]),
      },
  ];

  Map<String, Object?> examRecord(String pdfName) {
    final s = summary();
    final cfg = Map<String, Object?>.of(config.toDict())..remove('pool');
    return {
      'pdf_id': config.pdfId,
      'pdf_name': pdfName,
      'mode': mode,
      'kind': config.revision ? 'revision' : 'exam',
      'source': config.source,
      'started_at': startedAt,
      'finished_at': isoSeconds(_clock()),
      'n_questions': s.n,
      'correct': s.correct,
      'wrong': s.wrong,
      'unanswered': s.unanswered,
      'score': _roundTo(s.percent, 2),
      'duration': _roundTo(s.duration, 1),
      'config': pythonJsonEncode(cfg),
    };
  }

  // ---------------------------------------------------------------- crash recovery
  Map<String, Object?> toState() => {
    'pdf_id': config.pdfId,
    'config': config.toDict(),
    'ids': List<int>.of(ids),
    'order': [for (final o in order) List<int>.of(o)],
    'ans': List<int?>.of(ans),
    'flags': flags.toList()..sort(),
    'remaining': List<int>.of(remaining),
    'elapsed': elapsed(),
    'started_at': startedAt,
    'cur': visitedMax,
  };

  static Session fromState(QuestionBank bank, Map<String, Object?> state) {
    final cfg = ExamConfig.fromDict(state['config']);
    final stateIds = (state['ids'] as List)
        .map((e) => (e as num).toInt())
        .toList();
    final stateOrder = (state['order'] as List)
        .map((o) => (o as List).map((e) => (e as num).toInt()).toList())
        .toList();
    final stateAns = (state['ans'] as List)
        .map((e) => e == null ? null : (e as num).toInt())
        .toList();
    final keep = <int>[];
    for (var i = 0; i < stateIds.length; i++) {
      final n = stateIds[i];
      final question = bank.q[n];
      if (question == null) continue;
      final sortedOrder = List<int>.of(stateOrder[i])..sort();
      final expected = List<int>.generate(question.opts.length, (i) => i);
      if (_listEquals(sortedOrder, expected)) keep.add(i);
    }
    if (keep.isEmpty) {
      throw const ValueError(
        'None of the questions of the interrupted exam exist any more.',
      );
    }
    final remap = {
      for (var newIndex = 0; newIndex < keep.length; newIndex++)
        keep[newIndex]: newIndex,
    };
    final stateFlags = (state['flags'] as List?) ?? const [];
    final remaining = ((state['remaining'] as List?) ?? const [])
        .map((e) => (e as num).toInt())
        .where(bank.q.containsKey)
        .toList();
    final s = Session(
      bank: bank,
      config: cfg,
      ids: [for (final old in keep) stateIds[old]],
      order: [for (final old in keep) List<int>.of(stateOrder[old])],
      ans: [for (final old in keep) stateAns[old]],
      flags: [
        for (final f in stateFlags)
          if (remap.containsKey(f.toInt())) remap[f.toInt()]!,
      ],
      remaining: remaining,
      elapsed: _doubleOrNull(state['elapsed']) ?? 0.0,
      startedAt: state['started_at']?.toString(),
    );
    s.visitedMax = min(
      _intOr(state['cur'], 0),
      s.ids.isNotEmpty ? s.ids.length - 1 : 0,
    );
    s.resume();
    return s;
  }

  static Session fromRecord(
    QuestionBank bank,
    Map<String, Object?> examRow,
    List<Map<String, Object?>> answerRows,
  ) {
    Object? decoded;
    try {
      decoded = jsonDecode(examRow['config']?.toString() ?? '{}');
    } on FormatException catch (e) {
      throw ValueError('Invalid exam config: ${e.message}');
    }
    final cfg = ExamConfig.fromDict(decoded);
    cfg.mode = examRow['mode']! as String;
    final ids = <int>[];
    final order = <List<int>>[];
    final ans = <int?>[];
    final flags = <int>{};
    var missing = 0;
    for (final r in answerRows) {
      final fp = r['fp']?.toString();
      int? qNumber = (fp != null && fp.isNotEmpty) ? bank.numForFp(fp) : null;
      final qnum = (r['qnum'] as num?)?.toInt();
      if (qNumber == null &&
          qnum != null &&
          bank.q.containsKey(qnum) &&
          (fp == null || fp.isEmpty)) {
        qNumber = qnum;
      }
      if (qNumber == null) {
        missing++;
        continue;
      }
      final nOpts = bank.q[qNumber]!.opts.length;
      Object? o;
      try {
        o = jsonDecode(r['opt_order']?.toString() ?? 'null');
      } on FormatException {
        o = null;
      }
      List<int> optOrder;
      if (o is List &&
          o.every((e) => e is num) &&
          _listEquals(
            (o.map((e) => (e as num).toInt()).toList()..sort()),
            List<int>.generate(nOpts, (i) => i),
          )) {
        optOrder = o.map((e) => (e as num).toInt()).toList();
      } else {
        optOrder = List<int>.generate(nOpts, (i) => i);
      }
      int? ch = _intOrNull(r['chosen']);
      if (ch != null && !(ch >= 0 && ch < nOpts)) ch = null;
      if (_truthy(r['flagged'])) flags.add(ids.length);
      ids.add(qNumber);
      order.add(optOrder);
      ans.add(ch);
    }
    final s = Session(
      bank: bank,
      config: cfg,
      ids: ids,
      order: order,
      ans: ans,
      flags: flags.toList(),
      elapsed: _doubleOrNull(examRow['duration']) ?? 0.0,
      startedAt: examRow['started_at']?.toString(),
    );
    s.finalized = true;
    s.missing = missing;
    return s;
  }
}

class SessionSummary {
  const SessionSummary({
    required this.n,
    required this.correct,
    required this.unanswered,
    required this.wrong,
    required this.percent,
    required this.duration,
  });

  final int n;
  final int correct;
  final int unanswered;
  final int wrong;
  final double percent;
  final double duration;

  Map<String, Object?> toMap() => {
    'n': n,
    'correct': correct,
    'unanswered': unanswered,
    'wrong': wrong,
    'percent': percent,
    'duration': duration,
  };
}

/// Config for "retry the wrong / unanswered ones" (a revision session).
ExamConfig retryConfig(Session session, {bool? shuffle}) {
  final ids = session.wrongIds();
  final mode =
      const [
        'standard',
        'timed',
        'practice',
        'sequential',
      ].contains(session.mode)
      ? session.mode
      : 'standard';
  return ExamConfig(
    pdfId: session.config.pdfId,
    mode: mode,
    pool: ids,
    count: ids.length,
    shuffleOptions: shuffle ?? session.config.shuffleOptions,
    timeLimitMin: mode == 'timed' ? session.config.timeLimitMin : null,
    revision: true,
    source: 'retry',
    sourceLabel: 'Wrong / unanswered questions',
  );
}

bool _listEquals(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

double _roundTo(double value, int digits) {
  final text = value.toStringAsFixed(digits);
  return double.parse(text);
}
