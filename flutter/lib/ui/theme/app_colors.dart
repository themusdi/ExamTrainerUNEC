import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Semantic colour tokens for Exam Trainer.
///
/// The hue family follows the original Tkinter palette (`ui/theme.py`). A few values are
/// darker/lighter than the original so that every text/background pair meets WCAG 2.1 AA
/// (audit finding A-3). Fill tokens are split from text tokens because the same hue is used
/// both as text on a light/dark surface and as a button background behind white text.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.brightness,
    required this.bg,
    required this.card,
    required this.border,
    required this.text,
    required this.muted,
    required this.accent,
    required this.accentDk,
    required this.accentFill,
    required this.accentFillHover,
    required this.sel,
    required this.hover,
    required this.ok,
    required this.okb,
    required this.okFill,
    required this.bad,
    required this.badb,
    required this.badFill,
    required this.warn,
    required this.ans,
    required this.flag,
    required this.badge,
    required this.header,
    required this.chip,
    required this.side,
    required this.sideSel,
    required this.focus,
    required this.onFill,
  });

  final Brightness brightness;
  final Color bg;
  final Color card;
  final Color border;
  final Color text;
  final Color muted;

  /// Accent colour for text, icons and outlines on page/card backgrounds.
  final Color accent;

  /// Hover variant of [accent] used as text.
  final Color accentDk;

  /// Accent colour for filled buttons (white text on it).
  final Color accentFill;
  final Color accentFillHover;
  final Color sel;
  final Color hover;
  final Color ok;
  final Color okb;
  final Color okFill;
  final Color bad;
  final Color badb;
  final Color badFill;
  final Color warn;
  final Color ans;
  final Color flag;
  final Color badge;
  final Color header;
  final Color chip;
  final Color side;
  final Color sideSel;
  final Color focus;
  final Color onFill;

  static const AppColors light = AppColors(
    brightness: Brightness.light,
    bg: Color(0xFFF3F4F7),
    card: Color(0xFFFFFFFF),
    border: Color(0xFFD9DDE5),
    text: Color(0xFF1D2330),
    muted: Color(0xFF596274),
    accent: Color(0xFF1E5BD0),
    accentDk: Color(0xFF1649AD),
    accentFill: Color(0xFF1E5BD0),
    accentFillHover: Color(0xFF1649AD),
    sel: Color(0xFFDBE8FF),
    hover: Color(0xFFF0F5FF),
    ok: Color(0xFFD5F3DF),
    okb: Color(0xFF13753D),
    okFill: Color(0xFF13753D),
    bad: Color(0xFFFBD9D9),
    badb: Color(0xFFC22F2F),
    badFill: Color(0xFFC22F2F),
    warn: Color(0xFF8A5E00),
    ans: Color(0xFFCFE0FF),
    flag: Color(0xFFFFE08A),
    badge: Color(0xFF5B677B),
    header: Color(0xFF1B2540),
    chip: Color(0xFF2C3A63),
    side: Color(0xFFFFFFFF),
    sideSel: Color(0xFFE7EFFF),
    focus: Color(0xFF1E5BD0),
    onFill: Color(0xFFFFFFFF),
  );

  static const AppColors dark = AppColors(
    brightness: Brightness.dark,
    bg: Color(0xFF12151C),
    card: Color(0xFF1C212B),
    border: Color(0xFF323A48),
    text: Color(0xFFE6E9EF),
    muted: Color(0xFF98A2B3),
    accent: Color(0xFF82A9FF),
    accentDk: Color(0xFFA9C6FF),
    accentFill: Color(0xFF2F5FD0),
    accentFillHover: Color(0xFF3666D6),
    sel: Color(0xFF22335C),
    hover: Color(0xFF252C3A),
    ok: Color(0xFF173A28),
    okb: Color(0xFF34C274),
    okFill: Color(0xFF17753F),
    bad: Color(0xFF43201F),
    badb: Color(0xFFFF8A90),
    badFill: Color(0xFFB93338),
    warn: Color(0xFFE0A93A),
    ans: Color(0xFF2A3D6B),
    flag: Color(0xFF6B5412),
    badge: Color(0xFF5D687C),
    header: Color(0xFF0B0E14),
    chip: Color(0xFF1D2433),
    side: Color(0xFF171B24),
    sideSel: Color(0xFF22335C),
    focus: Color(0xFF82A9FF),
    onFill: Color(0xFFFFFFFF),
  );

  /// WCAG 2.1 relative luminance of [color] (alpha is ignored; tokens are opaque).
  static double relativeLuminance(Color color) {
    double channel(double v) => v <= 0.03928
        ? v / 12.92
        : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * channel(color.r) +
        0.7152 * channel(color.g) +
        0.0722 * channel(color.b);
  }

  /// WCAG 2.1 contrast ratio between two opaque colours (1.0 - 21.0).
  static double contrast(Color a, Color b) {
    final la = relativeLuminance(a);
    final lb = relativeLuminance(b);
    final hi = math.max(la, lb);
    final lo = math.min(la, lb);
    return (hi + 0.05) / (lo + 0.05);
  }

  @override
  AppColors copyWith({
    Brightness? brightness,
    Color? bg,
    Color? card,
    Color? border,
    Color? text,
    Color? muted,
    Color? accent,
    Color? accentDk,
    Color? accentFill,
    Color? accentFillHover,
    Color? sel,
    Color? hover,
    Color? ok,
    Color? okb,
    Color? okFill,
    Color? bad,
    Color? badb,
    Color? badFill,
    Color? warn,
    Color? ans,
    Color? flag,
    Color? badge,
    Color? header,
    Color? chip,
    Color? side,
    Color? sideSel,
    Color? focus,
    Color? onFill,
  }) {
    return AppColors(
      brightness: brightness ?? this.brightness,
      bg: bg ?? this.bg,
      card: card ?? this.card,
      border: border ?? this.border,
      text: text ?? this.text,
      muted: muted ?? this.muted,
      accent: accent ?? this.accent,
      accentDk: accentDk ?? this.accentDk,
      accentFill: accentFill ?? this.accentFill,
      accentFillHover: accentFillHover ?? this.accentFillHover,
      sel: sel ?? this.sel,
      hover: hover ?? this.hover,
      ok: ok ?? this.ok,
      okb: okb ?? this.okb,
      okFill: okFill ?? this.okFill,
      bad: bad ?? this.bad,
      badb: badb ?? this.badb,
      badFill: badFill ?? this.badFill,
      warn: warn ?? this.warn,
      ans: ans ?? this.ans,
      flag: flag ?? this.flag,
      badge: badge ?? this.badge,
      header: header ?? this.header,
      chip: chip ?? this.chip,
      side: side ?? this.side,
      sideSel: sideSel ?? this.sideSel,
      focus: focus ?? this.focus,
      onFill: onFill ?? this.onFill,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t) ?? a;
    return AppColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      bg: mix(bg, other.bg),
      card: mix(card, other.card),
      border: mix(border, other.border),
      text: mix(text, other.text),
      muted: mix(muted, other.muted),
      accent: mix(accent, other.accent),
      accentDk: mix(accentDk, other.accentDk),
      accentFill: mix(accentFill, other.accentFill),
      accentFillHover: mix(accentFillHover, other.accentFillHover),
      sel: mix(sel, other.sel),
      hover: mix(hover, other.hover),
      ok: mix(ok, other.ok),
      okb: mix(okb, other.okb),
      okFill: mix(okFill, other.okFill),
      bad: mix(bad, other.bad),
      badb: mix(badb, other.badb),
      badFill: mix(badFill, other.badFill),
      warn: mix(warn, other.warn),
      ans: mix(ans, other.ans),
      flag: mix(flag, other.flag),
      badge: mix(badge, other.badge),
      header: mix(header, other.header),
      chip: mix(chip, other.chip),
      side: mix(side, other.side),
      sideSel: mix(sideSel, other.sideSel),
      focus: mix(focus, other.focus),
      onFill: mix(onFill, other.onFill),
    );
  }
}

extension AppColorsContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}
