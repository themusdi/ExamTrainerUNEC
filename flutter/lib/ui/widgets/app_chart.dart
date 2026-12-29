import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../strings.dart';
import '../theme/app_colors.dart';

/// Bar or line chart kind, matching `ui/charts.py::ChartCanvas`.
enum AppChartKind { bar, line }

/// Chart helpers matching `ui/charts.py` and the scaled axis rules
/// (RESPONSIVE_UI_SPEC.md section 2.8: axis font = body * 0.75 clamped 10-14 sp; labels thinned
/// by measured width, at least 40 dp apart).
class ChartMath {
  const ChartMath._();

  /// Python `ChartCanvas._nice`: smallest 1/2/5/10 * 10^n value >= [value].
  static double niceMax(num value) {
    final v = value.toDouble();
    if (v <= 0 || v.isNaN || v.isInfinite) return 1;
    final mag = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
    for (final m in const [1, 2, 5, 10]) {
      if (v <= m * mag) return m * mag;
    }
    return 10 * mag;
  }

  /// Python `f'{value:g}'` for axis labels.
  static String formatAxisValue(num value) {
    final v = value.toDouble();
    if (v == 0) return '0';
    if (v.isNaN) return '';
    if (v.isInfinite) return v.isNegative ? '-inf' : 'inf';
    final abs = v.abs();
    if (abs >= 1e6 || abs < 1e-4) {
      final text = v.toStringAsExponential(5);
      final parts = text.split('e');
      var mantissa = parts[0];
      if (mantissa.contains('.')) {
        mantissa = mantissa.replaceFirst(RegExp(r'0+$'), '');
        mantissa = mantissa.replaceFirst(RegExp(r'\.$'), '');
      }
      final expNum = int.parse(parts[1]);
      final sign = expNum >= 0 ? '+' : '-';
      final digits = expNum.abs().toString().padLeft(2, '0');
      return '${mantissa}e$sign$digits';
    }
    final digits = math.max(0, 6 - (math.log(abs) / math.ln10).floor() - 1);
    var text = v.toStringAsFixed(digits.clamp(0, 6));
    if (text.contains('.')) {
      text = text.replaceFirst(RegExp(r'0+$'), '');
      text = text.replaceFirst(RegExp(r'\.$'), '');
    }
    return text;
  }

  /// Step between drawn x labels so labels stay at least [minSpacing] dp apart.
  static int xLabelStep({
    required int count,
    required double span,
    required double slotWidth,
    double maxLabelWidth = 0,
    double minSpacing = 40,
  }) {
    if (count <= 0 || span <= 0 || slotWidth <= 0) return 1;
    final byWidth = ((maxLabelWidth + 8) / slotWidth).ceil();
    final bySpacing = (minSpacing / slotWidth).ceil();
    return math.max(1, math.max(byWidth, bySpacing));
  }

  /// Axis font size: body font * 0.75 clamped 10..14 sp.
  static double axisFontSize(double bodyFontSize) =>
      (bodyFontSize * 0.75).clamp(10.0, 14.0).toDouble();
}

/// Chart widget with a bar or line plot, 5 grid lines, y labels, thinned x labels, an empty
/// state and a text summary for screen readers.
class AppChart extends StatelessWidget {
  const AppChart({
    super.key,
    required this.kind,
    required this.labels,
    required this.values,
    this.yMax,
    this.unit = '',
    this.colors,
    this.emptyText = AppStrings.noDataYet,
    this.height = 200,
    this.semanticSummary,
  });

  final AppChartKind kind;
  final List<String> labels;

  /// Values may contain `null` (no data for that point), like Python `None`.
  final List<num?> values;
  final double? yMax;
  final String unit;
  final List<Color>? colors;
  final String emptyText;
  final double height;
  final String? semanticSummary;

  bool get _hasData => values.any((v) => v != null);

