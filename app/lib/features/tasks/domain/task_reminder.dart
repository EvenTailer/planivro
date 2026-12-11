import 'task_models.dart';

DateTime? moveTaskReminder(
  DateTime? reminder, {
  required DateTime? from,
  required DateTime to,
}) {
  if (reminder == null || (from != null && dateOnly(from) == dateOnly(to))) {
    return reminder;
  }
  final local = reminder.toLocal();
  return DateTime(to.year, to.month, to.day, local.hour, local.minute);
}
