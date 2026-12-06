import 'package:uuid/uuid.dart';

class TaskSubtask {
  TaskSubtask({String? id, required this.title, this.completed = false})
    : id = id ?? const Uuid().v4();

  final String id;
  final String title;
  final bool completed;

  TaskSubtask copyWith({String? title, bool? completed}) => TaskSubtask(
    id: id,
    title: title ?? this.title,
    completed: completed ?? this.completed,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'completed': completed,
  };

  factory TaskSubtask.fromJson(Map<String, dynamic> json) => TaskSubtask(
    id: json['id'] as String,
    title: json['title'] as String,
    completed: json['completed'] as bool? ?? false,
  );
}

List<TaskSubtask> readTaskSubtasks(Object? json) => json == null
    ? const []
    : (json as List)
          .map((value) => TaskSubtask.fromJson(value as Map<String, dynamic>))
          .toList();

List<TaskSubtask> normalizeTaskSubtasks(
  List<TaskSubtask> subtasks, {
  bool clearCompletion = false,
}) {
  if (subtasks.length > 100) {
    throw ArgumentError('В задаче может быть не больше 100 подзадач');
  }
  final ids = <String>{};
  return subtasks.map((subtask) {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,80}$').hasMatch(subtask.id) ||
        !ids.add(subtask.id)) {
      throw ArgumentError(
        'Недопустимый или повторяющийся идентификатор подзадачи',
      );
    }
    final title = subtask.title.trim();
    if (title.isEmpty || title.runes.length > 300) {
      throw ArgumentError('Введите название подзадачи длиной до 300 символов');
    }
    return subtask.copyWith(
      title: title,
      completed: clearCompletion ? false : subtask.completed,
    );
  }).toList();
}
