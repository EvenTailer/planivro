import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/task_models.dart';
import '../../../shared/ui/planivro_theme_tokens.dart';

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
    final tokens = PlanivroThemeTokens.of(context);
    final foreground = today
        ? tokens.softAccentInk
        : Theme.of(context).colorScheme.onSurface;
    final scheme = Theme.of(context).colorScheme;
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
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  day == null
                      ? (weekly ? 'На неделю' : 'Без даты')
                      : DateFormat('EEEE', 'ru').format(day),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: today ? foreground : scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  day == null
                      ? '$count'
                      : DateFormat('d MMM', 'ru').format(day),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: foreground,
                  ),
                ),
                if (day != null)
                  Text(
                    today ? 'Сегодня · задач: $count' : 'Задач: $count',
                    style: TextStyle(
                      fontSize: 11,
                      color: today ? foreground : scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          if (onAdd != null)
            IconButton.outlined(
              key: ValueKey(key),
              tooltip: tooltip,
              onPressed: onAdd,
              style: IconButton.styleFrom(
                minimumSize: const Size(36, 36),
                maximumSize: const Size(44, 44),
                padding: const EdgeInsets.all(8),
                backgroundColor: today
                    ? Colors.white.withValues(alpha: .16)
                    : scheme.surface.withValues(alpha: .72),
                foregroundColor: today ? foreground : scheme.primary,
                side: BorderSide(
                  color: today
                      ? Colors.white.withValues(alpha: .32)
                      : scheme.outlineVariant.withValues(alpha: .8),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.add_rounded, size: 22),
            ),
        ],
      ),
    );
  }
}
