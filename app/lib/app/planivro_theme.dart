import 'package:material_ui/material_ui.dart';

import 'package:flutter/foundation.dart';

import '../shared/ui/planivro_colors.dart';

ThemeData planivroTheme({bool dark = false}) {
  final desktop = defaultTargetPlatform == TargetPlatform.windows;
  var scheme =
      ColorScheme.fromSeed(
        seedColor: PlanivroColors.blue,
        brightness: Brightness.light,
        surface: Colors.white,
      ).copyWith(
        primary: PlanivroColors.blue,
        onPrimary: Colors.white,
        primaryContainer: PlanivroColors.blueSoft,
        onPrimaryContainer: Color(0xFF2449C6),
        secondary: Color(0xFF526079),
        onSecondary: Colors.white,
        secondaryContainer: Color(0xFFEEF0ED),
        onSecondaryContainer: PlanivroColors.ink,
        tertiary: Color(0xFF526079),
        tertiaryContainer: Color(0xFFE8EDF5),
        onTertiaryContainer: PlanivroColors.ink,
        surfaceContainerLowest: Colors.white,
        surfaceContainerLow: Color(0xFFF7F7F5),
        surfaceContainer: Color(0xFFF0F1EE),
        surfaceContainerHigh: Color(0xFFECEEE9),
        surfaceContainerHighest: Color(0xFFE1E5E1),
      );
  if (dark) {
    scheme =
        ColorScheme.fromSeed(
          seedColor: PlanivroColors.blue,
          brightness: Brightness.dark,
        ).copyWith(
          primary: Color(0xFF93ADFF),
          onPrimary: Color(0xFF152345),
          primaryContainer: Color(0xFF28385C),
          onPrimaryContainer: Color(0xFFDCE5FF),
          surface: Color(0xFF202228),
          surfaceContainerLowest: Color(0xFF17191F),
          surfaceContainerLow: Color(0xFF1C1E25),
          outlineVariant: Color(0xFF353943),
          onSurface: Color(0xFFE4E7EF),
          onSurfaceVariant: Color(0xFFA1A9B9),
        );
  }
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    canvasColor: scheme.surface,
    cardColor: scheme.surface,
    iconTheme: IconThemeData(color: scheme.onSurfaceVariant, size: 18),
    scaffoldBackgroundColor: scheme.surfaceContainerLowest,
    fontFamily: 'Segoe UI',
    visualDensity: desktop ? VisualDensity.compact : VisualDensity.standard,
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: PlanivroColors.blue,
      foregroundColor: Colors.white,
      elevation: 4,
      shape: CircleBorder(),
    ),
    textTheme: TextTheme(
      headlineMedium: TextStyle(
        fontSize: 24,
        height: 1.2,
        fontWeight: FontWeight.w600,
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
      bodyLarge: TextStyle(fontSize: 14, height: 1.5, color: scheme.onSurface),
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
        borderSide: BorderSide(color: PlanivroColors.blue, width: 1.5),
      ),
      labelStyle: TextStyle(color: scheme.onSurfaceVariant),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: Size(desktop ? 32 : 44, desktop ? 32 : 44),
        backgroundColor: PlanivroColors.blue,
        foregroundColor: Colors.white,
        padding: EdgeInsets.symmetric(horizontal: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: TextStyle(
          fontFamily: 'Segoe UI',
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: Size(desktop ? 32 : 44, desktop ? 32 : 44),
        foregroundColor: scheme.onSurface,
        backgroundColor: scheme.surface,
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: EdgeInsets.symmetric(horizontal: 16),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: Size(desktop ? 32 : 44, desktop ? 32 : 44),
        foregroundColor: scheme.onSurfaceVariant,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),
    dialogTheme: DialogThemeData(
      titleTextStyle: TextStyle(
        fontFamily: 'Segoe UI',
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
      backgroundColor: scheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );
}
