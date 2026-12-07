import 'package:material_ui/material_ui.dart';

import '../shared/ui/planivro_theme_tokens.dart';

/// A sidebar panel morphs into a menu glyph; no navigation-arrow metaphor.
class SidebarToggle extends StatelessWidget {
  const SidebarToggle({
    super.key,
    required this.visible,
    required this.desktop,
    required this.onPressed,
  });

  final bool visible;
  final bool desktop;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = PlanivroThemeTokens.of(context);
    final motion =
        tokens.motionEnabled && !MediaQuery.disableAnimationsOf(context);
    return TooltipVisibility(
      visible: desktop && Theme.of(context).platform != TargetPlatform.android,
      child: IconButton(
        key: const ValueKey('toggle-sidebar'),
        tooltip: desktop
            ? (visible ? 'Скрыть меню' : 'Показать меню')
            : 'Открыть меню',
        onPressed: onPressed,
        style: IconButton.styleFrom(
          foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
          backgroundColor: tokens.softAccent.withValues(alpha: .55),
          minimumSize: const Size(44, 40),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          side: BorderSide.none,
        ),
        icon: TweenAnimationBuilder<double>(
          tween: Tween(end: desktop && visible ? 1 : 0),
          duration: motion ? const Duration(milliseconds: 420) : Duration.zero,
          curve: Curves.easeInOutCubic,
          builder: (_, value, _) => SizedBox(
            width: 24,
            height: 24,
            child: CustomPaint(
              painter: SidebarGlyph(value, tokens.softAccentInk),
            ),
          ),
        ),
      ),
    );
  }
}

class SidebarGlyph extends CustomPainter {
  const SidebarGlyph(this.progress, this.ink);
  final double progress;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final stroke = Paint()
      ..color = ink
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    if (progress > 0) {
      final frame = RRect.fromRectAndRadius(
        const Rect.fromLTRB(2.5, 3, 21.5, 21),
        const Radius.circular(4),
      );
      canvas.drawRRect(
        frame,
        Paint()..color = ink.withValues(alpha: .07 * progress),
      );
      canvas.drawRRect(
        frame,
        Paint()
          ..color = ink.withValues(alpha: progress)
          ..strokeWidth = 1.5
          ..style = PaintingStyle.stroke,
      );
      canvas.drawLine(
        const Offset(8, 4),
        const Offset(8, 20),
        Paint()
          ..color = ink.withValues(alpha: progress)
          ..strokeWidth = 1.5,
      );
    }
    for (var i = 0; i < 2; i++) {
      final y = 8.0 + i * 8 - i * 2 * progress;
      canvas.drawLine(
        Offset(4 + 7 * progress, y),
        Offset(20 - (2 + i * 2) * progress, y),
        stroke,
      );
    }
  }

  @override
  bool shouldRepaint(SidebarGlyph oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.ink != ink;
}
