import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/workspace/workspace_controller.dart';
import '../domain/calendar_bounds.dart';

class TaskRepeatDialog extends StatefulWidget {
  const TaskRepeatDialog({super.key, required this.start, required this.rule});
  final DateTime start;
  final RecurrenceRule rule;
  @override
  State<TaskRepeatDialog> createState() => _TaskRepeatDialogState();
}

class _TaskRepeatDialogState extends State<TaskRepeatDialog> {
  late RepeatFrequency _frequency = widget.rule.frequency;
  late final Set<int> _days = widget.rule.weekdays.isEmpty
      ? {widget.start.weekday}
      : {...widget.rule.weekdays};
  late bool _hasEnd = widget.rule.until != null;
  late DateTime _until = clampToSupportedDate(
    widget.rule.until == null || widget.rule.until!.isBefore(widget.start)
        ? addCalendarDays(widget.start, 30)
        : widget.rule.until!,
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Повторение задачи'),
    content: SizedBox(
      width: 440,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Как часто создавать новый повтор',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in const [
                  (RepeatFrequency.none, 'Не повторять'),
                  (RepeatFrequency.daily, 'Ежедневно'),
                  (RepeatFrequency.weekly, 'Еженедельно'),
                  (RepeatFrequency.monthly, 'Ежемесячно'),
                  (RepeatFrequency.yearly, 'Ежегодно'),
                ])
                  ChoiceChip(
                    label: Text(item.$2),
                    selected: _frequency == item.$1,
                    onSelected: (_) => setState(() => _frequency = item.$1),
                  ),
              ],
            ),
            if (_frequency == RepeatFrequency.weekly) ...[
              const SizedBox(height: 20),
              const Text('Дни повторения'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (var i = 0; i < 7; i++)
                    FilterChip(
                      showCheckmark: false,
                      label: Text(
                        const ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'][i],
                      ),
                      selected: _days.contains(i + 1),
                      onSelected: (selected) => setState(() {
                        if (selected) {
                          _days.add(i + 1);
                        } else {
                          _days.remove(i + 1);
                        }
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: () => setState(() {
                      _days
                        ..clear()
                        ..addAll([1, 2, 3, 4, 5]);
                    }),
                    child: const Text('Будни'),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _days
                        ..clear()
                        ..addAll([6, 7]);
                    }),
                    child: const Text('Выходные'),
                  ),
                ],
              ),
              if (_days.isEmpty)
                Text(
                  'Выберите хотя бы один день',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
            if (_frequency == RepeatFrequency.monthly ||
                _frequency == RepeatFrequency.yearly) ...[
              const SizedBox(height: 16),
              Text(
                _frequency == RepeatFrequency.monthly
                    ? 'Каждое ${widget.start.day}-е число. В коротком месяце — в последний день.'
                    : 'Каждый год ${DateFormat('d MMMM', 'ru').format(widget.start)}. Для 29 февраля в обычном году — 28 февраля.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      SizedBox(
        width: double.infinity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_frequency != RepeatFrequency.none) ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Дата окончания'),
                subtitle: Text(
                  _hasEnd ? 'Последний день включён' : 'Без ограничения срока',
                ),
                value: _hasEnd,
                onChanged: (value) => setState(() => _hasEnd = value),
              ),
              if (_hasEnd)
                OutlinedButton.icon(
                  onPressed: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: _until,
                      firstDate: clampToSupportedDate(widget.start),
                      lastDate: lastSupportedDate,
                    );
                    if (date != null && mounted) setState(() => _until = date);
                  },
                  icon: const Icon(Icons.event_outlined, size: 18),
                  label: Text(
                    'Повторять до ${DateFormat('d MMM yyyy', 'ru').format(_until)}',
                  ),
                ),
              const SizedBox(height: 12),
            ],
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Отмена'),
                ),
                FilledButton(
                  onPressed:
                      _frequency == RepeatFrequency.weekly && _days.isEmpty
                      ? null
                      : () => Navigator.pop(
                          context,
                          RecurrenceRule(
                            frequency: _frequency,
                            weekdays: _frequency == RepeatFrequency.weekly
                                ? _days
                                : const {},
                            until:
                                _frequency == RepeatFrequency.none || !_hasEnd
                                ? null
                                : _until,
                          ),
                        ),
                  child: const Text('Применить'),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}
