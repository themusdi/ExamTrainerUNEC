/// Formatting helpers. These must produce the same strings as `exam_stats.py` and `export.py`
/// in the Python application (they appear in the UI, CSV exports and PDF reports).
library;

import 'dart:typed_data';

/// Fixed-point formatting with Python's round-half-to-even rule (`format(value, '.Nf')`).
///
/// Dart's `toStringAsFixed` rounds exact ties away from zero (12.5 -> 13), while Python
/// rounds them to the nearest even digit (12.5 -> 12). The exact binary value of the double
/// is decomposed so the decision is identical to Python for every input.
String pyFixed(num value, int digits) {
  final d = value.toDouble();
  if (d.isNaN) return 'nan';
  if (d.isInfinite) return d.isNegative ? '-inf' : 'inf';
  final negative = d.isNegative && d != 0;
  final abs = d.abs();
  final data = ByteData(8)..setFloat64(0, abs);
  final hi = data.getUint32(0);
  final lo = data.getUint32(4);
  final expBits = (hi >> 20) & 0x7FF;
  final fracHi = hi & 0xFFFFF;
  BigInt mantissa;
  int exp;
  if (expBits == 0) {
    mantissa = (BigInt.from(fracHi) << 32) | BigInt.from(lo);
    exp = -1074;
  } else {
    mantissa = (BigInt.from(0x100000 | fracHi) << 32) | BigInt.from(lo);
    exp = expBits - 1075;
  }
  final scaled = mantissa * BigInt.from(10).pow(digits);
  BigInt rounded;
  if (exp >= 0) {
    rounded = scaled << exp;
  } else {
    final denom = BigInt.one << (-exp);
    rounded = scaled ~/ denom;
    final rem = scaled - rounded * denom;
    final twice = rem << 1;
    if (twice > denom || (twice == denom && rounded.isOdd)) {
      rounded += BigInt.one;
    }
  }
  final text = rounded.toString();
  final String out;
  if (digits == 0) {
    out = text;
  } else if (text.length <= digits) {
    out = '0.${'0' * (digits - text.length)}$text';
  } else {
    out =
        '${text.substring(0, text.length - digits)}.'
        '${text.substring(text.length - digits)}';
  }
  return negative ? '-$out' : out;
}

String fmtDuration(num? seconds) {
  final sec = (seconds ?? 0).toInt();
  final h = sec ~/ 3600;
  final rem = sec % 3600;
  final m = rem ~/ 60;
  final s = rem % 60;
  if (h != 0) return '${h}h ${m.toString().padLeft(2, '0')}m';
  return m != 0 ? '${m}m ${s.toString().padLeft(2, '0')}s' : '${s}s';
}

String fmtClock(num? seconds) {
  final sec = (seconds ?? 0).toInt();
  final h = sec ~/ 3600;
  final rem = sec % 3600;
  final m = rem ~/ 60;
  final s = rem % 60;
  final mm = m.toString().padLeft(2, '0');
  final ss = s.toString().padLeft(2, '0');
  return h != 0 ? '$h:$mm:$ss' : '$mm:$ss';
}

String fmtPct(num? value, {int digits = 1}) {
  if (value == null) return '–';
  return '${pyFixed(value, digits)}%';
}

/// `<prefix>-YYYYMMDD-HHMM.<ext>` in local time, matching `export.default_filename`.
String defaultFilename(String prefix, String ext, {DateTime? now}) {
  final t = now ?? DateTime.now();
  String two(int n) => n.toString().padLeft(2, '0');
  final stamp =
      '${t.year.toString().padLeft(4, '0')}${two(t.month)}${two(t.day)}'
      '-${two(t.hour)}${two(t.minute)}';
  return '$prefix-$stamp.$ext';
}

/// ISO-8601 local timestamp with seconds, matching Python `datetime.now().isoformat(timespec='seconds')`.
String isoLocalSeconds([DateTime? time]) {
  final t = time ?? DateTime.now();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.year.toString().padLeft(4, '0')}-${two(t.month)}-${two(t.day)}'
      'T${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
}

/// Replaces the `T` in a stored ISO timestamp with a space and keeps the first [length] characters
/// (the UI shows `str(finished_at).replace('T', ' ')[:16]`).
String displayTimestamp(Object? value, {int length = 16}) {
  final text = (value ?? '').toString().replaceFirst('T', ' ');
  return text.length <= length ? text : text.substring(0, length);
}
