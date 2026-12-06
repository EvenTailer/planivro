import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/planivro_colors.dart';
import '../domain/task_models.dart';

String priorityLabel(TaskPriority priority) => switch (priority) {
  TaskPriority.none => 'Без приоритета',
  TaskPriority.low => 'Низкий',
  TaskPriority.medium => 'Средний',
  TaskPriority.high => 'Высокий',
};

Color priorityColor(TaskPriority priority) => switch (priority) {
  TaskPriority.none => PlanivroColors.muted,
  TaskPriority.low => PlanivroColors.green,
  TaskPriority.medium => PlanivroColors.amber,
  TaskPriority.high => PlanivroColors.coral,
};

class TaskPriorityPicker extends StatelessWidget {
  const TaskPriorityPicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final TaskPriority value;
  final ValueChanged<TaskPriority>? onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('Приоритет', style: TextStyle(fontWeight: FontWeight.w600)),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final priority in TaskPriority.values)
            ChoiceChip(
              showCheckmark: false,
              label: Text(priorityLabel(priority)),
              avatar: Icon(
                Icons.flag_outlined,
                size: 18,
                color: priorityColor(priority),
              ),
              selected: value == priority,
              selectedColor: priorityColor(priority).withValues(alpha: .10),
              onSelected: onChanged == null
                  ? null
                  : (_) => onChanged!(priority),
            ),
        ],
      ),
    ],
  );
}
