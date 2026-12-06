import 'package:material_ui/material_ui.dart';

import 'glass_surface.dart';
import 'planivro_theme_tokens.dart';

class SidebarSurface extends StatelessWidget {
  const SidebarSurface({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = PlanivroThemeTokens.of(context);
    final theme = Theme.of(context);
    final themedContent = Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(
          surface: tokens.sidebarSurface,
          onSurfaceVariant: tokens.glass
              ? (theme.brightness == Brightness.dark
                    ? const Color(0xFFE3EAF3)
                    : const Color(0xFF354357))
              : theme.colorScheme.onSurfaceVariant,
        ),
      ),
      child: child,
    );
    return DecoratedBox(
      key: const ValueKey('themed-sidebar-surface'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [tokens.sidebarSurface, tokens.sidebarEnd],
        ),
      ),
      child: tokens.glass
          ? Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  tokens.imageAsset!,
                  fit: BoxFit.cover,
                  alignment: Alignment.centerLeft,
                  filterQuality: FilterQuality.high,
                ),
                GlassSurface(
                  radius: 0,
                  child: ColoredBox(
                    color: tokens.sidebarSurface.withValues(alpha: .72),
                    child: themedContent,
                  ),
                ),
              ],
            )
          : themedContent,
    );
  }
}
