import 'package:material_ui/material_ui.dart';

/// Translucent material over a softened wallpaper; no live backdrop sampling.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.enabled = true,
    this.radius = 20,
    this.showBorder = true,
  });
  final Widget child;
  final bool enabled;
  final double radius;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final surface = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: dark ? .12 : .32),
            Colors.white.withValues(alpha: .025),
            Colors.white.withValues(alpha: dark ? .06 : .16),
          ],
          stops: const [0, .46, 1],
        ),
        border: showBorder
            ? Border.all(
                color: Colors.white.withValues(alpha: dark ? .32 : .72),
              )
            : null,
      ),
      child: child,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: surface,
    );
  }
}
