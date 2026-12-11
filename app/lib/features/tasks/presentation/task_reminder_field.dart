import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/task_models.dart';

class TaskReminderField extends StatelessWidget {
  const TaskReminderField({
    super.key,
    required this.date,
    required this.reminderAt,
    required this.requireFuture,
    required this.onChanged,
  });

  final DateTime date;
  final DateTime? reminderAt;
  final bool requireFuture;
  final ValueChanged<DateTime?>? onChanged;

  Future<void> _pickTime(BuildContext context) async {
    final reminder = reminderAt?.toLocal();
    final now = DateTime.now();
    final later = now.add(const Duration(minutes: 15));
    final suggested = dateOnly(date) == dateOnly(now)
        ? dateOnly(later) == dateOnly(date)
              ? later
              : DateTime(date.year, date.month, date.day, 23, 59)
        : DateTime(date.year, date.month, date.day, 9);
    final time = await showTimePicker(
      context: context,
      helpText: 'Когда напомнить',
      initialEntryMode: defaultTargetPlatform == TargetPlatform.windows
          ? TimePickerEntryMode.input
          : TimePickerEntryMode.dial,
      initialTime: TimeOfDay.fromDateTime(reminder ?? suggested),
    );
    if (time == null || !context.mounted) return;
    onChanged?.call(
      DateTime(date.year, date.month, date.day, time.hour, time.minute),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reminder = reminderAt?.toLocal();
    final pastDay = dateOnly(date).isBefore(dateOnly(DateTime.now()));
    if (pastDay && reminder == null) return const SizedBox.shrink();
    final label = reminder == null
        ? 'Напомнить'
        : dateOnly(reminder) == dateOnly(date)
        ? 'Напомнить в ${DateFormat('HH:mm').format(reminder)}'
        : 'Напомнить ${DateFormat('d MMMM yyyy, HH:mm', 'ru').format(reminder)}';
    return FormField<DateTime>(
      key: ValueKey(reminderAt),
      initialValue: reminderAt,
      autovalidateMode: AutovalidateMode.always,
      validator: (value) =>
          requireFuture && value != null && !value.isAfter(DateTime.now())
          ? pastDay
                ? 'День задачи уже прошёл. Уберите напоминание, чтобы сохранить задачу'
                : 'Выберите будущее время или уберите напоминание'
          : null,
      builder: (field) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: onChanged == null || pastDay
                      ? null
                      : () => _pickTime(context),
                  icon: const Icon(Icons.notifications_none_outlined, size: 18),
                  label: Text(label),
                ),
                if (reminder != null)
                  IconButton(
                    tooltip: 'Убрать напоминание',
                    onPressed: onChanged == null
                        ? null
                        : () => onChanged!(null),
                    icon: const Icon(Icons.close, size: 18),
                  ),
              ],
            ),
            if (field.errorText case final error?)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