  String _defaultSummary() {
    final parts = <String>[];
    final n = math.min(labels.length, values.length);
    for (var i = 0; i < n; i++) {
      final v = values[i];
      parts.add(
        '${labels[i]}: ${v == null ? 'no data' : '${ChartMath.formatAxisValue(v)}$unit'}',
      );
    }
    return '${kind == AppChartKind.bar ? 'Bar' : 'Line'} chart. ${parts.join(', ')}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    if (!_hasData) {
      return Semantics(
        label: '$emptyText. ${semanticSummary ?? ''}'.trim(),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: Center(
            child: Text(
              emptyText,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
            ),
          ),
        ),
      );
    }
    final bodyFont = theme.textTheme.bodyMedium?.fontSize ?? 12;
    final axisFont = ChartMath.axisFontSize(bodyFont);
    final axisStyle = theme.textTheme.bodySmall?.copyWith(
      fontSize: axisFont,
      color: colors.muted,
      height: 1.1,
    );
    return Semantics(
      label: semanticSummary ?? _defaultSummary(),
      child: ExcludeSemantics(
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _ChartPainter(
              kind: kind,
              labels: labels,
              values: values,
              yMax: yMax,
              unit: unit,
              colors: this.colors,
              palette: colors,
              axisStyle: axisStyle,
              textScaler: MediaQuery.textScalerOf(context),
              emptyText: emptyText,
            ),
          ),
        ),
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.kind,
    required this.labels,
    required this.values,
    required this.yMax,
    required this.unit,
    required this.colors,
    required this.palette,
    required this.axisStyle,
    required this.textScaler,
    required this.emptyText,
  });

  final AppChartKind kind;
  final List<String> labels;
  final List<num?> values;
  final double? yMax;
  final String unit;
  final List<Color>? colors;
  final AppColors palette;
  final TextStyle? axisStyle;
  final TextScaler textScaler;
  final String emptyText;

  TextPainter _text(String text, TextStyle? style, {double? maxWidth}) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      maxLines: 1,
      ellipsis: '…',
    );
    painter.layout(maxWidth: maxWidth ?? double.infinity);
    return painter;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = math.max(size.width, 1.0);
    final h = math.max(size.height, 1.0);
    final real = values.whereType<num>().toList();
    if (real.isEmpty) {
      final tp = _text(
        emptyText,
        axisStyle?.copyWith(fontSize: (axisStyle?.fontSize ?? 12) + 1),
        maxWidth: w - 16,
      );
      tp.paint(canvas, Offset((w - tp.width) / 2, (h - tp.height) / 2));
      return;
    }
    var maxValue = yMax ?? ChartMath.niceMax(real.reduce(math.max));
    if (maxValue <= 0) maxValue = 1;
    final yLabels = [
      for (var k = 0; k < 5; k++)
        '${ChartMath.formatAxisValue(maxValue * k / 4)}$unit',
    ];
    var widestY = 0.0;
    for (final text in yLabels) {
      final tp = _text(text, axisStyle);
      if (tp.width > widestY) widestY = tp.width;
    }
    final left = widestY + 14;
    const right = 14.0;
    const top = 12.0;
    const bottom = 28.0;
    final plotW = math.max(1.0, w - left - right);
    final plotH = math.max(1.0, h - top - bottom);
    final gridPaint = Paint()
      ..color = palette.border
      ..strokeWidth = 1;
    for (var k = 0; k < 5; k++) {
      final y = top + plotH * (1 - k / 4);
      canvas.drawLine(Offset(left, y), Offset(w - right, y), gridPaint);
      final tp = _text(yLabels[k], axisStyle);
      tp.paint(canvas, Offset(left - 6 - tp.width, y - tp.height / 2));
    }
    final n = values.length;
    final slot = plotW / math.max(1, n);
    var maxLabelWidth = 0.0;
    final labelPainters = <int, TextPainter>{};
    for (var i = 0; i < math.min(n, labels.length); i++) {
      final tp = _text(
        labels[i],
        axisStyle,
        maxWidth: math.max(40.0, slot * 4),
      );
      labelPainters[i] = tp;
      if (tp.width > maxLabelWidth) maxLabelWidth = tp.width;
    }
    final step = ChartMath.xLabelStep(
      count: math.min(n, labels.length),
      span: plotW,
      slotWidth: slot,
      maxLabelWidth: maxLabelWidth,
    );
    for (final entry in labelPainters.entries) {
      final i = entry.key;
      if (i % step != 0) continue;
      final tp = entry.value;
      final cx = left + slot * (i + 0.5);
      final x = (cx - tp.width / 2)
          .clamp(0.0, math.max(0.0, w - tp.width))
          .toDouble();
      tp.paint(canvas, Offset(x, h - bottom + 8));
    }
    final points = <({double x, double y, Color color})>[];
    for (var i = 0; i < values.length; i++) {
      final value = values[i];
      final cx = left + slot * (i + 0.5);
      final color = colors != null && i < colors!.length
          ? colors![i]
          : palette.accent;
      if (value == null) continue;
      final y =
          top + plotH * (1 - math.min(value.toDouble(), maxValue) / maxValue);
      if (kind == AppChartKind.bar) {
        final bw = math.max(2.0, slot * 0.62);
        final rect = Rect.fromLTRB(cx - bw / 2, y, cx + bw / 2, top + plotH);
        canvas.drawRect(rect, Paint()..color = color);
      } else {
        points.add((x: cx, y: y, color: color));
      }
    }
    if (kind == AppChartKind.line && points.isNotEmpty) {
      if (points.length > 1) {
        final path = Path()..moveTo(points.first.x, points.first.y);
        for (final p in points.skip(1)) {
          path.lineTo(p.x, p.y);
        }
        canvas.drawPath(
          path,
          Paint()
            ..color = palette.accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
      for (final p in points) {
        canvas.drawCircle(Offset(p.x, p.y), 4, Paint()..color = p.color);
        canvas.drawCircle(
          Offset(p.x, p.y),
          4,
          Paint()
            ..color = palette.card
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ChartPainter oldDelegate) {
    return oldDelegate.kind != kind ||
        oldDelegate.labels != labels ||
        oldDelegate.values != values ||
        oldDelegate.yMax != yMax ||
        oldDelegate.unit != unit ||
        oldDelegate.colors != colors ||
        oldDelegate.palette != palette ||
        oldDelegate.axisStyle != axisStyle ||
        oldDelegate.textScaler != textScaler ||
        oldDelegate.emptyText != emptyText;
  }
}
