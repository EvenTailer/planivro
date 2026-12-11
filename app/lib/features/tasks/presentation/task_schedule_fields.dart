import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/calendar_bounds.dart';
import '../domain/task_draft.dart';
import '../domain/task_models.dart';
import '../domain/task_reminder.dart';
import '../../../shared/ui/planivro_theme_tokens.dart';
import 'task_reminder_field.dart';
import 'task_repeat_dialog.dart';

class TaskScheduleFields extends StatelessWidget {
  const TaskScheduleFields({
    super.key,
    required this.draft,
    required this.onChanged,
    this.fixedDay = false,
    this.requireFutureReminder = false,
  });

  final TaskDraft draft;
  final ValueChanged<TaskDraft>? onChanged;
  final bool fixedDay;
  final bool requireFutureReminder;
  DateTime get _date => draft.plannedDate ?? dateOnly(DateTime.now());

  void _schedule(TaskSchedule schedule, DateTime date) {
    final old = draft.recurrence;
    final rule = schedule != TaskSchedule.day
        ? RecurrenceRule()
        : old.until != null && old.until!.isBefore(date)
        ? RecurrenceRule(
            frequency: old.frequency,
            weekdays: old.weekdays,
            until: clampToSupportedDate(addCalendarDays(date, 30)),
          )
        : old;
    onChanged?.call(
      draft.copyWith(
        schedule: schedule,
        plannedDate: date,
        recurrence: rule,
        clearTime: schedule != TaskSchedule.day,
        reminderAt: moveTaskReminder(draft.reminderAt, from: _date, to: date),
        clearReminder: schedule != TaskSchedule.day,
      ),
    );
  }

  Future<void> _pickDate(BuildContext context) async {
    final date = await showDatePicker(
      context: context,
      initialDate: clampToSupportedDate(_date),
      firstDate: firstSupportedDate,
      lastDate: lastSupportedDate,
    );
    if (date != null) {
      _schedule(
        draft.schedule,
        draft.schedule == TaskSchedule.week ? weekStart(date) : date,
      );
    }
  }

  Future<void> _pickTime(BuildContext context) async {
    final parts = draft.scheduledTime?.split(':');
    final time = await showTimePicker(
      context: context,
      initialEntryMode: defaultTargetPlatform == TargetPlatform.windows
          ? TimePickerEntryMode.input
          : TimePickerEntryMode.dial,
      initialTime: parts == null
          ? TimeOfDay.now()
          : TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])),
    );
    if (time != null) {
      onChanged?.call(
        draft.copyWith(
          scheduledTime:
              '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
        ),
      );
    }
  }

  Future<void> _pickRepeat(BuildContext context) async {
    final rule = await showDialog<RecurrenceRule>(
      context: context,
      builder: (_) => TaskRepeatDialog(start: _date, rule: draft.recurrence),
    );
    if (rule != null) {
      onChanged?.call(
        draft.copyWith(
          recurrence: rule,
          schedule: rule.frequency == RepeatFrequency.none
              ? draft.schedule
              : TaskSchedule.day,
          plannedDate: _date,
          clearReminder: rule.frequency != RepeatFrequency.none,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Когда сделать', style: TextStyle(fontWeight: FontWeight.w600)),
      SizedBox(height: 8),
      if (!fixedDay)
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in [
              (TaskSchedule.unscheduled, 'Без срока'),
              (TaskSchedule.day, 'На дату'),
              (TaskSchedule.week, 'На неделю'),
            ])
              Tooltip(
                message: item.$1 == TaskSchedule.day
                    ? 'В определённый день'
                    : item.$1 == TaskSchedule.week
                    ? 'На всю неделю'
                    : 'Без даты',
                child: ChoiceChip(
                  label: Text(item.$2),
                  showCheckmark: true,
                  selectedColor: PlanivroThemeTokens.of(context).softAccent,
                  side: BorderSide(
                    color: draft.schedule == item.$1
                        ? PlanivroThemeTokens.of(context).softAccentInk
                        : Theme.of(context).colorScheme.outlineVariant,
                  ),
                  selected: draft.schedule == item.$1,
                  onSelected: onChanged == null
                      ? null
                      : (_) => _schedule(item.$1, _date),
                ),
              ),
          ],
        ),
      if (!fixedDay) SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (fixedDay)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(DateFormat('EEEE, d MMMM', 'ru').format(_date)),
            )
          else if (draft.schedule != TaskSchedule.unscheduled)
            OutlinedButton.icon(
              onPressed: onChanged == null ? null : () => _pickDate(context),
              icon: Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(
                draft.schedule == TaskSchedule.week
                    ? 'Неделя с ${DateFormat('d MMM yyyy', 'ru').format(weekStart(_date))}'
                    : DateFormat('d MMMM yyyy', 'ru').format(_date),
              ),
            ),
          OutlinedButton.icon(
            onPressed: onChanged == null || draft.schedule != TaskSchedule.day
                ? null
                : () => _pickTime(context),
            icon: Icon(Icons.schedule, size: 18),
            label: Text(draft.scheduledTime ?? 'Время'),
          ),
          if (draft.scheduledTime != null)
            IconButton(
              tooltip: 'Убрать время',
              onPressed: onChanged == null
                  ? null
                  : () => onChanged!(draft.copyWith(clearTime: true)),
              icon: Icon(Icons.close, size: 18),
            ),
          OutlinedButton.icon(
            onPressed: onChanged == null ? null : () => _pickRepeat(context),
            icon: Icon(Icons.repeat, size: 18),
            label: Text(switch (draft.recurrence.frequency) {
              RepeatFrequency.none => 'Повтор',
              RepeatFrequency.daily => 'Каждый день',
              RepeatFrequency.weekly => 'Каждую неделю',
              RepeatFrequency.monthly => 'Каждый месяц',
              RepeatFrequency.yearly => 'Каждый год',
            }),
          ),
        ],
      ),
      if (draft.schedule == TaskSchedule.day &&
          draft.recurrence.frequency == RepeatFrequency.none)
        TaskReminderField(
          date: _date,
          reminderAt: draft.reminderAt,
          requireFuture: requireFutureReminder,
          onChanged: onChanged == null
              ? null
              : (value) => onChanged!(
                  draft.copyWith(
                    reminderAt: value,
                    clearReminder: value == null,
                  ),
                ),
        ),
      SizedBox(height: 8),
      Text(
        draft.schedule == TaskSchedule.week
            ? 'Сделать в течение выбранной недели. Конкретный день можно назначить позже.'
            : draft.schedule != TaskSchedule.day
            ? 'В списке будущих дел, без дедлайна. Для времени и повторов выберите «На дату».'
            : draft.recurrence.until != null
            ? 'Повторять до ${DateFormat('d MMM yyyy', 'ru').format(draft.recurrence.until!)} включительно. Напоминания доступны для задач без повторения.'
            : draft.recurrence.frequency != RepeatFrequency.none
            ? 'Напоминания доступны для задач без повторения.'
            : 'Задача появится в выбранный день. Время и повторение — по желанию.',
        style: TextStyle(
          fontSize: 12,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    ],
  );
}
