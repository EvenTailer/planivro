import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/planivro_colors.dart';
import '../domain/calendar_bounds.dart';
import '../domain/task_models.dart';

class WeekNavigation extends StatelessWidget {
  const WeekNavigation({
    super.key,
    required this.week,
    required this.onChanged,
  });
  final DateTime week;
  final ValueChanged<DateTime> onChanged;

  Future<void> _choose(BuildContext context) async {
    final date = await showDatePicker(
      context: context,
      initialDate: clampToSupportedDate(week),
      firstDate: firstSupportedDate,
      lastDate: lastSupportedDate,
      helpText: 'Любая дата нужной недели',
      confirmText: 'Показать неделю',
    );
    if (date != null) onChanged(weekStart(date));
  }

  @override
  Widget build(BuildContext context) {
    final end = clampToSupportedDate(addCalendarDays(week, 6));
    final compact = MediaQuery.sizeOf(context).width < 700;
    final range = compact
        ? '${DateFormat('d.M', 'ru').format(week)} — ${DateFormat('d.M.yyyy', 'ru').format(end)}'
        : '${DateFormat('d MMM', 'ru').format(week)} — ${DateFormat('d MMM yyyy', 'ru').format(end)}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Row(
          children: [
            IconButton.outlined(
              tooltip: 'Предыдущая неделя',
              onPressed: isSupportedDate(addCalendarDays(week, -7))
                  ? () => onChanged(addCalendarDays(week, -7))
                  : null,
              style: _arrowStyle,
              icon: const Icon(Icons.chevron_left_rounded, size: 20),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Tooltip(
                message: 'Выбрать неделю',
                child: OutlinedButton(
                  onPressed: () => _choose(context),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.calendar_month_outlined,
                        size: 18,
                        color: PlanivroColors.blue,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          range,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          semanticsLabel:
                              'Неделя с ${DateFormat('d MMMM yyyy', 'ru').format(week)}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            IconButton.outlined(
              tooltip: 'Следующая неделя',
              onPressed: isSupportedDate(addCalendarDays(week, 7))
                  ? () => onChanged(addCalendarDays(week, 7))
                  : null,
              style: _arrowStyle,
              icon: const Icon(Icons.chevron_right_rounded, size: 20),
            ),
            const SizedBox(width: 4),
            IconButton(
              key: const ValueKey('open-week-calendar'),
              tooltip: 'Открыть календарь',
              onPressed: () => _choose(context),
              icon: const Icon(
                Icons.calendar_month_outlined,
                color: PlanivroColors.blue,
                size: 18,
              ),
            ),
            if (!compact)
              TextButton(
                onPressed: () => onChanged(weekStart(DateTime.now())),
                child: const Tooltip(
                  message: 'Эта неделя',
                  child: Text('Сегодня'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  ButtonStyle get _arrowStyle => IconButton.styleFrom(
    minimumSize: const Size(32, 32),
    backgroundColor: Colors.transparent,
    foregroundColor: PlanivroColors.blue,
  );
}
