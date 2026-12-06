import 'package:material_ui/material_ui.dart';

import 'appearance_catalog.dart';

@immutable
class PlanivroThemeTokens extends ThemeExtension<PlanivroThemeTokens> {
  const PlanivroThemeTokens({
    required this.cover,
    required this.coverInk,
    required this.columnSurface,
    required this.cardSurfaces,
    required this.cardInks,
    required this.selection,
    required this.selectionInk,
    required this.completedSurface,
    required this.completedInk,
    required this.sidebarSurface,
    required this.sidebarEnd,
    required this.coverEnd,
    this.imageAsset,
    this.motionEnabled = true,
    this.glass = false,
  });

  final Color cover;
  final Color coverInk;
  final Color columnSurface;
  final List<Color> cardSurfaces;
  final List<Color> cardInks;
  final Color selection;
  final Color selectionInk;
  final Color completedSurface;
  final Color completedInk;
  final Color sidebarSurface;
  final Color sidebarEnd;
  final Color coverEnd;
  Color get completionAccent => const Color(0xFF187649);
  final String? imageAsset;
  final bool motionEnabled;
  final bool glass;

  Color cardSurface(int index) =>
      cardSurfaces[index.abs() % cardSurfaces.length];
  Color cardInk(int index) => cardInks[index.abs() % cardInks.length];

  static PlanivroThemeTokens of(BuildContext context) =>
      Theme.of(context).extension<PlanivroThemeTokens>() ??
      create(Theme.of(context).colorScheme, appearances.first);

  static PlanivroThemeTokens create(
    ColorScheme scheme,
    PlanivroAppearance appearance, {
    bool motionEnabled = true,
  }) {
    final dark = scheme.brightness == Brightness.dark;
    final creative = appearance.id == 'creative';
    final surfaces = creative
        ? dark
              ? const [
                  Color(0xFF503D36),
                  Color(0xFF263F37),
                  Color(0xFF3A314D),
                  Color(0xFF2D385D),
                ]
              : const [
                  Color(0xFFFFE2CC),
                  Color(0xFFDBF2E6),
                  Color(0xFFEAE1FA),
                  Color(0xFFE9EDFF),
                ]
        : appearance.colors
              .map(
                (color) => Color.alphaBlend(
                  color.withValues(alpha: dark ? .25 : .17),
                  dark ? const Color(0xFF202330) : Colors.white,
                ),
              )
              .toList();
    final inks = creative
        ? dark
              ? const [
                  Color(0xFFFFCEAA),
                  Color(0xFFA5E5C4),
                  Color(0xFFD4B8FA),
                  Color(0xFFB5C1FF),
                ]
              : const [
                  Color(0xFF8C4319),
                  Color(0xFF246345),
                  Color(0xFF694292),
                  Color(0xFF2944BB),
                ]
        : appearance.colors
              .map(
                (color) => Color.lerp(
                  color,
                  dark ? Colors.white : Colors.black,
                  dark ? .65 : .55,
                )!,
              )
              .toList();
    return PlanivroThemeTokens(
      cover: appearance.accent,
      coverInk: Colors.white,
      columnSurface: Color.alphaBlend(
        appearance.accent.withValues(alpha: dark ? .12 : .045),
        scheme.surface,
      ),
      cardSurfaces: List.unmodifiable(surfaces),
      cardInks: List.unmodifiable(inks),
      completedSurface: Color.alphaBlend(
        appearance.accent.withValues(alpha: .025),
        dark ? const Color(0xFF18372B) : const Color(0xFFE2F1E7),
      ),
      completedInk: dark ? const Color(0xFFBCE9CC) : const Color(0xFF18492E),
      sidebarSurface: Color.lerp(
        dark ? const Color(0xFF141721) : Colors.white,
        appearance.accent,
        dark ? .32 : .13,
      )!,
      sidebarEnd: Color.lerp(
        dark ? const Color(0xFF141721) : Colors.white,
        appearance.colors[2],
        dark ? .20 : .08,
      )!,
      coverEnd: Color.lerp(appearance.colors[3], Colors.black, .45)!,
      selection: scheme.primaryContainer,
      selectionInk: scheme.onPrimaryContainer,
      glass: appearance.id == 'glass_tide',
      imageAsset: appearance.imageAsset,
      motionEnabled: motionEnabled,
    );
  }

  @override
  PlanivroThemeTokens copyWith({
    Color? cover,
    Color? coverInk,
    Color? columnSurface,
    List<Color>? cardSurfaces,
    List<Color>? cardInks,
    Color? selection,
    Color? selectionInk,
    Color? completedSurface,
    Color? completedInk,
    Color? sidebarSurface,
    Color? sidebarEnd,
    Color? coverEnd,
    String? imageAsset,
    bool? motionEnabled,
    bool? glass,
  }) => PlanivroThemeTokens(
    cover: cover ?? this.cover,
    coverInk: coverInk ?? this.coverInk,
    columnSurface: columnSurface ?? this.columnSurface,
    cardSurfaces: cardSurfaces ?? this.cardSurfaces,
    cardInks: cardInks ?? this.cardInks,
    selection: selection ?? this.selection,
    selectionInk: selectionInk ?? this.selectionInk,
    completedSurface: completedSurface ?? this.completedSurface,
    completedInk: completedInk ?? this.completedInk,
    sidebarSurface: sidebarSurface ?? this.sidebarSurface,
    sidebarEnd: sidebarEnd ?? this.sidebarEnd,
    coverEnd: coverEnd ?? this.coverEnd,
    imageAsset: imageAsset ?? this.imageAsset,
    motionEnabled: motionEnabled ?? this.motionEnabled,
    glass: glass ?? this.glass,
  );

  @override
  PlanivroThemeTokens lerp(
    ThemeExtension<PlanivroThemeTokens>? other,
    double t,
  ) {
    if (other is! PlanivroThemeTokens) return this;
    return PlanivroThemeTokens(
      cover: Color.lerp(cover, other.cover, t)!,
      coverInk: Color.lerp(coverInk, other.coverInk, t)!,
      columnSurface: Color.lerp(columnSurface, other.columnSurface, t)!,
      cardSurfaces: List.generate(
        cardSurfaces.length,
        (index) =>
            Color.lerp(cardSurfaces[index], other.cardSurface(index), t)!,
      ),
      cardInks: List.generate(
        cardInks.length,
        (index) => Color.lerp(cardInks[index], other.cardInk(index), t)!,
      ),
      selection: Color.lerp(selection, other.selection, t)!,
      selectionInk: Color.lerp(selectionInk, other.selectionInk, t)!,
      completedSurface: Color.lerp(
        completedSurface,
        other.completedSurface,
        t,
      )!,
      completedInk: Color.lerp(completedInk, other.completedInk, t)!,
      sidebarSurface: Color.lerp(sidebarSurface, other.sidebarSurface, t)!,
      sidebarEnd: Color.lerp(sidebarEnd, other.sidebarEnd, t)!,
      coverEnd: Color.lerp(coverEnd, other.coverEnd, t)!,
      imageAsset: t < .5 ? imageAsset : other.imageAsset,
      motionEnabled: other.motionEnabled,
      glass: t < .5 ? glass : other.glass,
    );
  }
}
