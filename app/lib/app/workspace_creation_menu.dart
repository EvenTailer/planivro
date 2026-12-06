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
    final scheme = Theme.of(context).colorScheme;
    final animate =
        PlanivroThemeTokens.of(context).motionEnabled &&
        !MediaQuery.disableAnimationsOf(context);
    final duration = animate
        ? const Duration(milliseconds: 240)
        : Duration.zero;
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IgnorePointer(
                ignoring: !_expanded,
                child: ExcludeFocus(
                  excluding: !_expanded,
                  child: AnimatedSwitcher(
                    duration: duration,
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeIn,
                    transitionBuilder: (child, animation) => AnimatedBuilder(
                      animation: animation,
                      child: RepaintBoundary(child: child),
                      builder: (context, child) => Opacity(
                        opacity: animation.value,
                        child: Transform.translate(
                          offset: Offset(
                            0,
                            (12 * (1 - animation.value)).roundToDouble(),
                          ),
                          child: child,
                        ),
                      ),
                    ),
                    child: _expanded
                        ? Padding(
                            key: const ValueKey('global-create-menu'),
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Material(
                              color: scheme.surface,
                              elevation: 8,
                              shadowColor: Colors.black.withValues(alpha: .12),
                              borderRadius: BorderRadius.circular(16),
                              clipBehavior: Clip.antiAlias,
                              child: SizedBox(
                                width: 212,
                                child: Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _action(
                                        'create-task-action',
                                        'Задача',
                                        'Добавить задачу',
                                        Icons.check_circle_outline_rounded,
                                        widget.onTask,
                                      ),
                                      _action(
                                        'create-note-action',
                                        'Заметка',
                                        'Добавить заметку',
                                        Icons.note_add_outlined,
                                        widget.onNote,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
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
                  child: AnimatedRotation(
                    turns: _expanded ? .125 : 0,
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    child: const Icon(Icons.add_rounded, size: 30),
                  ),
                ),
              ),
            ],
          ),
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
  ) => Tooltip(
    message: tooltip,
    child: ListTile(
      key: ValueKey(key),
      minTileHeight: 48,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          icon,
          size: 20,
          color: Theme.of(context).colorScheme.onPrimaryContainer,
        ),
      ),
      horizontalTitleGap: 10,
      title: Text(
        title,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      ),
      onTap: () => _create(action),
    ),
  );
}
