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
    TaskPriority.low =>
      dark ? const Color(0xFF8EC8FF) : const Color(0xFF205E9B),
    TaskPriority.medium =>
      dark ? const Color(0xFFF3C56C) : const Color(0xFF805000),
    TaskPriority.high =>
      dark ? const Color(0xFFFF9BA8) : const Color(0xFFA92740),
  };
  return context == null || priority == TaskPriority.none
      ? semantic
      : Color.lerp(semantic, PlanivroThemeTokens.of(context).cover, .04)!;
}

IconData priorityIcon(TaskPriority priority) => switch (priority) {
  TaskPriority.high => Icons.keyboard_double_arrow_up_rounded,
  TaskPriority.medium => Icons.drag_handle_rounded,
  TaskPriority.low => Icons.keyboard_arrow_down_rounded,
  TaskPriority.none => Icons.flag_outlined,
};

Color prioritySurface(TaskPriority priority, BuildContext context) =>
    Color.alphaBlend(
      priorityColor(priority, context).withValues(alpha: .14),
      PlanivroThemeTokens.of(context).taskSurface,
    );

class PriorityBadge extends StatelessWidget {
  const PriorityBadge(this.priority, {super.key});
  final TaskPriority priority;

  @override
  Widget build(BuildContext context) {
    final color = priorityColor(priority, context);
    return Container(
      key: ValueKey('priority-${priority.name}'),
      constraints: const BoxConstraints(minHeight: 36),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: prioritySurface(priority, context),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(priorityIcon(priority), size: 20, color: color),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              '${priorityLabel(priority)} приоритет',
              style: TextStyle(
                color: color,
                fontSize: 14,
                height: 1.4,
                fontWeight: FontWeight.w600,
              ),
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
                    priorityIcon(priority),
                    size: 20,
                    color: priorityColor(priority, context),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    priorityLabel(priority),
                    style: TextStyle(
                      color: priorityColor(priority, context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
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
                priorityIcon(value),
                size: 20,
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
