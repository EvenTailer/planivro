import 'package:material_ui/material_ui.dart';

import '../domain/task_models.dart';

class TaskChecklist extends StatefulWidget {
  const TaskChecklist({
    super.key,
    required this.items,
    required this.ink,
    required this.onToggle,
    required this.onAdd,
    this.seriesOnly = false,
    this.dense = false,
  });
  final List<TaskSubtask> items;
  final Color ink;
  final ValueChanged<TaskSubtask> onToggle;
  final VoidCallback onAdd;
  final bool seriesOnly;
  final bool dense;

  @override
  State<TaskChecklist> createState() => _TaskChecklistState();
}

class _TaskChecklistState extends State<TaskChecklist> {
  bool _expanded = false;
  bool _collapsed = true;

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final completed = items.where((item) => item.completed).length;
    final shown = _expanded ? items : items.take(3);
    return Padding(
      padding: EdgeInsets.only(top: widget.dense ? 4 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Divider(color: widget.ink.withValues(alpha: .18)),
          Row(
            children: [
              IconButton(
                padding: widget.dense ? EdgeInsets.zero : null,
                constraints: widget.dense
                    ? const BoxConstraints.tightFor(width: 32, height: 44)
                    : null,
                key: const ValueKey('toggle-subtasks'),
                tooltip: _collapsed ? 'Показать подзадачи' : 'Скрыть подзадачи',
                onPressed: () => setState(() => _collapsed = !_collapsed),
                icon: Icon(
                  _collapsed
                      ? Icons.checklist_rounded
                      : Icons.expand_less_rounded,
                  size: 18,
                  color: widget.ink,
                ),
              ),
              SizedBox(width: widget.dense ? 2 : 6),
              Expanded(
                child: Tooltip(
                  message: 'Подзадачи: выполнено $completed из ${items.length}',
                  child: LayoutBuilder(
                    builder: (context, bounds) => Text(
                      bounds.maxWidth < 110
                          ? '$completed/${items.length}'
                          : 'Подзадачи $completed/${items.length}',
                      maxLines: 1,
                      style: TextStyle(fontSize: 12, color: widget.ink),
                    ),
                  ),
                ),
              ),
              if (!widget.dense)
                IconButton(
                  tooltip: 'Добавить подзадачу',
                  onPressed: widget.onAdd,
                  icon: Icon(Icons.add_rounded, size: 18, color: widget.ink),
                ),
            ],
          ),
          if (!_collapsed && widget.seriesOnly)
            Text(
              'Отметки доступны в «Сегодня» и «Неделя»',
              style: TextStyle(fontSize: 12, color: widget.ink),
            ),
          if (!_collapsed)
            for (final item in shown)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: widget.dense ? 28 : 48,
                    height: 48,
                    child: Checkbox(
                      value: item.completed,
                      semanticLabel:
                          '${item.completed ? 'Вернуть подзадачу' : 'Выполнить подзадачу'}: ${item.title}',
                      onChanged: widget.seriesOnly
                          ? null
                          : (_) => widget.onToggle(item),
                      activeColor: widget.ink,
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10, bottom: 8),
                      child: Text(
                        item.title,
                        style: TextStyle(
                          fontSize: 13,
                          color: widget.ink,
                          decoration: item.completed
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
          if (!_collapsed && items.length > 3)
            TextButton(
              style: TextButton.styleFrom(foregroundColor: widget.ink),
              onPressed: () => setState(() => _expanded = !_expanded),
              child: Text(_expanded ? 'Свернуть' : 'Ещё ${items.length - 3}'),
            ),
        ],
      ),
    );
  }
}
