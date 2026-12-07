import 'package:material_ui/material_ui.dart';

import '../shared/ui/planivro_theme_tokens.dart';

/// Keep navigation mounted while its clipped viewport opens and closes.
class SidebarTransition extends StatelessWidget {
  const SidebarTransition({
    super.key,
    required this.visible,
    required this.child,
  });

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final motion =
        PlanivroThemeTokens.of(context).motionEnabled &&
        !MediaQuery.disableAnimationsOf(context) &&
        Theme.of(context).platform != TargetPlatform.android;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: visible ? 1 : 0),
      duration: motion ? const Duration(milliseconds: 420) : Duration.zero,
      curve: Curves.easeInOutCubic,
      child: RepaintBoundary(
        child: SizedBox(
          width: 240,
          child: LayoutBuilder(
            builder: (context, bounds) {
              final minimum =
                  640 * MediaQuery.textScalerOf(context).scale(14) / 14;
              return SingleChildScrollView(
                child: SizedBox(
                  height: bounds.maxHeight < minimum
                      ? minimum
                      : bounds.maxHeight,
                  child: child,
                ),
              );
            },
          ),
        ),
      ),
      builder: (_, progress, sidebar) => IgnorePointer(
        ignoring: !visible,
        child: ExcludeFocus(
          excluding: !visible,
          child: ExcludeSemantics(
            excluding: !visible,
            child: ClipRect(
              key: const ValueKey('sidebar-viewport'),
              child: Align(
                alignment: Alignment.centerLeft,
                widthFactor: progress,
                child: Opacity(
                  opacity: progress,
                  child: Transform.translate(
                    offset: Offset(-32 * (1 - progress), 0),
                    child: sidebar,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
