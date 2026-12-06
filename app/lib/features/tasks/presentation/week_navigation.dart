import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../app/workspace/workspace_controller.dart';
import '../domain/calendar_bounds.dart';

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
      initialEntryMode: DatePickerEntryMode.input,
      helpText: 'Любая дата нужной недели',
      confirmText: 'Показать неделю',
    );
    if (date != null) onChanged(weekStart(date));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          IconButton(
            tooltip: 'Предыдущая неделя',
            onPressed: isSupportedDate(addCalendarDays(week, -7))
                ? () => onChanged(addCalendarDays(week, -7))
                : null,
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Text(
              '${DateFormat('d MMM', 'ru').format(week)} — ${DateFormat('d MMM yyyy', 'ru').format(clampToSupportedDate(addCalendarDays(week, 6)))}',
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
          IconButton(
            tooltip: 'Следующая неделя',
            onPressed: isSupportedDate(addCalendarDays(week, 7))
                ? () => onChanged(addCalendarDays(week, 7))
                : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          TextButton.icon(
            onPressed: () => _choose(context),
            icon: const Icon(Icons.calendar_month_outlined, size: 18),
            label: const Text('Выбрать неделю'),
          ),
          TextButton(
            onPressed: () => onChanged(weekStart(DateTime.now())),
            child: const Text('Эта неделя'),
          ),
        ],
      ),
    ],
  );
}
