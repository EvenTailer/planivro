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
                ? const Duration(milliseconds: 380)
                : Duration.zero,
            curve: Curves.easeInOutCubic,
            builder: (_, progress, _) => SizedBox(
              // Reserve the hover bridge immediately so a fast move to an
              // appearing action does not dismiss the menu mid-transition.
              width: _expanded || progress > 0 ? 220 : 56,
              height: _expanded || progress > 0 ? 188 : 56,
              child: Stack(
                alignment: Alignment.bottomRight,
                clipBehavior: Clip.none,
                children: [
                  if (progress > 0)
                    Positioned(
                      right: 0,
                      bottom: 72,
                      child: IgnorePointer(
                        ignoring: !_expanded,
                        child: ExcludeFocus(
                          excluding: !_expanded,
                          child: Column(
                            key: const ValueKey('global-create-menu'),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _reveal(
                                progress,
                                .16,
                                'create-task-motion',
                                _action(
                                  'create-task-action',
                                  'Задача',
                                  'Добавить задачу',
                                  Icons.check_circle_outline_rounded,
                                  widget.onTask,
                                ),
                              ),
                              const SizedBox(height: 8),
                              _reveal(
                                progress,
                                0,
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
                  Semantics(
                    expanded: _expanded,
                    child: FloatingActionButton(
                      key: const ValueKey('global-create-button'),
                      heroTag: 'workspace-create',
                      tooltip: 'Создать',
                      shape: const CircleBorder(),
                      backgroundColor: tokens.softAccent,
                      foregroundColor: tokens.softAccentInk,
                      elevation: 2,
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
        offset: Offset(24 * (1 - eased) * (1 - eased), 32 * (1 - eased)),
        child: Transform.scale(
          scale: .88 + .12 * eased,
          alignment: Alignment.bottomRight,
          child: child,
        ),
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
    final scheme = Theme.of(context).colorScheme;
    final tokens = PlanivroThemeTokens.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: scheme.surface.withValues(alpha: .94),
        elevation: 4,
        shadowColor: Colors.black.withValues(alpha: .10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .5)),
        ),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: 212,
          child: ListTile(
            key: ValueKey(key),
            minTileHeight: 52,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14),
            leading: Icon(icon, size: 22, color: tokens.softAccentInk),
            horizontalTitleGap: 12,
            title: Text(
              title,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
            onTap: () => _create(action),
          ),
        ),
      ),
    );
  }
}
