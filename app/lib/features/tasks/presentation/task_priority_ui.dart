import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/planivro_colors.dart';
import '../../../shared/ui/planivro_theme_tokens.dart';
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
  final semantic = switch (priority) {
    TaskPriority.none => dark ? const Color(0xFFA1A9B9) : PlanivroColors.muted,
    TaskPriority.low => dark ? const Color(0xFF75C9AA) : PlanivroColors.green,
    TaskPriority.medium =>
      dark ? const Color(0xFFE4B969) : PlanivroColors.amber,
    TaskPriority.high => dark ? const Color(0xFFFF8A96) : PlanivroColors.coral,
  };
  return context == null || priority == TaskPriority.none
      ? semantic
      : Color.lerp(
          Color.lerp(semantic, PlanivroThemeTokens.of(context).cover, .08),
          Theme.of(context).colorScheme.onSurface,
          .10,
        )!;
}

class PriorityBadge extends StatelessWidget {
  const PriorityBadge(this.priority, {super.key});
  final TaskPriority priority;

  @override
  Widget build(BuildContext context) {
    final color = priorityColor(priority, context);
    return Container(
      key: ValueKey('priority-${priority.name}'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            switch (priority) {
              TaskPriority.high => Icons.keyboard_double_arrow_up_rounded,
              TaskPriority.medium => Icons.remove_rounded,
              TaskPriority.low => Icons.keyboard_arrow_down_rounded,
              TaskPriority.none => Icons.flag_outlined,
            },
            size: 16,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            priorityLabel(priority),
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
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
