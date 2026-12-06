import 'package:material_ui/material_ui.dart';

import 'package:flutter/foundation.dart';

import '../shared/ui/planivro_colors.dart';
import '../shared/ui/appearance_catalog.dart';
import '../shared/ui/planivro_theme_tokens.dart';

ThemeData planivroTheme({
  bool dark = false,
  String appearanceId = 'creative',
  bool motionEnabled = true,
}) {
  final desktop = defaultTargetPlatform == TargetPlatform.windows;
  final appearance = PlanivroAppearance.find(appearanceId);
  final accent = appearance.accent;
  var scheme =
      ColorScheme.fromSeed(
        seedColor: accent,
        brightness: Brightness.light,
        surface: Colors.white,
      ).copyWith(
        primary: accent,
        onPrimary: Colors.white,
        primaryContainer: Color.alphaBlend(
          accent.withValues(alpha: .10),
          Colors.white,
        ),
        onPrimaryContainer: Color.lerp(accent, Colors.black, .15),
        secondary: Color(0xFF526079),
        onSecondary: Colors.white,
        secondaryContainer: Color(0xFFEEF0ED),
        onSecondaryContainer: PlanivroColors.ink,
        tertiary: Color(0xFF526079),
        tertiaryContainer: Color(0xFFE8EDF5),
        onTertiaryContainer: PlanivroColors.ink,
        surfaceContainerLowest: Color.alphaBlend(
          accent.withValues(alpha: .02),
          Color(0xFFF7F7F9),
        ),
        surfaceContainerLow: Color(0xFFF0F1F6),
        surfaceContainer: Color(0xFFEAECF0),
        surfaceContainerHigh: Color(0xFFE4E7ED),
        surfaceContainerHighest: Color(0xFFDCE0E8),
        onSurface: Color(0xFF252638),
        onSurfaceVariant: Color(0xFF66687A),
        outline: Color(0xFF7A8393),
        outlineVariant: Color(0xFFDDE1E9),
      );
  if (dark) {
    scheme =
        ColorScheme.fromSeed(
          seedColor: accent,
          brightness: Brightness.dark,
        ).copyWith(
          primary: Color.lerp(accent, Colors.white, .62),
          onPrimary: Color(0xFF152345),
          primaryContainer: Color.alphaBlend(
            accent.withValues(alpha: .30),
            Color(0xFF252A3B),
          ),
          onPrimaryContainer: Color.lerp(accent, Colors.white, .80),
          surface: Color(0xFF212431),
          surfaceContainerLowest: Color(0xFF171924),
          surfaceContainerLow: Color(0xFF2A2D3E),
          surfaceContainer: Color(0xFF282B33),
          surfaceContainerHigh: Color(0xFF30343D),
          surfaceContainerHighest: Color(0xFF3B404B),
          outlineVariant: Color(0xFF353943),
          onSurface: Color(0xFFF0EFF8),
          onSurfaceVariant: Color(0xFFB0AFC2),
        );
  }
  Color tint(Color base, double opacity) =>
      Color.alphaBlend(accent.withValues(alpha: opacity), base);
  scheme = scheme.copyWith(
    onSurfaceVariant: dark ? const Color(0xFFB9BDCA) : const Color(0xFF5A5D70),
    surface: tint(
      dark ? const Color(0xFF212431) : Colors.white,
      dark ? .07 : .025,
    ),
    surfaceContainerLowest: tint(
      dark ? const Color(0xFF171924) : const Color(0xFFF7F7F9),
      dark ? .06 : .035,
    ),
    surfaceContainerLow: tint(
      dark ? const Color(0xFF2A2D3E) : const Color(0xFFF0F1F6),
      .08,
    ),
    surfaceContainerHigh: tint(
      dark ? const Color(0xFF30343D) : const Color(0xFFE4E7ED),
      .08,
    ),
    secondaryContainer: tint(
      dark ? const Color(0xFF30343D) : Colors.white,
      dark ? .24 : .14,
    ),
    onSecondaryContainer: dark
        ? scheme.onSurface
        : Color.lerp(accent, Colors.black, .5),
    outlineVariant: tint(
      dark ? const Color(0xFF434855) : const Color(0xFFDDE1E9),
      .16,
    ),
  );
  final radius = appearance.controlRadius;
  final glass = appearance.id == 'glass_tide';
  final control = scheme.surfaceContainerLow;
  final tokens = PlanivroThemeTokens.create(
    scheme,
    appearance,
    motionEnabled: motionEnabled,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    extensions: [tokens],
    canvasColor: scheme.surface,
    cardColor: scheme.surface,
    iconTheme: IconThemeData(color: scheme.onSurfaceVariant, size: 18),
    scaffoldBackgroundColor: scheme.surfaceContainerLowest,
    fontFamily: 'Manrope',
    visualDensity: VisualDensity.standard,
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: tokens.softAccent,
      foregroundColor: tokens.softAccentInk,
      elevation: 4,
      shape: const CircleBorder(),
    ),
    textTheme: TextTheme(
      headlineMedium: TextStyle(
        fontSize: 28,
        height: 1.2,
        fontWeight: FontWeight.w500,
        color: scheme.onSurface,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
      titleMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
      bodyLarge: TextStyle(fontSize: 16, height: 1.5, color: scheme.onSurface),
      bodyMedium: TextStyle(
        fontSize: 14,
        height: 1.45,
        color: scheme.onSurface,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        height: 1.4,
        color: scheme.onSurfaceVariant,
      ),
    ),
    dividerColor: scheme.outlineVariant,
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, thickness: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      contentPadding: EdgeInsets.symmetric(
        horizontal: 14,
        vertical: desktop ? 10 : 12,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: BorderSide(color: scheme.primary, width: 1.5),
      ),
      labelStyle: TextStyle(color: scheme.onSurfaceVariant),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: Size(44, desktop ? 40 : 44),
        backgroundColor: tokens.softAccent,
        foregroundColor: tokens.softAccentInk,
        padding: EdgeInsets.symmetric(horizontal: 18),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
        textStyle: TextStyle(
          fontFamily: 'Manrope',
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: Size(44, desktop ? 40 : 44),
        foregroundColor: scheme.onSecondaryContainer,
        backgroundColor: scheme.surface.withValues(alpha: .78),
        side: BorderSide(
          color: glass
              ? scheme.primary.withValues(alpha: .45)
              : scheme.outlineVariant,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
        padding: EdgeInsets.symmetric(horizontal: 16),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: Size(desktop ? 40 : 44, desktop ? 40 : 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        foregroundColor: scheme.onSurfaceVariant,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: scheme.primary,
        minimumSize: Size(44, desktop ? 40 : 44),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? tokens.softAccentInk
            : scheme.onSurfaceVariant,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? tokens.softAccent
            : scheme.surfaceContainerHigh,
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: control,
      selectedColor: tokens.softAccent,
      side: BorderSide(color: scheme.outlineVariant),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        foregroundColor: scheme.onSurfaceVariant,
        backgroundColor: control,
        selectedForegroundColor: tokens.softAccentInk,
        selectedBackgroundColor: tokens.softAccent,
        minimumSize: Size(44, desktop ? 40 : 44),
        side: BorderSide(
          color: glass
              ? scheme.primary.withValues(alpha: .45)
              : scheme.outlineVariant,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: scheme.primary,
      selectionColor: scheme.primary.withValues(alpha: .2),
      selectionHandleColor: scheme.primary,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(
        scheme.onSurfaceVariant.withValues(alpha: .35),
      ),
      thickness: WidgetStatePropertyAll(5),
      radius: Radius.circular(8),
    ),
    dialogTheme: DialogThemeData(
      titleTextStyle: TextStyle(
        fontFamily: 'Manrope',
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
      backgroundColor: scheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
      ),
    ),
  );
}
