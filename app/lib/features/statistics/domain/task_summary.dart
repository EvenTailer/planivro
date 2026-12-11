import '../../lists/domain/task_list.dart';
import '../../tasks/domain/calendar_bounds.dart';
import '../../tasks/domain/recurrence.dart';
import '../../tasks/domain/task_models.dart';

enum SummaryKind { week, month }

class SummaryPeriod {
  SummaryPeriod(this.kind, DateTime anchor)
    : start = _periodStart(kind, clampToSupportedDate(anchor));

  final SummaryKind kind;
  final DateTime start;

  DateTime get endExclusive => kind == SummaryKind.week
      ? _weekEnd(start)
      : DateTime(start.year, start.month + 1);

  bool contains(DateTime date) {
    final day = dateOnly(date);
    return !day.isBefore(start) && day.isBefore(endExclusive);
  }

  SummaryPeriod shift(int delta) => SummaryPeriod(
    kind,
    kind == SummaryKind.week
        ? addCalendarDays(start, 7 * delta)
        : DateTime(start.year, start.month + delta),
  );
}

DateTime _periodStart(SummaryKind kind, DateTime anchor) =>
    kind == SummaryKind.week
    ? weekStart(anchor)
    : DateTime(anchor.year, anchor.month);

DateTime _weekEnd(DateTime start) {
  final end = addCalendarDays(start, 7);
  return end.year > lastSupportedDate.year
      ? addCalendarDays(lastSupportedDate, 1)
      : end;
}

class SummaryBucket {
  const SummaryBucket(this.start, this.endExclusive, this.count);

  final DateTime start;
  final DateTime endExclusive;
  final int count;
}

class SummaryListCount {
  const SummaryListCount(this.name, this.count);

  final String name;
  final int count;
}

class TaskSummary {
  const TaskSummary({
    required this.completedCount,
    required this.buckets,
    required this.openTasks,
    required this.byList,
    required this.previousCompletedCount,
    required this.hasUndatedCompletions,
  });

  final int completedCount;
  final List<SummaryBucket> buckets;
  final List<TaskOccurrence> openTasks;
  final List<SummaryListCount> byList;
  final int? previousCompletedCount;
  final bool hasUndatedCompletions;
}

TaskSummary summarizeTasks(
  SummaryPeriod period, {
  required Iterable<PlanivroTask> tasks,
  required Map<String, OccurrenceOverride> overrides,
  required Iterable<TaskList> lists,
}) {
  final items = tasks.toList();
  final templates = {for (final task in items) task.id: task};
  final completions = <({DateTime? day, String? listId})>[
    for (final task in items)
      if (task.completed && !task.repeats)
        (day: task.completedOn, listId: task.listId),
    for (final override in overrides.values)
      if (override.completed == true && !override.cancelled)
        if (templates[override.taskId] case final PlanivroTask parent
            when isRecurrenceDate(parent, override.originalDate))
          (day: override.completedOn, listId: parent.listId),
  ];
  final hasUndated = completions.any((item) => item.day == null);
  final dates = completions.where((item) => item.day != null);
  final inPeriod = dates.where((item) => period.contains(item.day!)).toList();
  final byDay = <DateTime, int>{};
  final listNames = {for (final list in lists) list.id: list.name};
  final byList = <String?, int>{};
  for (final completion in inPeriod) {
    byDay.update(
      dateOnly(completion.day!),
      (count) => count + 1,
      ifAbsent: () => 1,
    );
    final list = completion.listId;
    byList.update(
      listNames.containsKey(list) ? list : null,
      (count) => count + 1,
      ifAbsent: () => 1,
    );
  }
  final counts =
      [
        for (final entry in byList.entries)
          SummaryListCount(listNames[entry.key] ?? 'Без списка', entry.value),
      ]..sort((a, b) {
        final count = b.count.compareTo(a.count);
        return count == 0 ? a.name.compareTo(b.name) : count;
      });

  final previous = period.shift(-1);
  final comparable =
      period.kind == SummaryKind.month &&
      previous.start.isBefore(period.start) &&
      dates.any((item) => dateOnly(item.day!).isBefore(period.start));
  return TaskSummary(
    completedCount: inPeriod.length,
    buckets: _buckets(period, byDay),
    openTasks:
        expandOccurrences(
              items,
              overrides,
              period.start,
              addCalendarDays(period.endExclusive, -1),
            )
            .where(
              (item) =>
                  !item.completed &&
                  item.date != null &&
                  period.contains(item.date!),
            )
            .toList(),
    byList: counts,
    previousCompletedCount: comparable
        ? dates.where((item) => previous.contains(item.day!)).length
        : null,
    hasUndatedCompletions: hasUndated,
  );
}

List<SummaryBucket> _buckets(SummaryPeriod period, Map<DateTime, int> counts) {
  final result = <SummaryBucket>[];
  final boundary = period.endExclusive;
  for (var start = period.start; start.isBefore(boundary);) {
    final next = period.kind == SummaryKind.month
        ? addCalendarDays(weekStart(start), 7)
        : addCalendarDays(start, 1);
    final end = next.isAfter(boundary) ? boundary : next;
    var count = 0;
    for (var day = start; day.isBefore(end); day = addCalendarDays(day, 1)) {
      count += counts[day] ?? 0;
    }
    result.add(SummaryBucket(start, end, count));
    start = end;
  }
  return result;
}
