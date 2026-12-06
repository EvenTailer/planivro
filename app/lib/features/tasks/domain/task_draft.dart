import 'task_models.dart';

/// A device-local unfinished entry, separate from tasks and the sync outbox.
class TaskDraft {
  const TaskDraft({
    this.title = '',
    this.schedule = TaskSchedule.unscheduled,
    this.plannedDate,
    this.listId,
    this.noteId,
    this.priority = TaskPriority.none,
    this.scheduledTime,
    this.recurrence = const RecurrenceRule(),
    this.userEdited = true,
  });

  final String title;
  final TaskSchedule schedule;
  final DateTime? plannedDate;
  final String? listId;
  final String? noteId;
  final TaskPriority priority;
  final String? scheduledTime;
  final RecurrenceRule recurrence;
  final bool userEdited;

  TaskDraft copyWith({
    String? title,
    TaskSchedule? schedule,
    DateTime? plannedDate,
    String? listId,
    bool clearList = false,
    String? noteId,
    bool clearNote = false,
    TaskPriority? priority,
    String? scheduledTime,
    bool clearTime = false,
    RecurrenceRule? recurrence,
    bool? userEdited,
  }) => TaskDraft(
    title: title ?? this.title,
    schedule: schedule ?? this.schedule,
    plannedDate: plannedDate ?? this.plannedDate,
    listId: clearList ? null : listId ?? this.listId,
    noteId: clearNote ? null : noteId ?? this.noteId,
    priority: priority ?? this.priority,
    scheduledTime: clearTime ? null : scheduledTime ?? this.scheduledTime,
    recurrence: recurrence ?? this.recurrence,
    userEdited: userEdited ?? this.userEdited,
  );

  TaskDraft afterSubmission() => copyWith(
    title: '',
    clearTime: true,
    clearNote: true,
    priority: TaskPriority.none,
    recurrence: const RecurrenceRule(),
    userEdited: false,
  );

  PlanivroTask toTask() => PlanivroTask(
    title: title,
    schedule: schedule,
    plannedDate: schedule == TaskSchedule.unscheduled ? null : plannedDate,
    listId: listId,
    noteId: noteId,
    priority: priority,
    scheduledTime: scheduledTime,
    recurrence: recurrence,
  );

  Map<String, Object?> toJson() => {
    'title': title,
    'schedule': schedule.name,
    'plannedDate': plannedDate == null ? null : dateKey(plannedDate!),
    'listId': listId,
    'noteId': noteId,
    'priority': priority.name,
    'scheduledTime': scheduledTime,
    'recurrence': recurrence.toJson(),
    'userEdited': userEdited,
  };

  factory TaskDraft.fromJson(Map<String, dynamic> json) => TaskDraft(
    title: json['title'] as String? ?? '',
    schedule: TaskSchedule.values.byName(json['schedule'] as String),
    plannedDate: parseDate(json['plannedDate'] as String?),
    listId: json['listId'] as String?,
    noteId: json['noteId'] as String?,
    priority: TaskPriority.values.byName(json['priority'] as String? ?? 'none'),
    scheduledTime: json['scheduledTime'] as String?,
    recurrence: RecurrenceRule.fromJson(
      json['recurrence'] as Map<String, dynamic>,
    ),
    userEdited: json['userEdited'] as bool? ?? true,
  );
}
