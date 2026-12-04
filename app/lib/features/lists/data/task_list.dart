import 'package:uuid/uuid.dart';

class TaskList {
  TaskList({String? id, required this.name, this.color = 0xFF527565})
    : id = id ?? const Uuid().v4();

  final String id;
  final String name;
  final int color;

  TaskList copyWith({String? name, int? color}) =>
      TaskList(id: id, name: name ?? this.name, color: color ?? this.color);

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'color': color};

  factory TaskList.fromJson(Map<String, dynamic> json) => TaskList(
    id: json['id'] as String,
    name: json['name'] as String,
    color: json['color'] as int,
  );
}
