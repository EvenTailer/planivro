import 'task_models.dart';
import 'calendar_bounds.dart';

PlanivroTask validateTask(
  PlanivroTask task, {
  required Iterable<String> listIds,
  required Iterable<String> noteIds,
}) {
  if (task.title.trim().isEmpty) {
    throw ArgumentError('Введите название задачи');
  }
  if ((task.plannedDate != null && !isSupportedDate(task.plannedDate!)) ||
      (task.recurrence.until != null &&
          !isSupportedDate(task.recurrence.until!))) {
    throw ArgumentError('Дата должна быть между 1 и 9999 годом');
  }
  if (task.listId != null && !listIds.contains(task.listId)) {
    throw ArgumentError('Выбранный список не существует');
  }
  if (task.noteId != null && !noteIds.contains(task.noteId)) {
    throw ArgumentError('Выбранная заметка не существует');
  }
  if (task.schedule != TaskSchedule.unscheduled && task.plannedDate == null) {
    throw ArgumentError('Выберите день или неделю');
  }
  if (task.repeats && task.schedule != TaskSchedule.day) {
    throw ArgumentError('Повторение доступно для задач на определённые дни');
  }
  if (task.recurrence.weekdays.any((day) => day < 1 || day > 7)) {
    throw ArgumentError('Недопустимый день повторения');
  }
  if (task.schedule == TaskSchedule.day &&
      task.scheduledTime != null &&
      !RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(task.scheduledTime!)) {
    throw ArgumentError('Укажите время в формате ЧЧ:ММ');
  }
  if (task.repeats && task.reminderAt != null) {
    throw ArgumentError('Напоминания для повторяющихся задач пока недоступны');
  }
  if (task.repeats &&
      task.recurrence.until != null &&
      dateOnly(task.recurrence.until!).isBefore(task.plannedDate!)) {
    throw ArgumentError('Окончание повторения не может быть раньше начала');
  }
  return task.copyWith(
    title: task.title.trim(),
    clearDate: task.schedule == TaskSchedule.unscheduled,
    plannedDate: task.schedule == TaskSchedule.week
        ? weekStart(task.plannedDate!)
        : task.plannedDate,
    completed: task.repeats ? false : task.completed,
    clearTime: task.schedule != TaskSchedule.day,
    clearReminder: task.schedule != TaskSchedule.day,
    subtasks: normalizeTaskSubtasks(
      task.subtasks,
      clearCompletion: task.repeats,
    ),
  );
}
