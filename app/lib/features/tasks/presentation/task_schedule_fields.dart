import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/calendar_bounds.dart';
import '../domain/task_draft.dart';
import '../domain/task_models.dart';
import '../../../shared/ui/planivro_colors.dart';
import 'task_repeat_dialog.dart';

class TaskScheduleFields extends StatelessWidget {
  const TaskScheduleFields({
    super.key,
    required this.draft,
    required this.onChanged,
  });

  final TaskDraft draft;
  final ValueChanged<TaskDraft>? onChanged;
  DateTime get _date => draft.plannedDate ?? dateOnly(DateTime.now());

  void _schedule(TaskSchedule schedule, DateTime date) {
    final old = draft.recurrence;
    final rule = schedule != TaskSchedule.day
        ? const RecurrenceRule()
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
    if (rule != null) onChanged?.call(draft.copyWith(recurrence: rule));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Когда сделать',
        style: TextStyle(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final item in const [
            (TaskSchedule.unscheduled, 'Без даты'),
            (TaskSchedule.day, 'День'),
            (TaskSchedule.week, 'Неделя'),
          ])
            Tooltip(
              message: item.$1 == TaskSchedule.day
                  ? 'В определённый день'
                  : item.$1 == TaskSchedule.week
                  ? 'На всю неделю'
                  : 'Без даты',
              child: ChoiceChip(
                label: Text(item.$2),
                showCheckmark: false,
                selectedColor: PlanivroColors.blueSoft,
                side: BorderSide(
                  color: draft.schedule == item.$1
                      ? PlanivroColors.blue
                      : PlanivroColors.border,
                ),
                selected: draft.schedule == item.$1,
                onSelected: onChanged == null
                    ? null
                    : (_) => _schedule(item.$1, _date),
              ),
            ),
        ],
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (draft.schedule != TaskSchedule.unscheduled)
            OutlinedButton.icon(
              onPressed: onChanged == null ? null : () => _pickDate(context),
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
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
            icon: const Icon(Icons.schedule, size: 18),
            label: Text(draft.scheduledTime ?? 'Время'),
          ),
          if (draft.scheduledTime != null)
            IconButton(
              tooltip: 'Убрать время',
              onPressed: onChanged == null
                  ? null
                  : () => onChanged!(draft.copyWith(clearTime: true)),
              icon: const Icon(Icons.close, size: 18),
            ),
          OutlinedButton.icon(
            onPressed: onChanged == null || draft.schedule != TaskSchedule.day
                ? null
                : () => _pickRepeat(context),
            icon: const Icon(Icons.repeat, size: 18),
            label: Text(switch (draft.recurrence.frequency) {
              RepeatFrequency.none => 'Повтор',
              RepeatFrequency.daily => 'Каждый день',
              RepeatFrequency.weekly => 'По дням недели',
            }),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        draft.schedule == TaskSchedule.week
            ? 'Одна задача на неделю, без привязки к дню'
            : draft.schedule != TaskSchedule.day
            ? 'Для времени и повторений выберите день'
            : draft.recurrence.until != null
            ? 'Повторять до ${DateFormat('d MMM yyyy', 'ru').format(draft.recurrence.until!)} включительно'
            : 'Выберите время и повторение, если нужно',
        style: const TextStyle(fontSize: 12, color: PlanivroColors.muted),
      ),
    ],
  );
}
