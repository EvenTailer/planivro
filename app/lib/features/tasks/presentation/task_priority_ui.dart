import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/planivro_colors.dart';
import '../domain/task_models.dart';

String priorityLabel(TaskPriority priority) => switch (priority) {
  TaskPriority.none => 'Без приоритета',
  TaskPriority.low => 'Низкий',
  TaskPriority.medium => 'Средний',
  TaskPriority.high => 'Высокий',
};

Color priorityColor(TaskPriority priority, [BuildContext? context]) {
  final dark =
      context != null && Theme.of(context).brightness == Brightness.dark;
  return switch (priority) {
    TaskPriority.none => dark ? const Color(0xFFA1A9B9) : PlanivroColors.muted,
    TaskPriority.low => dark ? const Color(0xFF75C9AA) : PlanivroColors.green,
    TaskPriority.medium =>
      dark ? const Color(0xFFE4B969) : PlanivroColors.amber,
    TaskPriority.high => dark ? const Color(0xFFFF8A96) : PlanivroColors.coral,
  };
}

class TaskPriorityPicker extends StatelessWidget {
  const TaskPriorityPicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final TaskPriority value;
  final ValueChanged<TaskPriority>? onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Expanded(
        child: Text('Приоритет', style: TextStyle(fontWeight: FontWeight.w500)),
      ),
      PopupMenuButton<TaskPriority>(
        key: const ValueKey('task-priority-picker'),
        tooltip: 'Выбрать приоритет',
        initialValue: value,
        enabled: onChanged != null,
        onSelected: onChanged,
        itemBuilder: (_) => [
          for (final priority in TaskPriority.values)
            PopupMenuItem(
              value: priority,
              child: Row(
                children: [
                  Icon(
                    Icons.flag_outlined,
                    size: 16,
                    color: priorityColor(priority, context),
                  ),
                  const SizedBox(width: 8),
                  Text(priorityLabel(priority)),
                ],
              ),
            ),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.flag_outlined,
                size: 16,
                color: priorityColor(value, context),
              ),
              const SizedBox(width: 8),
              Text(priorityLabel(value)),
              const SizedBox(width: 4),
              const Icon(Icons.expand_more, size: 16),
            ],
          ),
        ),
      ),
    ],
  );
}
