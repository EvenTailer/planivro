import 'package:uuid/uuid.dart';

class PlanivroNote {
  PlanivroNote({
    String? id,
    required this.title,
    this.deltaJson = '[{"insert":"\\n"}]',
    this.plainText = '',
    DateTime? updatedAt,
  }) : id = id ?? const Uuid().v4(),
       updatedAt = updatedAt ?? DateTime.now();

  final String id;
  final String title;
  final String deltaJson;
  final String plainText;
  final DateTime updatedAt;

  PlanivroNote copyWith({
    String? title,
    String? deltaJson,
    String? plainText,
    DateTime? updatedAt,
  }) => PlanivroNote(
    id: id,
    title: title ?? this.title,
    deltaJson: deltaJson ?? this.deltaJson,
    plainText: plainText ?? this.plainText,
    updatedAt: updatedAt ?? DateTime.now(),
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'deltaJson': deltaJson,
    'plainText': plainText,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  factory PlanivroNote.fromJson(Map<String, dynamic> json) => PlanivroNote(
    id: json['id'] as String,
    title: json['title'] as String,
    deltaJson: json['deltaJson'] as String,
    plainText: json['plainText'] as String,
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );
}
