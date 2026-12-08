import 'package:material_ui/material_ui.dart';

import '../../../app/workspace/workspace_controller.dart';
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
    Widget card({Widget? handle}) => TaskCard(
      occurrence: occurrence,
      workspace: workspace,
      onOpenNote: onOpenNote,
      dense: dense,
      dragHandle: handle,
    );
    final feedback = Material(
      type: MaterialType.transparency,
      child: SizedBox(width: dense ? 176 : 240, child: card()),
    );
    final taskCard = card(
      handle: Draggable<TaskOccurrence>(
        key: const ValueKey('task-drag-handle'),
        data: occurrence,
        maxSimultaneousDrags: 1,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        feedback: feedback,
        hitTestBehavior: HitTestBehavior.opaque,
        child: MouseRegion(
          cursor: SystemMouseCursors.grab,
          child: Tooltip(
            message: 'Перетащить задачу на другой день',
            triggerMode: TooltipTriggerMode.manual,
            child: SizedBox(
              width: dense ? 44 : 32,
              height: dense ? 28 : 40,
              child: Icon(
                Icons.drag_indicator_rounded,
                size: 18,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
    return LongPressDraggable<TaskOccurrence>(
      data: occurrence,
      maxSimultaneousDrags: 1,
      delay: const Duration(milliseconds: 220),
      feedback: feedback,
      childWhenDragging: Opacity(opacity: .35, child: taskCard),
      child: taskCard,
    );
  }
}
