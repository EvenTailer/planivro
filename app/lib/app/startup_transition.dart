import 'package:material_ui/material_ui.dart';

import '../features/settings/presentation/settings_controller.dart';
import '../shared/ui/planivro_brand.dart';
import 'planivro_theme.dart';

/// Plays once while initialization runs, without delaying account restoration.
class StartupTransition extends StatefulWidget {
  const StartupTransition({
    super.key,
    required this.settings,
    required this.child,
  });
  final SettingsController settings;
  final Widget child;

  @override
  State<StartupTransition> createState() => _StartupTransitionState();
}

class _StartupTransitionState extends State<StartupTransition>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  );

  bool get _reduced =>
      !widget.settings.motionEnabled ||
      WidgetsBinding
          .instance
          .platformDispatcher
          .accessibilityFeatures
          .disableAnimations;

  @override
  void initState() {
    super.initState();
    if (_reduced) {
      _animation.value = 1;
    } else {
      _animation.forward();
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_animation, widget.settings]),
    builder: (context, _) {
      final finished = _reduced || _animation.isCompleted;
      final progress = Curves.easeOutCubic.transform(
        (_animation.value / .7).clamp(0.0, 1.0),
      );
      return Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ExcludeSemantics(
              excluding: !finished,
              child: ExcludeFocus(
                excluding: !finished,
                child: IgnorePointer(ignoring: !finished, child: widget.child),
              ),
            ),
            if (!finished)
              Opacity(
                opacity: (1 - (_animation.value - .75) / .25).clamp(0.0, 1.0),
                child: MaterialApp(
                  key: const ValueKey('startup-brand'),
                  debugShowCheckedModeBanner: false,
                  themeMode: widget.settings.mode,
                  theme: planivroTheme(
                    appearanceId: widget.settings.appearanceId,
                  ),
                  darkTheme: planivroTheme(
                    dark: true,
                    appearanceId: widget.settings.appearanceId,
                  ),
                  home: Scaffold(
                    body: Center(
                      child: Opacity(
                        opacity: progress,
                        child: Transform.translate(
                          offset: Offset(0, 12 * (1 - progress)),
                          child: const Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(width: 220, child: PlanivroBrand()),
                              SizedBox(height: 20),
                              Text('Место для ваших планов'),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}
