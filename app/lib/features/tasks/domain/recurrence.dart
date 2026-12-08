import 'dart:math' as math;

import 'task_models.dart';

bool isRecurrenceDate(PlanivroTask task, DateTime day) {
  final first = task.plannedDate;
  if (!task.repeats || first == null || day.isBefore(first)) return false;
  final until = task.recurrence.until;
  if (until != null && day.isAfter(dateOnly(until))) return false;
  if (task.recurrence.frequency == RepeatFrequency.daily) return true;
  if (task.recurrence.frequency == RepeatFrequency.monthly ||
      task.recurrence.frequency == RepeatFrequency.yearly) {
    if (task.recurrence.frequency == RepeatFrequency.yearly &&
        day.month != first.month) {
      return false;
    }
    final lastDay = DateTime(day.year, day.month + 1, 0).day;
    return day.day == math.min(first.day, lastDay);
  }
  final weekdays = task.recurrence.weekdays;
  return weekdays.isEmpty
      ? day.weekday == first.weekday
      : weekdays.contains(day.weekday);
}

List<TaskOccurrence> expandOccurrences(
  List<PlanivroTask> tasks,
  Map<String, OccurrenceOverride> overrides,
  DateTime start,
  DateTime end,
) {
  final from = dateOnly(start);
  final through = dateOnly(end);
  if (through.isBefore(from)) {
    throw ArgumentError('Конец периода раньше начала');
  }
  if (through.difference(from).inDays > 366) {
    throw ArgumentError('Запрашивайте задачи не более чем за год');
  }
  bool inRange(DateTime day) => !day.isBefore(from) && !day.isAfter(through);
  final result = <TaskOccurrence>[];
  for (final task in tasks) {
    if (!task.repeats) {
      final date = task.plannedDate;
      final matches =
          date == null ||
          (task.schedule == TaskSchedule.week
              ? !addCalendarDays(date, 6).isBefore(from) &&
                    !date.isAfter(through)
              : inRange(date));
      if (matches) {
        result.add(
          TaskOccurrence(
            task: task,
            date: date,
            completed: task.completed,
            key: task.id,
          ),
        );
      }
      continue;
    }
    final seen = <String>{};
    void add(DateTime original) {
      final key = '${task.id}@${dateKey(original)}';
      if (!seen.add(key)) return;
      final exception = overrides[key];
      if (exception?.cancelled == true) return;
      final actual = exception?.hasMoved == true
          ? exception!.movedDate!
          : original;
      if (inRange(actual)) {
        result.add(
          TaskOccurrence(
            task: task,
            date: actual,
            originalDate: original,
            completed: exception?.completed ?? false,
            key: key,
            completedSubtaskIds: exception?.completedSubtaskIds ?? const {},
          ),
        );
      }
    }

    for (var day = from; !day.isAfter(through); day = addCalendarDays(day, 1)) {
      if (isRecurrenceDate(task, day)) add(day);
    }
    // A moved instance can enter this window from an original date outside it.
    for (final exception in overrides.values) {
      if (exception.taskId == task.id &&
          exception.hasMoved &&
          exception.movedDate != null &&
          inRange(exception.movedDate!) &&
          isRecurrenceDate(task, exception.originalDate)) {
        add(exception.originalDate);
      }
    }
  }
  result.sort((a, b) {
    if (a.date == null) {
      return b.date == null ? a.task.title.compareTo(b.task.title) : 1;
    }
    if (b.date == null) return -1;
    final dateOrder = a.date!.compareTo(b.date!);
    return dateOrder == 0 ? a.task.title.compareTo(b.task.title) : dateOrder;
  });
  return result;
}
