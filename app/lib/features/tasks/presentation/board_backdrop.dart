import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/planivro_theme_tokens.dart';

/// One decoded wallpaper behind the board; text remains native vector text.
class BoardBackdrop extends StatelessWidget {
  const BoardBackdrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = PlanivroThemeTokens.of(context);
    if (tokens.imageAsset == null) return child;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            tokens.imageAsset!,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.high,
          ),
          ColoredBox(
            color: (dark ? Colors.black : Colors.white).withValues(
              alpha: tokens.glass ? .10 : .24,
            ),
          ),
          if (tokens.glass)
            BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
              child: const SizedBox.expand(),
            ),
          Padding(padding: const EdgeInsets.all(8), child: child),
        ],
      ),
    );
  }
}
