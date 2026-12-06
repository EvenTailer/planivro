import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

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
    final label = weekly
        ? 'На неделю'
        : day == null
        ? 'Без даты'
        : DateFormat('EEE, d MMM', 'ru').format(day);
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
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 0, 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        children: [
          if (today)
            Container(
              width: 6,
              height: 6,
              margin: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(
                color: scheme.primary,
                shape: BoxShape.circle,
              ),
            ),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: today ? scheme.primary : scheme.onSurface,
              ),
            ),
          ),
          Text(
            '$count',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(width: 4),
          IconButton(
            key: ValueKey(key),
            tooltip: tooltip,
            onPressed: onAdd,
            style: IconButton.styleFrom(
              backgroundColor: Colors.transparent,
              minimumSize: const Size(32, 32),
              padding: const EdgeInsets.all(6),
            ),
            icon: const Icon(Icons.add, size: 18),
          ),
        ],
      ),
    );
  }
}
