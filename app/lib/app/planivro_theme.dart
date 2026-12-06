import 'package:material_ui/material_ui.dart';

import '../shared/ui/planivro_colors.dart';

ThemeData planivroTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: PlanivroColors.blue,
        brightness: Brightness.light,
        surface: Colors.white,
      ).copyWith(
        primary: PlanivroColors.blue,
        onPrimary: Colors.white,
        primaryContainer: PlanivroColors.blueSoft,
        onPrimaryContainer: const Color(0xFF2449C6),
        secondary: const Color(0xFF526079),
        onSecondary: Colors.white,
        secondaryContainer: const Color(0xFFEEF0ED),
        onSecondaryContainer: PlanivroColors.ink,
        tertiary: const Color(0xFF526079),
        tertiaryContainer: const Color(0xFFE8EDF5),
        onTertiaryContainer: PlanivroColors.ink,
        surfaceContainerLowest: Colors.white,
        surfaceContainerLow: const Color(0xFFF7F7F5),
        surfaceContainer: const Color(0xFFF0F1EE),
        surfaceContainerHigh: const Color(0xFFECEEE9),
        surfaceContainerHighest: const Color(0xFFE1E5E1),
      );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: PlanivroColors.canvas,
    fontFamily: 'Segoe UI',
    visualDensity: VisualDensity.standard,
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: PlanivroColors.blue,
      foregroundColor: Colors.white,
      elevation: 4,
      shape: CircleBorder(),
    ),
    textTheme: const TextTheme(
      headlineMedium: TextStyle(
        fontSize: 28,
        height: 1.2,
        fontWeight: FontWeight.w600,
        color: PlanivroColors.ink,
      ),
      titleLarge: TextStyle(
        fontSize: 21,
        fontWeight: FontWeight.w600,
        color: PlanivroColors.ink,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: PlanivroColors.ink,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        height: 1.5,
        color: PlanivroColors.ink,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        height: 1.45,
        color: PlanivroColors.ink,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        height: 1.4,
        color: PlanivroColors.muted,
      ),
    ),
    dividerColor: PlanivroColors.border,
    dividerTheme: const DividerThemeData(
      color: PlanivroColors.border,
      thickness: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: PlanivroColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: PlanivroColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: PlanivroColors.blue, width: 1.5),
      ),
      labelStyle: const TextStyle(color: PlanivroColors.muted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        backgroundColor: PlanivroColors.blue,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(
          fontFamily: 'Segoe UI',
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: PlanivroColors.ink,
        backgroundColor: Colors.white,
        side: const BorderSide(color: PlanivroColors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 16),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: PlanivroColors.muted,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );
}
