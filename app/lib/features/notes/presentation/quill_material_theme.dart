// Quill 11 popup widgets still use Flutter's legacy Material classes.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as stock;
import 'package:material_ui/material_ui.dart';

/// Quill uses Flutter Material internally; adapt its popup theme to our UI kit.
class QuillMaterialTheme extends StatelessWidget {
  const QuillMaterialTheme({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return stock.Theme(
      data: stock.ThemeData(
        useMaterial3: true,
        brightness: scheme.brightness,
        fontFamily: 'Manrope',
        colorScheme:
            stock.ColorScheme.fromSeed(
              seedColor: scheme.primary,
              brightness: scheme.brightness,
            ).copyWith(
              primary: scheme.primary,
              onPrimary: scheme.onPrimary,
              surface: scheme.surface,
              onSurface: scheme.onSurface,
              surfaceContainer: scheme.surfaceContainerLow,
              onSurfaceVariant: scheme.onSurfaceVariant,
            ),
      ),
      child: child,
    );
  }
}
