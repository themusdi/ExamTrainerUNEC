/// JSON question-bank export, port of `export.export_bank_json`.
library;

import 'dart:convert';
import 'dart:io';

import '../../core/formatters.dart';
import '../../data/models/db_models.dart';
import '../../pdf/question_bank.dart';

String _pyBool(bool v) => v ? 'true' : 'false';

/// Python `json.dump(..., ensure_ascii=False, indent=2)` compatible pretty
/// printer. Produces `": "` separators and `[]` / `{}` for empty containers.
String pythonJsonPretty(Object? value) {
  final buf = StringBuffer();
  void write(Object? v, int depth) {
    if (v == null) {
      buf.write('null');
    } else if (v is bool) {
      buf.write(_pyBool(v));
    } else if (v is num) {
      if (v is double && !v.isFinite) {
        buf.write('NaN');
      } else {
        buf.write(v);
      }
    } else if (v is String) {
      buf.write(jsonEncode(v));
    } else if (v is List) {
      if (v.isEmpty) {
        buf.write('[]');
        return;
      }
      buf.write('[\n');
      final pad = '  ' * (depth + 1);
      for (var i = 0; i < v.length; i++) {
        buf.write(pad);
        write(v[i], depth + 1);
        if (i != v.length - 1) buf.write(',');
        buf.write('\n');
      }
      buf.write('${'  ' * depth}]');
    } else if (v is Map) {
      if (v.isEmpty) {
        buf.write('{}');
        return;
      }
      buf.write('{\n');
      final pad = '  ' * (depth + 1);
      final entries = v.entries.toList();
      for (var i = 0; i < entries.length; i++) {
        buf.write(pad);
        buf.write(jsonEncode(entries[i].key.toString()));
        buf.write(': ');
        write(entries[i].value, depth + 1);
        if (i != entries.length - 1) buf.write(',');
        buf.write('\n');
      }
      buf.write('${'  ' * depth}}');
    } else {
      buf.write(jsonEncode(v.toString()));
    }
  }

  write(value, 0);
  return buf.toString();
}

/// Text content of every question (pictures are only counted, not embedded).
Map<String, Object?> bankJsonData(
  QuestionBank bank,
  String name, {
  Map<int, QStateRow>? qstates,
  DateTime? now,
}) {
  final qs = <Map<String, Object?>>[];
  for (final n in bank.numbers) {
    final d = bank.plain(n);
    final st = qstates?[n];
    if (st != null) {
      d['user'] = {
        'favorite': st.favorite != 0,
        'difficult': st.difficult != 0,
        'marked': st.marked != 0,
        'note': st.note,
        'times_wrong': st.timesWrong,
        'times_correct': st.timesCorrect,
      };
    }
    qs.add(d);
  }
  return {
    'source': name,
    'exported': isoLocalSeconds(now),
    'question_count': qs.length,
    'questions': qs,
  };
}

/// Writes the bank JSON atomically (`path.tmp` then rename). Returns count.
Future<int> exportBankJson(
  String path,
  QuestionBank bank,
  String name, {
  Map<int, QStateRow>? qstates,
  DateTime? now,
}) async {
  final data = bankJsonData(bank, name, qstates: qstates, now: now);
  final tmp = '$path.tmp';
  await File(tmp)
      .writeAsString(pythonJsonPretty(data), encoding: utf8, flush: true);
  await File(tmp).rename(path);
  return (data['question_count']! as int);
}
