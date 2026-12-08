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
    Widget card({Widget Function(Widget)? wrapHeader}) => TaskCard(
      occurrence: occurrence,
      workspace: workspace,
      onOpenNote: onOpenNote,
      dense: dense,
      wrapHeader: wrapHeader,
    );
    final feedback = Material(
      type: MaterialType.transparency,
      child: SizedBox(width: dense ? 176 : 240, child: card()),
    );
    return card(
      wrapHeader: (header) => LongPressDraggable<TaskOccurrence>(
        delay: const Duration(milliseconds: 1100),
        data: occurrence,
        maxSimultaneousDrags: 1,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        feedback: feedback,
        hitTestBehavior: HitTestBehavior.opaque,
        child: MouseRegion(cursor: SystemMouseCursors.grab, child: header),
      ),
    );
  }
}
