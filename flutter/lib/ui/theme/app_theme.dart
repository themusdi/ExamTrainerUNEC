import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_typography.dart';

/// Builds the light or dark theme for the app. The same palette tokens and type scale are used on
/// every platform; only the visual density / tap-target defaults follow the platform convention.
ThemeData buildAppTheme({
  required Brightness brightness,
  required double fontBaseSize,
  TargetPlatform? platform,
}) {
  final colors = brightness == Brightness.dark
      ? AppColors.dark
      : AppColors.light;
  final textTheme = AppTypography.textTheme(colors, fontBaseSize);
  final isDark = brightness == Brightness.dark;
  final resolvedPlatform = platform ?? defaultTargetPlatform;
  final isDesktop = switch (resolvedPlatform) {
    TargetPlatform.linux ||
    TargetPlatform.macOS ||
    TargetPlatform.windows => true,
    _ => false,
  };

  final colorScheme = ColorScheme(
    brightness: brightness,
    primary: colors.accentFill,
    onPrimary: colors.onFill,
    secondary: colors.accent,
    onSecondary: isDark ? colors.bg : colors.onFill,
    error: colors.badFill,
    onError: colors.onFill,
    surface: colors.card,
    onSurface: colors.text,
    surfaceContainerHighest: colors.card,
    onSurfaceVariant: colors.muted,
    outline: colors.border,
    outlineVariant: colors.border,
    shadow: const Color(0xFF000000),
    scrim: const Color(0xFF000000),
    inverseSurface: colors.text,
    onInverseSurface: colors.bg,
    inversePrimary: colors.accentDk,
    surfaceTint: Colors.transparent,
  );

  final focusRing = BorderSide(color: colors.focus, width: 2.5);
  final rounded = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(8),
  );

  ButtonStyle baseButtonStyle({
    required Color background,
    required Color foreground,
    required Color hover,
    Color? disabledBackground,
    Color? disabledForeground,
    BorderSide? border,
    bool bold = true,
  }) {
    return ButtonStyle(
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return disabledBackground ?? colors.bg;
        }
        if (states.contains(WidgetState.hovered) ||
            states.contains(WidgetState.pressed)) {
          return hover;
        }
        return background;
      }),
      foregroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return disabledForeground ?? colors.muted;
        }
        return foreground;
      }),
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      side: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.focused)) return focusRing;
        if (states.contains(WidgetState.disabled)) {
          return border ?? BorderSide(color: colors.border);
        }
        return border ?? BorderSide.none;
      }),
      shape: WidgetStatePropertyAll(rounded),
      minimumSize: WidgetStatePropertyAll(Size(48, isDesktop ? 40 : 48)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      ),
      textStyle: WidgetStatePropertyAll(
        textTheme.labelLarge?.copyWith(
          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
        ),
      ),
      elevation: const WidgetStatePropertyAll(0),
      tapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
    );
  }

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    platform: resolvedPlatform,
    fontFamily: AppTypography.fontFamily,
    fontFamilyFallback: AppTypography.fontFamilyFallback,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: colors.bg,
    canvasColor: colors.bg,
    dividerColor: colors.border,
    focusColor: colors.focus,
    hoverColor: colors.hover,
    splashFactory: InkSparkle.splashFactory,
    visualDensity: isDesktop ? VisualDensity.compact : VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    textTheme: textTheme,
    primaryTextTheme: textTheme,
    extensions: <ThemeExtension<dynamic>>[colors],
    iconTheme: IconThemeData(color: colors.text, size: 22),
    primaryIconTheme: IconThemeData(color: colors.text, size: 22),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.header,
      foregroundColor: colors.onFill,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: textTheme.titleLarge?.copyWith(color: colors.onFill),
      iconTheme: IconThemeData(color: colors.onFill, size: 22),
      actionsIconTheme: IconThemeData(color: colors.onFill, size: 22),
    ),
    cardTheme: CardThemeData(
      color: colors.card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: colors.border),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: baseButtonStyle(
        background: colors.accentFill,
        foreground: colors.onFill,
        hover: colors.accentFillHover,
        disabledBackground: colors.border,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: baseButtonStyle(
        background: colors.card,
        foreground: colors.text,
        hover: colors.hover,
        border: BorderSide(color: colors.border),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: baseButtonStyle(
        background: Colors.transparent,
        foreground: colors.accent,
        hover: colors.hover,
        bold: false,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return colors.muted;
          return colors.text;
        }),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
        iconSize: const WidgetStatePropertyAll(22),
        shape: const WidgetStatePropertyAll(CircleBorder()),
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.focused)) return focusRing;
          return BorderSide.none;
        }),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.card,
      isDense: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      hintStyle: textTheme.bodyMedium?.copyWith(color: colors.muted),
      labelStyle: textTheme.bodyMedium?.copyWith(color: colors.muted),
      errorStyle: textTheme.bodySmall?.copyWith(color: colors.badb),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: colors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: colors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: colors.focus, width: 2),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: colors.border),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: colors.badb),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: colors.badb, width: 2),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.card,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.border),
      ),
      titleTextStyle: textTheme.titleMedium?.copyWith(color: colors.text),
      contentTextStyle: textTheme.bodyMedium?.copyWith(color: colors.text),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.card,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: colors.card,
      showDragHandle: true,
      dragHandleColor: colors.border,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.side,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 72,
      indicatorColor: colors.sel,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected ? colors.accent : colors.muted,
          size: 22,
        );
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return textTheme.bodySmall?.copyWith(
          color: selected ? colors.accent : colors.muted,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
        );
      }),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: colors.side,
      indicatorColor: colors.sel,
      selectedIconTheme: IconThemeData(color: colors.accent, size: 22),
      unselectedIconTheme: IconThemeData(color: colors.muted, size: 22),
      selectedLabelTextStyle: textTheme.bodySmall?.copyWith(
        color: colors.accent,
        fontWeight: FontWeight.w700,
      ),
      unselectedLabelTextStyle: textTheme.bodySmall?.copyWith(
        color: colors.muted,
      ),
      useIndicator: true,
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: colors.accent,
      unselectedLabelColor: colors.muted,
      indicatorColor: colors.accent,
      dividerColor: colors.border,
      labelStyle: textTheme.labelLarge,
      unselectedLabelStyle: textTheme.labelLarge?.copyWith(
        fontWeight: FontWeight.w400,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: colors.border,
      thickness: 1,
      space: 1,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: colors.accent,
      linearTrackColor: colors.border,
      circularTrackColor: colors.border,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(colors.border),
      trackColor: WidgetStatePropertyAll(colors.bg),
      radius: const Radius.circular(6),
      thickness: const WidgetStatePropertyAll(8),
      interactive: true,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: colors.text,
      contentTextStyle: textTheme.bodyMedium?.copyWith(
        color: isDark ? colors.bg : colors.onFill,
      ),
      behavior: SnackBarBehavior.floating,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: colors.text,
        borderRadius: BorderRadius.circular(6),
      ),
      textStyle: textTheme.bodySmall?.copyWith(
        color: isDark ? colors.bg : colors.onFill,
      ),
      waitDuration: const Duration(milliseconds: 500),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: colors.text,
      selectionColor: colors.sel,
      selectionHandleColor: colors.accent,
    ),
  );
}
