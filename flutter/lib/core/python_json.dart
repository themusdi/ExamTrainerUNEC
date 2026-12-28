/// JSON encoders that match Python's `json.dumps` byte format.
///
/// The Python application stores several JSON strings in SQLite:
/// `settings.value`, `exams.config`, `exam_answers.opt_order` and
/// `session_state.data` use `json.dumps(value)` (ASCII escapes, default
/// separators `', '` and `': '`). [pythonJsonEncode] reproduces that format.
/// [pythonJsonEncodePretty] reproduces `json.dump(..., ensure_ascii=False,
/// indent=2)` used by the question-bank JSON export.
library;

/// Python's `json.dumps(value)` (ensure_ascii=True, default separators).
String pythonJsonEncode(Object? value) => _encode(value, ascii: true);

/// Python's `json.dumps(value, ensure_ascii=False, indent=2)`.
String pythonJsonEncodePretty(Object? value, {int indent = 2}) =>
    _encode(value, ascii: false, indent: ' ' * indent);

String _encode(Object? value, {required bool ascii, String? indent}) {
  final out = StringBuffer();
  _write(out, value, ascii: ascii, indent: indent, level: 0);
  return out.toString();
}

void _write(
  StringBuffer out,
  Object? value, {
  required bool ascii,
  required String? indent,
  required int level,
}) {
  if (value == null) {
    out.write('null');
  } else if (value is bool) {
    out.write(value ? 'true' : 'false');
  } else if (value is int) {
    out.write(value.toString());
  } else if (value is double) {
    out.write(_doubleText(value));
  } else if (value is num) {
    out.write(_doubleText(value.toDouble()));
  } else if (value is String) {
    out.write(_stringText(value, ascii: ascii));
  } else if (value is Iterable) {
    final items = value.toList();
    if (items.isEmpty) {
      out.write('[]');
      return;
    }
    out.write('[');
    for (var i = 0; i < items.length; i++) {
      if (i > 0) out.write(indent != null ? ',' : ', ');
      if (indent != null) {
        out.write('\n');
        out.write(indent * (level + 1));
      }
      _write(out, items[i], ascii: ascii, indent: indent, level: level + 1);
    }
    if (indent != null) {
      out.write('\n');
      out.write(indent * level);
    }
    out.write(']');
  } else if (value is Map) {
    final entries = value.entries.toList();
    if (entries.isEmpty) {
      out.write('{}');
      return;
    }
    out.write('{');
    for (var i = 0; i < entries.length; i++) {
      if (i > 0) out.write(indent != null ? ',' : ', ');
      if (indent != null) {
        out.write('\n');
        out.write(indent * (level + 1));
      }
      out.write(_stringText(entries[i].key.toString(), ascii: ascii));
      out.write(': ');
      _write(
        out,
        entries[i].value,
        ascii: ascii,
        indent: indent,
        level: level + 1,
      );
    }
    if (indent != null) {
      out.write('\n');
      out.write(indent * level);
    }
    out.write('}');
  } else {
    out.write(_stringText(value.toString(), ascii: ascii));
  }
}

String _doubleText(double value) {
  if (value.isNaN) return 'NaN';
  if (value == double.infinity) return 'Infinity';
  if (value == double.negativeInfinity) return '-Infinity';
  final text = value.toString();
  return text;
}

const String _hexDigits = '0123456789abcdef';

String _stringText(String value, {required bool ascii}) {
  final out = StringBuffer('"');
  for (final rune in value.runes) {
    switch (rune) {
      case 0x22:
        out.write(r'\"');
      case 0x5c:
        out.write(r'\\');
      case 0x08:
        out.write(r'\b');
      case 0x0c:
        out.write(r'\f');
      case 0x0a:
        out.write(r'\n');
      case 0x0d:
        out.write(r'\r');
      case 0x09:
        out.write(r'\t');
      default:
        if (rune < 0x20) {
          out.write(r'\u00');
          out.write(_hexDigits[(rune >> 4) & 0xf]);
          out.write(_hexDigits[rune & 0xf]);
        } else if (ascii && rune > 0x7e) {
          if (rune <= 0xffff) {
            out.write(_unicodeEscape(rune));
          } else {
            final v = rune - 0x10000;
            out.write(_unicodeEscape(0xd800 + (v >> 10)));
            out.write(_unicodeEscape(0xdc00 + (v & 0x3ff)));
          }
        } else {
          out.writeCharCode(rune);
        }
    }
  }
  out.write('"');
  return out.toString();
}

String _unicodeEscape(int code) {
  final b = StringBuffer(r'\u');
  b.write(_hexDigits[(code >> 12) & 0xf]);
  b.write(_hexDigits[(code >> 8) & 0xf]);
  b.write(_hexDigits[(code >> 4) & 0xf]);
  b.write(_hexDigits[code & 0xf]);
  return b.toString();
}
