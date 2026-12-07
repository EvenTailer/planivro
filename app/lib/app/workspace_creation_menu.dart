import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../shared/ui/planivro_theme_tokens.dart';

class WorkspaceCreationMenu extends StatefulWidget {
  const WorkspaceCreationMenu({
    super.key,
    required this.onTask,
    required this.onNote,
  });
  final VoidCallback onTask;
  final VoidCallback onNote;

  @override
  State<WorkspaceCreationMenu> createState() => _WorkspaceCreationMenuState();
}

class _WorkspaceCreationMenuState extends State<WorkspaceCreationMenu> {
  final _focus = FocusNode(debugLabel: 'Workspace creation menu');
  bool _hovered = false;
  bool _pinned = false;
  bool _dismissed = false;
  bool get _expanded => !_dismissed && (_hovered || _pinned);

  void _dismiss() => setState(() {
    _pinned = false;
    _dismissed = true;
  });
  void _create(VoidCallback action) {
    _dismiss();
    action();
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = PlanivroThemeTokens.of(context);
    final scheme = Theme.of(context).colorScheme;
    final animate =
        tokens.motionEnabled && !MediaQuery.disableAnimationsOf(context);
    return TapRegion(
      onTapOutside: (_) {
        if (_expanded) _dismiss();
      },
      child: Focus(
        focusNode: _focus,
        onKeyEvent: (_, event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.escape) {
            _dismiss();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: MouseRegion(
          onEnter: (_) => setState(() {
            _hovered = true;
            _dismissed = false;
          }),
          onExit: (_) => setState(() => _hovered = false),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: _expanded ? 1 : 0),
            duration: animate
                ? const Duration(milliseconds: 440)
                : Duration.zero,
            curve: Curves.easeOutCubic,
            builder: (_, progress, _) => SizedBox(
              // An immediate hover bridge keeps the appearing actions reachable.
              width: _expanded || progress > 0 ? 240 : 56,
              height: _expanded || progress > 0 ? 204 : 56,
              child: Stack(
                alignment: Alignment.bottomRight,
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      key: const ValueKey('create-morph-surface'),
                      width: 56 + 184 * progress,
                      height: 56 + 148 * progress,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28 - 6 * progress),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: .10),
                            blurRadius: 8 + 16 * progress,
                            offset: Offset(0, 3 + 5 * progress),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(28 - 6 * progress),
                        child: BackdropFilter(
                          enabled:
                              progress > 0 &&
                              Theme.of(context).platform !=
                                  TargetPlatform.android,
                          filter: ImageFilter.blur(
                            sigmaX: 16 * progress,
                            sigmaY: 16 * progress,
                          ),
                          child: ColoredBox(
                            color: Color.lerp(
                              tokens.softAccent,
                              scheme.surface.withValues(alpha: .92),
                              progress,
                            )!,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (progress > 0)
                    Positioned.fill(
                      child: ClipPath(
                        clipper: _CreationPanelClipper(progress),
                        child: Stack(
                          children: [
                            if (progress > 0)
                              Positioned(
                                left: 12,
                                right: 12,
                                bottom: 72,
                                child: IgnorePointer(
                                  ignoring: !_expanded,
                                  child: ExcludeFocus(
                                    excluding: !_expanded,
                                    child: ExcludeSemantics(
                                      excluding: !_expanded,
                                      child: Column(
                                        key: const ValueKey(
                                          'global-create-menu',
                                        ),
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          _reveal(
                                            progress,
                                            .34,
                                            'create-task-motion',
                                            _action(
                                              'create-task-action',
                                              'Задача',
                                              'Добавить задачу',
                                              Icons
                                                  .check_circle_outline_rounded,
                                              widget.onTask,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          _reveal(
                                            progress,
                                            .18,
                                            'create-note-motion',
                                            _action(
                                              'create-note-action',
                                              'Заметка',
                                              'Добавить заметку',
                                              Icons.note_add_outlined,
                                              widget.onNote,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            if (progress > 0)
                              Positioned(
                                left: 20,
                                bottom: 22,
                                child: IgnorePointer(
                                  child: Opacity(
                                    opacity: progress,
                                    child: Text(
                                      'Создать',
                                      style: TextStyle(
                                        color: scheme.onSurfaceVariant,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  Semantics(
                    expanded: _expanded,
                    child: FloatingActionButton(
                      key: const ValueKey('global-create-button'),
                      heroTag: 'workspace-create',
                      tooltip: _expanded ? 'Закрыть создание' : 'Создать',
                      shape: const CircleBorder(),
                      backgroundColor: tokens.softAccent.withValues(
                        alpha: 1 - .65 * progress,
                      ),
                      foregroundColor: tokens.softAccentInk,
                      elevation: 0,
                      hoverElevation: 0,
                      focusElevation: 0,
                      highlightElevation: 0,
                      onPressed: () {
                        setState(() {
                          if (_pinned) {
                            _pinned = false;
                            _dismissed = true;
                          } else {
                            _pinned = true;
                            _dismissed = false;
                          }
                        });
                        if (_pinned) _focus.requestFocus();
                      },
                      child: Transform.rotate(
                        angle: progress * .7853981634,
                        child: const Icon(Icons.add_rounded, size: 30),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _reveal(double progress, double delay, String key, Widget child) {
    final value = ((progress - delay) / (1 - delay)).clamp(0.0, 1.0);
    final eased = Curves.easeOutCubic.transform(value);
    return Opacity(
      opacity: value,
      child: Transform.translate(
        key: ValueKey(key),
        offset: Offset(18 * (1 - eased), 10 * (1 - eased)),
        child: child,
      ),
    );
  }

  Widget _action(
    String key,
    String title,
    String tooltip,
    IconData icon,
    VoidCallback action,
  ) {
    final tokens = PlanivroThemeTokens.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          key: ValueKey(key),
          minTileHeight: 52,
          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: tokens.softAccent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 22, color: tokens.softAccentInk),
          ),
          horizontalTitleGap: 12,
          title: Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          onTap: () => _create(action),
        ),
      ),
    );
  }
}

class _CreationPanelClipper extends CustomClipper<Path> {
  const _CreationPanelClipper(this.progress);
  final double progress;

  @override
  Path getClip(Size size) => Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(184 * (1 - progress), 148 * (1 - progress), 240, 204),
        Radius.circular(28 - 6 * progress),
      ),
    );

  @override
  bool shouldReclip(_CreationPanelClipper oldClipper) =>
      oldClipper.progress != progress;
}
