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
  late DateTime _until = clampToSupportedDate(
    widget.rule.until == null || widget.rule.until!.isBefore(widget.start)
        ? addCalendarDays(widget.start, 30)
        : widget.rule.until!,
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Повторение задачи'),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<RepeatFrequency>(
              initialValue: _frequency,
              isExpanded: true,
              items: const [
                DropdownMenuItem(
                  value: RepeatFrequency.none,
                  child: Text('Не повторять'),
                ),
                DropdownMenuItem(
                  value: RepeatFrequency.daily,
                  child: Text('Каждый день'),
                ),
                DropdownMenuItem(
                  value: RepeatFrequency.weekly,
                  child: Text('По дням недели'),
                ),
              ],
              onChanged: (value) => setState(() => _frequency = value!),
            ),
            if (_frequency == RepeatFrequency.weekly) ...[
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (_, bounds) => Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: List.generate(
                    7,
                    (i) => SizedBox(
                      width: ((bounds.maxWidth - 24) / 7)
                          .clamp(44, 60)
                          .toDouble(),
                      child: FilterChip(
                        showCheckmark: false,
                        padding: const EdgeInsets.symmetric(horizontal: 2),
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
                    ),
                  ),
                ),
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
              OutlinedButton(
                onPressed: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: _until,
                    firstDate: clampToSupportedDate(widget.start),
                    lastDate: lastSupportedDate,
                  );
                  if (date != null && mounted) setState(() => _until = date);
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.event, size: 18),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Повторять до ${DateFormat('d MMM yyyy', 'ru').format(_until)}',
                      ),
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Включая указанную дату. Каждый повтор отмечается отдельно.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Отмена'),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: FilledButton(
                    onPressed:
                        _frequency == RepeatFrequency.weekly && _days.isEmpty
                        ? null
                        : () => Navigator.pop(
                            context,
                            RecurrenceRule(
                              frequency: _frequency,
                              weekdays: _days,
                              until: _frequency == RepeatFrequency.none
                                  ? null
                                  : _until,
                            ),
                          ),
                    child: const Text('Применить'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}
