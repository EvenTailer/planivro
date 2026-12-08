import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/planivro_theme_tokens.dart';
import '../domain/task_models.dart';

typedef ReorderDayTask = void Function(
  TaskOccurrence moving,
  TaskOccurrence anchor,
  bool after,
);

class DayTaskCards extends StatelessWidget {
  const DayTaskCards({
    super.key,
    required this.items,
    required this.card,
    required this.padding,
    required this.spacing,
    this.controller,
    this.onReorder,
  });

  final List<TaskOccurrence> items;
  final Widget Function(TaskOccurrence) card;
  final EdgeInsets padding;
  final double spacing;
  final ScrollController? controller;
  final ReorderDayTask? onReorder;

  @override
  Widget build(BuildContext context) => ListView.builder(
    primary: false,
    controller: controller,
    padding: padding.copyWith(bottom: 0),
    itemCount: items.length + 1,
    itemBuilder: (_, index) {
      final tail = index == items.length;
      final child = tail
          ? SizedBox(height: padding.bottom)
          : Padding(
              padding: EdgeInsets.only(bottom: spacing),
              child: card(items[index]),
            );
      final reorder = onReorder;
      if (reorder == null || items.isEmpty) return child;
      final anchor = tail ? items.last : items[index];
      return _TaskInsertionTarget(
        key: ValueKey((anchor.key, tail)),
        anchor: anchor,
        tail: tail,
        onReorder: reorder,
        child: child,
      );
    },
  );
}

class _TaskInsertionTarget extends StatefulWidget {
  const _TaskInsertionTarget({
    super.key,
    required this.anchor,
    required this.tail,
    required this.onReorder,
    required this.child,
  });

  final TaskOccurrence anchor;
  final bool tail;
  final ReorderDayTask onReorder;
  final Widget child;

  @override
  State<_TaskInsertionTarget> createState() => _TaskInsertionTargetState();
}

class _TaskInsertionTargetState extends State<_TaskInsertionTarget> {
  bool? _after;

  bool _isBelowMiddle(Offset pointer) {
    if (widget.tail) return true;
    final box = context.findRenderObject()! as RenderBox;
    return box.globalToLocal(pointer).dy >= box.size.height / 2;
  }

  @override
  Widget build(BuildContext context) => DragTarget<TaskOccurrence>(
    onWillAcceptWithDetails: (details) =>
        details.data.date == widget.anchor.date &&
        details.data.key != widget.anchor.key,
    onMove: (details) {
      final after = _isBelowMiddle(details.offset);
      if (after != _after) setState(() => _after = after);
    },
    onLeave: (_) {
      if (_after != null) setState(() => _after = null);
    },
    onAcceptWithDetails: (details) {
      final after = _isBelowMiddle(details.offset);
      setState(() => _after = null);
      widget.onReorder(details.data, widget.anchor, after);
    },
    builder: (context, candidates, _) => Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        if (candidates.isNotEmpty && _after != null)
          Positioned(
            left: 0,
            right: 0,
            top: widget.tail || !_after! ? 0 : null,
            bottom: !widget.tail && _after! ? 0 : null,
            child: IgnorePointer(
              child: Container(
                key: const ValueKey('task-insertion-line'),
                height: 3,
                decoration: BoxDecoration(
                  color: PlanivroThemeTokens.of(context).dragAccent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
