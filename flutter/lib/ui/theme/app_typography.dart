import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import 'app_colors.dart';

/// Text styles derived from one base size, mirroring the original `ui/theme.py::Fonts` offsets:
/// body = base, h2 = base + 2, title = base + 10, score = base + 14,
/// small = max(8, base - 3), key = max(8, base - 1).
class AppTypography {
  const AppTypography._();

  static const String fontFamily = 'NotoSans';
  static const List<String> fontFamilyFallback = <String>[
    'NotoSansSymbols2',
    'NotoSansSymbols',
    'NotoEmoji',
    'NotoSansMath',
    'Noto Color Emoji',
    'Segoe UI Emoji',
    'Apple Color Emoji',
    'DejaVu Sans',
    'Noto Sans',
    'Arial',
    'sans-serif',
  ];

  static double clampBaseSize(num size) => size
      .toDouble()
      .clamp(AppConfig.minFontSize, AppConfig.maxFontSize)
      .toDouble();

  static TextTheme textTheme(AppColors colors, num baseSize) {
    final base = clampBaseSize(baseSize);
    final h2 = base + 2;
    final title = base + 10;
    final score = base + 14;
    final small = math.max(8, base - 3).toDouble();
    final key = math.max(8, base - 1).toDouble();

    TextStyle style(double size, {bool bold = false, Color? color}) =>
        TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFamilyFallback,
          fontSize: size,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
          color: color ?? colors.text,
          height: 1.3,
        );

    return TextTheme(
      displayLarge: style(score, bold: true),
      displayMedium: style(score, bold: true),
      displaySmall: style(score, bold: true),
      headlineLarge: style(title, bold: true),
      headlineMedium: style(title, bold: true),
      headlineSmall: style(title, bold: true),
      titleLarge: style(h2, bold: true),
      titleMedium: style(h2, bold: true),
      titleSmall: style(base, bold: true),
      bodyLarge: style(base),
      bodyMedium: style(base),
      bodySmall: style(small),
      labelLarge: style(base, bold: true),
      labelMedium: style(base, bold: true),
      labelSmall: style(key, bold: true),
    );
  }
}
