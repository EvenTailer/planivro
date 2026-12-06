import 'task_models.dart';

enum TaskStatusFilter { active, completed, all }

enum TaskSort { date, title, priority, updated }

class TaskQuery {
  const TaskQuery({
    this.status = TaskStatusFilter.active,
    this.priority,
    this.listId,
    this.withoutList = false,
    this.schedule,
    this.from,
    this.until,
    this.sort = TaskSort.date,
  });

  final TaskStatusFilter status;
  final TaskPriority? priority;
  final String? listId;
  final bool withoutList;
  final TaskSchedule? schedule;
  final DateTime? from;
  final DateTime? until;
  final TaskSort sort;

  int get activeFilters =>
      (status == TaskStatusFilter.active ? 0 : 1) +
      (priority == null ? 0 : 1) +
      (listId == null && !withoutList ? 0 : 1) +
      (schedule == null ? 0 : 1) +
      (from == null && until == null ? 0 : 1);

  TaskQuery copyWith({
    TaskStatusFilter? status,
    TaskPriority? priority,
    bool clearPriority = false,
    String? listId,
    bool clearList = false,
    bool? withoutList,
    TaskSchedule? schedule,
    bool clearSchedule = false,
    DateTime? from,
    DateTime? until,
    bool clearDates = false,
    TaskSort? sort,
  }) => TaskQuery(
    status: status ?? this.status,
    priority: clearPriority ? null : priority ?? this.priority,
    listId: clearList ? null : listId ?? this.listId,
    withoutList: withoutList ?? this.withoutList,
    schedule: clearSchedule ? null : schedule ?? this.schedule,
    from: clearDates ? null : from ?? this.from,
    until: clearDates ? null : until ?? this.until,
    sort: sort ?? this.sort,
  );

  List<TaskOccurrence> apply(
    Iterable<TaskOccurrence> source, {
    String search = '',
  }) {
    if (from != null &&
        until != null &&
        dateOnly(until!).isBefore(dateOnly(from!))) {
      throw ArgumentError('Конец периода раньше начала');
    }
    final term = search.trim().toLowerCase();
    final result = source.where((item) {
      final task = item.task;
      if (status == TaskStatusFilter.active && item.completed ||
          status == TaskStatusFilter.completed && !item.completed) {
        return false;
      }
      if (priority != null && task.priority != priority ||
          listId != null && task.listId != listId ||
          withoutList && task.listId != null ||
          schedule != null && task.schedule != schedule ||
          !task.title.toLowerCase().contains(term)) {
        return false;
      }
      final date = item.date;
      if ((from != null || until != null) && date == null) return false;
      final end = date == null
          ? null
          : item.isWeekTask
          ? addCalendarDays(date, 6)
          : date;
      return (from == null || !end!.isBefore(dateOnly(from!))) &&
          (until == null || !date!.isAfter(dateOnly(until!)));
    }).toList();
    result.sort((a, b) {
      final order = switch (sort) {
        TaskSort.title => a.task.title.toLowerCase().compareTo(
          b.task.title.toLowerCase(),
        ),
        TaskSort.priority => b.task.priority.index.compareTo(
          a.task.priority.index,
        ),
        TaskSort.updated => b.task.updatedAt.compareTo(a.task.updatedAt),
        TaskSort.date =>
          a.date == null
              ? (b.date == null ? 0 : 1)
              : b.date == null
              ? -1
              : a.date!.compareTo(b.date!),
      };
      if (order != 0) return order;
      final title = a.task.title.toLowerCase().compareTo(
        b.task.title.toLowerCase(),
      );
      return title != 0 ? title : a.key.compareTo(b.key);
    });
    return result;
  }
}
