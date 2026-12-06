import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/planivro_colors.dart';
import '../domain/task_models.dart';

class WeekColumnHeader extends StatelessWidget {
  const WeekColumnHeader({
    super.key,
    required this.date,
    required this.weekly,
    required this.count,
    required this.onAdd,
  });
  final DateTime? date;
  final bool weekly;
  final int count;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final day = date;
    final today = day != null && DateUtils.isSameDay(day, DateTime.now());
    final title = weekly
        ? 'На неделю'
        : day == null
        ? 'Без даты'
        : DateFormat('EEEE', 'ru').format(day);
    final subtitle = weekly
        ? 'Без конкретного дня'
        : day == null
        ? 'Когда будет удобно'
        : today
        ? 'Сегодня'
        : DateFormat('MMMM', 'ru').format(day);
    final key = weekly
        ? 'add-weekly'
        : day == null
        ? 'add-unscheduled'
        : 'add-${dateKey(day)}';
    final tooltip = weekly
        ? 'Добавить задачу на неделю'
        : day == null
        ? 'Добавить задачу без даты'
        : 'Добавить на ${DateFormat('d MMMM', 'ru').format(day)}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: today ? PlanivroColors.blue : Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: day == null
                ? Icon(
                    weekly ? Icons.date_range_outlined : Icons.inbox_outlined,
                    color: PlanivroColors.blue,
                    size: 21,
                  )
                : Text(
                    '${day.day}',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: today ? Colors.white : PlanivroColors.ink,
                    ),
                  ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: today ? PlanivroColors.blue : PlanivroColors.muted,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '$count',
            style: const TextStyle(fontSize: 12, color: PlanivroColors.muted),
          ),
          IconButton.filledTonal(
            key: ValueKey(key),
            tooltip: tooltip,
            onPressed: onAdd,
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: PlanivroColors.blue,
            ),
            icon: const Icon(Icons.add, size: 20),
          ),
        ],
      ),
    );
  }
}
