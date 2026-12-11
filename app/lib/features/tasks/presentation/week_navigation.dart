import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/calendar_bounds.dart';
import '../domain/task_models.dart';
import 'planning_cover.dart';

class WeekNavigation extends StatelessWidget {
  const WeekNavigation({
    super.key,
    required this.week,
    required this.onChanged,
    this.onSummary,
  });
  final DateTime week;
  final ValueChanged<DateTime> onChanged;
  final VoidCallback? onSummary;

  Future<void> _choose(BuildContext context) async {
    final date = await showDatePicker(
      context: context,
      initialDate: clampToSupportedDate(week),
      firstDate: firstSupportedDate,
      lastDate: lastSupportedDate,
      helpText: 'Выберите любую дату нужной недели',
      confirmText: 'Показать неделю',
    );
    if (date != null) onChanged(weekStart(date));
  }

  @override
  Widget build(BuildContext context) {
    final end = clampToSupportedDate(addCalendarDays(week, 6));
    final range =
        '${DateFormat('d MMM', 'ru').format(week)} — '
        '${DateFormat('d MMM yyyy', 'ru').format(end)}';
    return PlanningCover(
      title: 'Моя неделя',
      subtitle: range,
      controls: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Tooltip(
            message: 'Выбрать неделю',
            child: TextButton.icon(
              key: const ValueKey('open-week-calendar'),
              onPressed: () => _choose(context),
              icon: const Icon(Icons.calendar_month_outlined, size: 20),
              label: const Text('Календарь'),
            ),
          ),
          IconButton(
            tooltip: 'Предыдущая неделя',
            onPressed: isSupportedDate(addCalendarDays(week, -7))
                ? () => onChanged(addCalendarDays(week, -7))
                : null,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          IconButton(
            tooltip: 'Следующая неделя',
            onPressed: isSupportedDate(addCalendarDays(week, 7))
                ? () => onChanged(addCalendarDays(week, 7))
                : null,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
          Tooltip(
            message: 'Эта неделя',
            child: MediaQuery.sizeOf(context).width < 650
                ? IconButton(
                    onPressed: () => onChanged(weekStart(DateTime.now())),
                    icon: const Icon(Icons.today_outlined),
                  )
                : TextButton(
                    onPressed: () => onChanged(weekStart(DateTime.now())),
                    child: const Text('Эта неделя'),
                  ),
          ),
          if (onSummary != null)
            TextButton.icon(
              key: const ValueKey('open-task-summary'),
              onPressed: onSummary,
              icon: const Icon(Icons.bar_chart_rounded, size: 20),
              label: const Text('Итоги'),
            ),
        ],
      ),
    );
  }
}
