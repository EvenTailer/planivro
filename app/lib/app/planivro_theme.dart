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
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    extensions: [
      PlanivroThemeTokens.create(
        scheme,
        appearance,
        motionEnabled: motionEnabled,
      ),
    ],
    canvasColor: scheme.surface,
    cardColor: scheme.surface,
    iconTheme: IconThemeData(color: scheme.onSurfaceVariant, size: 18),
    scaffoldBackgroundColor: scheme.surfaceContainerLowest,
    fontFamily: 'Manrope',
    visualDensity: desktop ? VisualDensity.compact : VisualDensity.standard,
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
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
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: scheme.primary, width: 1.5),
      ),
      labelStyle: TextStyle(color: scheme.onSurfaceVariant),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: Size(44, desktop ? 36 : 44),
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        padding: EdgeInsets.symmetric(horizontal: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: TextStyle(
          fontFamily: 'Manrope',
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: Size(44, desktop ? 36 : 44),
        foregroundColor: scheme.onSurface,
        backgroundColor: scheme.surface,
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: EdgeInsets.symmetric(horizontal: 16),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: Size(desktop ? 36 : 44, desktop ? 36 : 44),
        foregroundColor: scheme.onSurfaceVariant,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        foregroundColor: scheme.onSurfaceVariant,
        selectedForegroundColor: scheme.onPrimaryContainer,
        selectedBackgroundColor: scheme.primaryContainer,
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );
}
