import '../network/api_failure.dart';

class SyncRecord {
  const SyncRecord(
    this.entity,
    this.id,
    this.revision,
    this.deleted,
    this.data,
  );
  final String entity;
  final String id;
  final int revision;
  final bool deleted;
  final Map<String, dynamic> data;

  factory SyncRecord.parse(dynamic value) {
    if (value is! Map<String, dynamic> ||
        !const [
          'task',
          'note',
          'list',
          'occurrence',
          'board_order',
        ].contains(value['entity']) ||
        value['id'] is! String ||
        !RegExp(r'^[A-Za-z0-9_-]{1,80}(@[0-9]{4}-[0-9]{2}-[0-9]{2})?$')
            .hasMatch(value['id'] as String) ||
        value['revision'] is! int ||
        (value['revision'] as int) < 1 ||
        value['deleted'] is! bool ||
        value['data'] is! Map<String, dynamic>) {
      throw const ApiFailure('invalid_server_response');
    }
    return SyncRecord(
      value['entity'] as String,
      value['id'] as String,
      value['revision'] as int,
      value['deleted'] as bool,
      value['data'] as Map<String, dynamic>,
    );
  }

  Map<String, Object?> toJson() => {
    'entity': entity,
    'id': id,
    'revision': revision,
    'deleted': deleted,
    'data': data,
  };
}

class SyncConflict {
  const SyncConflict(
    this.entity,
    this.id,
    this.local,
    this.remote,
    this.deleted, {
    this.reason,
  });
  final String entity;
  final String id;
  final Map<String, dynamic> local;
  final SyncRecord? remote;
  final bool deleted;
  final String? reason;
}
