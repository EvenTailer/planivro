import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/workspace/workspace_controller.dart';
import '../../../shared/ui/planivro_theme_tokens.dart';
import 'task_card.dart';

class BoardTaskCard extends StatelessWidget {
  const BoardTaskCard({
    super.key,
    required this.occurrence,
    required this.workspace,
    this.onOpenNote,
    this.dense = false,
  });

  final TaskOccurrence occurrence;
  final WorkspaceController workspace;
  final ValueChanged<String>? onOpenNote;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final accent = PlanivroThemeTokens.of(context).dragAccent;
    Widget card({
      Widget Function(Widget)? wrapHeader,
      bool dragPreview = false,
    }) => TaskCard(
      occurrence: occurrence,
      workspace: workspace,
      onOpenNote: onOpenNote,
      dense: dense,
      wrapHeader: wrapHeader,
      dragPreview: dragPreview,
    );
    final feedback = Material(
      type: MaterialType.transparency,
      child: SizedBox(
        key: const ValueKey('task-drag-preview'),
        width: dense ? 176 : 240,
        child: card(dragPreview: true),
      ),
    );
    return card(
      wrapHeader: (header) => _TaskHeaderDraggable(
        data: occurrence,
        feedback: feedback,
        childWhenDragging: MouseRegion(
          cursor: SystemMouseCursors.grabbing,
          child: DecoratedBox(
            key: const ValueKey('task-drag-source'),
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: .14),
              border: Border(bottom: BorderSide(color: accent, width: 2)),
            ),
            child: header,
          ),
        ),
        child: MouseRegion(cursor: SystemMouseCursors.grab, child: header),
      ),
    );
  }
}

class _TaskHeaderDraggable extends Draggable<TaskOccurrence> {
  const _TaskHeaderDraggable({
    required TaskOccurrence super.data,
    required super.feedback,
    required super.child,
    required super.childWhenDragging,
  }) : super(
         maxSimultaneousDrags: 1,
         dragAnchorStrategy: pointerDragAnchorStrategy,
         onDragStarted: HapticFeedback.mediumImpact,
         hitTestBehavior: HitTestBehavior.opaque,
       );

  @override
  MultiDragGestureRecognizer createRecognizer(
    GestureMultiDragStartCallback onStart,
  ) => _TaskHeaderDragRecognizer()..onStart = onStart;
}

class _TaskHeaderDragRecognizer extends ImmediateMultiDragGestureRecognizer {
  final _touch = DelayedMultiDragGestureRecognizer(
    delay: const Duration(milliseconds: 1100),
  );

  @override
  MultiDragPointerState createNewPointerState(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.touch) {
      return super.createNewPointerState(event);
    }
    _touch.gestureSettings = gestureSettings;
    return _touch.createNewPointerState(event);
  }

  @override
  void dispose() {
    _touch.dispose();
    super.dispose();
  }
}
