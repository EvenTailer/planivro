import 'package:material_ui/material_ui.dart';

import '../shared/ui/planivro_theme_tokens.dart';

/// The unboxed toggle sits next to the navigation boundary, not in a colored tile.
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
    return IconButton(
      key: const ValueKey('toggle-sidebar'),
      tooltip: desktop
          ? (visible ? 'Скрыть меню' : 'Показать меню')
          : 'Открыть меню',
      onPressed: onPressed,
      style: IconButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
        backgroundColor: Colors.transparent,
        side: BorderSide.none,
      ),
      icon: TweenAnimationBuilder<double>(
        tween: Tween(end: desktop && visible ? 1 : 0),
        duration: motion ? const Duration(milliseconds: 320) : Duration.zero,
        curve: Curves.easeInOutCubic,
        builder: (_, value, _) => AnimatedIcon(
          icon: AnimatedIcons.menu_arrow,
          progress: AlwaysStoppedAnimation(value),
          size: 22,
        ),
      ),
    );
  }
}
