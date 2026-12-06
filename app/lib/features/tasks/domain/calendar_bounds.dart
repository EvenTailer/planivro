/// Shared by the persisted date-only contract and every calendar picker.
final firstSupportedDate = DateTime(1);
final lastSupportedDate = DateTime(9999, 12, 31);

bool isSupportedDate(DateTime date) => date.year >= 1 && date.year <= 9999;

DateTime clampToSupportedDate(DateTime date) {
  if (date.isBefore(firstSupportedDate)) return firstSupportedDate;
  if (date.isAfter(lastSupportedDate)) return lastSupportedDate;
  return DateTime(date.year, date.month, date.day);
}

List<DateTime> supportedWeekDays(DateTime week) => List.generate(
  7,
  (index) => DateTime(week.year, week.month, week.day + index),
).where(isSupportedDate).toList();
