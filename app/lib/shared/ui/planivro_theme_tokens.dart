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
    required this.taskSurface,
    required this.taskInk,
    required this.sidebarSurface,
    required this.sidebarEnd,
    required this.coverEnd,
    required this.completionAccent,
    required this.dragAccent,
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
  final Color taskSurface;
  final Color taskInk;
  final Color sidebarSurface;
  final Color sidebarEnd;
  final Color coverEnd;
  final Color completionAccent;
  final Color dragAccent;
  final String? imageAsset;
  final bool motionEnabled;
  final bool glass;

  bool get _dark => taskSurface.computeLuminance() < .2;
  Color get softAccent =>
      Color.lerp(taskSurface, cover, _dark ? .24 : .13)!.withValues(alpha: .86);
  Color get softAccentInk => Color.lerp(cover, taskInk, _dark ? .80 : .55)!;
  Color get softCompletion => Color.lerp(
    taskSurface,
    completionAccent,
    _dark ? .30 : .18,
  )!.withValues(alpha: .88);
  Color get softCompletionInk =>
      Color.lerp(completionAccent, taskInk, _dark ? .80 : .55)!;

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
      taskSurface: scheme.surface,
      taskInk: scheme.onSurface,
      completionAccent: appearance.completionAccent,
      dragAccent: dark
          ? appearance.dragAccent.dark
          : appearance.dragAccent.light,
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
      coverEnd: appearance.coverTone,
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
    Color? taskSurface,
    Color? taskInk,
    Color? sidebarSurface,
    Color? sidebarEnd,
    Color? coverEnd,
    Color? completionAccent,
    Color? dragAccent,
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
    taskSurface: taskSurface ?? this.taskSurface,
    taskInk: taskInk ?? this.taskInk,
    sidebarSurface: sidebarSurface ?? this.sidebarSurface,
    sidebarEnd: sidebarEnd ?? this.sidebarEnd,
    coverEnd: coverEnd ?? this.coverEnd,
    completionAccent: completionAccent ?? this.completionAccent,
    dragAccent: dragAccent ?? this.dragAccent,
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
      taskSurface: Color.lerp(taskSurface, other.taskSurface, t)!,
      taskInk: Color.lerp(taskInk, other.taskInk, t)!,
      sidebarSurface: Color.lerp(sidebarSurface, other.sidebarSurface, t)!,
      sidebarEnd: Color.lerp(sidebarEnd, other.sidebarEnd, t)!,
      coverEnd: Color.lerp(coverEnd, other.coverEnd, t)!,
      completionAccent: Color.lerp(
        completionAccent,
        other.completionAccent,
        t,
      )!,
      dragAccent: Color.lerp(dragAccent, other.dragAccent, t)!,
      imageAsset: t < .5 ? imageAsset : other.imageAsset,
      motionEnabled: other.motionEnabled,
      glass: t < .5 ? glass : other.glass,
    );
  }
}
