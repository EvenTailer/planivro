import 'package:uuid/uuid.dart';

import 'task_subtask.dart';
export 'task_subtask.dart';

DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

DateTime addCalendarDays(DateTime value, int days) =>
    DateTime(value.year, value.month, value.day + days);

DateTime weekStart(DateTime value) =>
    addCalendarDays(dateOnly(value), 1 - value.weekday);

String dateKey(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

DateTime? parseDate(String? value) =>
    value == null ? null : dateOnly(DateTime.parse(value));

DateTime? _parseCompletionDate(String? value) {
  final date = parseDate(value);
  if (date != null &&
      (date.year < 1 || date.year > 9999 || dateKey(date) != value)) {
    throw const FormatException('Invalid completion date');
  }
  return date;
}

enum TaskSchedule { unscheduled, day, week }

enum RepeatFrequency { none, daily, weekly, monthly, yearly }

enum TaskPriority { none, low, medium, high }

class RecurrenceRule {
  const RecurrenceRule({
    this.frequency = RepeatFrequency.none,
    this.weekdays = const {},
    this.until,
  });

  final RepeatFrequency frequency;
  final Set<int> weekdays;
  final DateTime? until;

  Map<String, Object?> toJson() => {
    'frequency': frequency.name,
    'weekdays': weekdays.toList()..sort(),
    'until': until == null ? null : dateKey(until!),
  };

  factory RecurrenceRule.fromJson(Map<String, dynamic> json) => RecurrenceRule(
    frequency: RepeatFrequency.values.byName(json['frequency'] as String),
    weekdays: (json['weekdays'] as List).cast<int>().toSet(),
    until: parseDate(json['until'] as String?),
  );
}

class PlanivroTask {
  PlanivroTask({
    String? id,
    required this.title,
    this.listId,
    this.schedule = TaskSchedule.unscheduled,
    DateTime? plannedDate,
    this.recurrence = const RecurrenceRule(),
    this.completed = false,
    this.completedOn,
    this.priority = TaskPriority.none,
    this.noteId,
    this.scheduledTime,
    this.reminderAt,
    List<TaskSubtask> subtasks = const [],
    DateTime? updatedAt,
  }) : id = id ?? const Uuid().v4(),
       plannedDate = plannedDate == null ? null : dateOnly(plannedDate),
       subtasks = List.unmodifiable(subtasks),
       updatedAt = updatedAt ?? DateTime.now();

  final String id;
  final String title;
  final String? listId;
  final TaskSchedule schedule;
  final DateTime? plannedDate;
  final RecurrenceRule recurrence;
  final bool completed;
  final DateTime? completedOn;
  final TaskPriority priority;
  final String? noteId;
  final String? scheduledTime;
  final DateTime? reminderAt;
  final DateTime updatedAt;
  final List<TaskSubtask> subtasks;

  bool get repeats => recurrence.frequency != RepeatFrequency.none;

  PlanivroTask copyWith({
    String? title,
    String? listId,
    bool clearList = false,
    TaskSchedule? schedule,
    DateTime? plannedDate,
    bool clearDate = false,
    RecurrenceRule? recurrence,
    bool? completed,
    DateTime? completedOn,
    bool clearCompletedOn = false,
    TaskPriority? priority,
    String? noteId,
    bool clearNote = false,
    String? scheduledTime,
    bool clearTime = false,
    DateTime? reminderAt,
    bool clearReminder = false,
    DateTime? updatedAt,
    List<TaskSubtask>? subtasks,
  }) => PlanivroTask(
    id: id,
    title: title ?? this.title,
    listId: clearList ? null : listId ?? this.listId,
    schedule: schedule ?? this.schedule,
    plannedDate: clearDate ? null : plannedDate ?? this.plannedDate,
    recurrence: recurrence ?? this.recurrence,
    completed: completed ?? this.completed,
    completedOn: !clearCompletedOn && (completed ?? this.completed)
        ? completedOn ?? this.completedOn
        : null,
    priority: priority ?? this.priority,
    noteId: clearNote ? null : noteId ?? this.noteId,
    scheduledTime: clearTime ? null : scheduledTime ?? this.scheduledTime,
    reminderAt: clearReminder ? null : reminderAt ?? this.reminderAt,
    updatedAt: updatedAt ?? DateTime.now(),
    subtasks: subtasks ?? this.subtasks,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'listId': listId,
    'schedule': schedule.name,
    'plannedDate': plannedDate == null ? null : dateKey(plannedDate!),
    'recurrence': recurrence.toJson(),
    'completed': completed,
    if (completed && completedOn != null) 'completedOn': dateKey(completedOn!),
    'priority': priority.name,
    'noteId': noteId,
    'scheduledTime': scheduledTime,
    'reminderAt': reminderAt?.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'subtasks': subtasks.map((subtask) => subtask.toJson()).toList(),
  };

  factory PlanivroTask.fromJson(Map<String, dynamic> json) => PlanivroTask(
    id: json['id'] as String,
    title: json['title'] as String,
    listId: json['listId'] as String?,
    schedule: TaskSchedule.values.byName(json['schedule'] as String),
    plannedDate: parseDate(json['plannedDate'] as String?),
    recurrence: RecurrenceRule.fromJson(
      json['recurrence'] as Map<String, dynamic>,
    ),
    completed: json['completed'] as bool,
    completedOn: _parseCompletionDate(json['completedOn'] as String?),
    priority: TaskPriority.values.byName(json['priority'] as String? ?? 'none'),
    noteId: json['noteId'] as String?,
    scheduledTime: json['scheduledTime'] as String?,
    reminderAt: json['reminderAt'] == null
        ? null
        : DateTime.parse(json['reminderAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
    subtasks: readTaskSubtasks(json['subtasks']),
  );
}

class TaskOccurrence {
  const TaskOccurrence({
    required this.task,
    required this.date,
    required this.completed,
    required this.key,
    this.originalDate,
    this.completedSubtaskIds = const {},
  });

  final PlanivroTask task;
  final DateTime? date;
  final DateTime? originalDate;
  final bool completed;
  final String key;
  final Set<String> completedSubtaskIds;

  List<TaskSubtask> get subtasks => !task.repeats
      ? task.subtasks
      : task.subtasks
            .map(
              (item) => item.copyWith(
                completed: completedSubtaskIds.contains(item.id),
              ),
            )
            .toList();

  bool get isWeekTask => task.schedule == TaskSchedule.week;
}

class OccurrenceOverride {
  const OccurrenceOverride({
    required this.taskId,
    required this.originalDate,
    this.completed,
    this.completedOn,
    this.movedDate,
    this.hasMoved = false,
    this.cancelled = false,
    this.completedSubtaskIds = const {},
  });

  final String taskId;
  final DateTime originalDate;
  final bool? completed;
  final DateTime? completedOn;
  final DateTime? movedDate;
  final bool hasMoved;
  final bool cancelled;
  final Set<String> completedSubtaskIds;

  String get key => '$taskId@${dateKey(originalDate)}';

  OccurrenceOverride copyWith({
    bool? completed,
    DateTime? completedOn,
    DateTime? movedDate,
    bool? hasMoved,
    bool? cancelled,
    Set<String>? completedSubtaskIds,
  }) => OccurrenceOverride(
    taskId: taskId,
    originalDate: originalDate,
    completed: completed ?? this.completed,
    completedOn:
        (completed ?? this.completed) == true && !(cancelled ?? this.cancelled)
        ? completedOn ?? this.completedOn
        : null,
    movedDate: movedDate ?? this.movedDate,
    hasMoved: hasMoved ?? this.hasMoved,
    cancelled: cancelled ?? this.cancelled,
    completedSubtaskIds: Set.unmodifiable(
      completedSubtaskIds ?? this.completedSubtaskIds,
    ),
  );

  Map<String, Object?> toJson() => {
    'taskId': taskId,
    'originalDate': dateKey(originalDate),
    'completed': completed,
    if (completed == true && !cancelled && completedOn != null)
      'completedOn': dateKey(completedOn!),
    'movedDate': movedDate == null ? null : dateKey(movedDate!),
    'hasMoved': hasMoved,
    if (cancelled) 'cancelled': true,
    'completedSubtaskIds': completedSubtaskIds.toList()..sort(),
  };

  factory OccurrenceOverride.fromJson(Map<String, dynamic> json) =>
      OccurrenceOverride(
        taskId: json['taskId'] as String,
        originalDate: parseDate(json['originalDate'] as String)!,
        completed: json['completed'] as bool?,
        completedOn: _parseCompletionDate(json['completedOn'] as String?),
        movedDate: parseDate(json['movedDate'] as String?),
        hasMoved: json['hasMoved'] as bool,
        cancelled: json['cancelled'] as bool? ?? false,
        completedSubtaskIds: (json['completedSubtaskIds'] as List? ?? const [])
            .cast<String>()
            .toSet(),
      );
}
