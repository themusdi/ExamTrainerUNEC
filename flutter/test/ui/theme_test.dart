import 'package:exam_trainer/ui/theme/app_colors.dart';
import 'package:exam_trainer/ui/theme/app_theme.dart';
import 'package:exam_trainer/ui/theme/app_typography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('AppColors.contrast', () {
    test('computes WCAG ratios', () {
      expect(
        AppColors.contrast(const Color(0xFF000000), const Color(0xFFFFFFFF)),
        closeTo(21.0, 0.01),
      );
      expect(
        AppColors.contrast(const Color(0xFFFFFFFF), const Color(0xFFFFFFFF)),
        closeTo(1.0, 0.01),
      );
      expect(
        AppColors.contrast(AppColors.light.accent, AppColors.light.card),
        closeTo(6.07, 0.02),
      );
    });
  });

  for (final entry in <String, AppColors>{
    'light': AppColors.light,
    'dark': AppColors.dark,
  }.entries) {
    final name = entry.key;
    final p = entry.value;

    void expectContrast(String label, Color fg, Color bg, double minimum) {
      final ratio = AppColors.contrast(fg, bg);
      expect(
        ratio,
        greaterThanOrEqualTo(minimum),
        reason:
            '$name: $label contrast is ${ratio.toStringAsFixed(2)} '
            '(needs $minimum)',
      );
    }

    group('$name palette meets WCAG AA', () {
      test('body text', () {
        for (final bg in [
          p.bg,
          p.card,
          p.sel,
          p.hover,
          p.side,
          p.sideSel,
          p.ans,
          p.flag,
          p.bad,
        ]) {
          expectContrast('text on surface', p.text, bg, 4.5);
        }
        for (final bg in [p.bg, p.card, p.hover, p.side, p.sideSel, p.sel]) {
          expectContrast('muted text', p.muted, bg, 4.5);
        }
      });

      test('accent, success, danger and warning text', () {
        for (final bg in [p.bg, p.card, p.sel, p.hover, p.side, p.sideSel]) {
          expectContrast('accent text', p.accent, bg, 4.5);
        }
        for (final bg in [p.bg, p.card, p.hover, p.sel]) {
          expectContrast('accent hover text', p.accentDk, bg, 4.5);
        }
        for (final bg in [p.bg, p.card, p.hover, p.side, p.ok]) {
          expectContrast('okb text', p.okb, bg, 4.5);
        }
        for (final bg in [p.bg, p.card, p.hover, p.side]) {
          expectContrast('badb text', p.badb, bg, 4.5);
        }
        expectContrast('badb on bad (icon/border)', p.badb, p.bad, 3.0);
        for (final bg in [p.bg, p.card, p.hover]) {
          expectContrast('warn text', p.warn, bg, 4.5);
        }
      });

      test('white text on filled controls', () {
        for (final fill in [
          p.accentFill,
          p.accentFillHover,
          p.okFill,
          p.badFill,
          p.badge,
        ]) {
          expectContrast('onFill on fill', p.onFill, fill, 4.5);
        }
        expectContrast('header text', p.onFill, p.header, 4.5);
        expectContrast('header chip text', p.onFill, p.chip, 4.5);
      });

      test('focus ring and controls', () {
        expectContrast('focus ring on page', p.focus, p.bg, 3.0);
        expectContrast('focus ring on card', p.focus, p.card, 3.0);
        expectContrast('focus ring on side', p.focus, p.side, 3.0);
        expectContrast('accent control on card', p.accent, p.card, 3.0);
      });
    });
  }

  group('Typography scale (ui/theme.py::Fonts)', () {
    test('offsets follow the base size', () {
      const colors = AppColors.light;
      final t = AppTypography.textTheme(colors, 12);
      expect(t.bodyMedium!.fontSize, 12);
      expect(t.titleMedium!.fontSize, 14); // h2 = +2
      expect(t.headlineSmall!.fontSize, 22); // title = +10
      expect(t.displaySmall!.fontSize, 26); // score = +14
      expect(t.bodySmall!.fontSize, 9); // small = -3
      expect(t.labelSmall!.fontSize, 11); // key = -1
      expect(t.labelLarge!.fontWeight, FontWeight.w700);
    });

    test('clamps base size to 9..20 and keeps minimum 8 for small/key', () {
      const colors = AppColors.dark;
      final low = AppTypography.textTheme(colors, 2);
      expect(low.bodyMedium!.fontSize, 9);
      expect(low.bodySmall!.fontSize, 8);
      expect(low.labelSmall!.fontSize, 8);

      final high = AppTypography.textTheme(colors, 99);
      expect(high.bodyMedium!.fontSize, 20);
      expect(high.titleMedium!.fontSize, 22);
      expect(high.headlineSmall!.fontSize, 30);
      expect(high.displaySmall!.fontSize, 34);
      expect(high.bodySmall!.fontSize, 17);
      expect(high.labelSmall!.fontSize, 19);
    });
  });

  group('ThemeData', () {
    test('light and dark themes carry the palette and colours', () {
      final light = buildAppTheme(
        brightness: Brightness.light,
        fontBaseSize: 12,
      );
      expect(light.extension<AppColors>(), AppColors.light);
      expect(light.scaffoldBackgroundColor, AppColors.light.bg);
      expect(light.colorScheme.primary, AppColors.light.accentFill);
      expect(light.brightness, Brightness.light);

      final dark = buildAppTheme(brightness: Brightness.dark, fontBaseSize: 14);
      expect(dark.extension<AppColors>(), AppColors.dark);
      expect(dark.scaffoldBackgroundColor, AppColors.dark.bg);
      expect(dark.textTheme.bodyMedium!.fontSize, 14);
      expect(dark.brightness, Brightness.dark);
    });
  });
}
