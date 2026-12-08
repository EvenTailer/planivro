import '../../core/sync/sync_record.dart';
import '../../features/lists/domain/task_list.dart';
import '../../features/notes/domain/planivro_note.dart';
import '../../features/notes/domain/note_document.dart';
import '../../features/tasks/domain/task_models.dart';

void validateWorkspaceSyncRecord(SyncRecord record) {
  switch (record.entity) {
    case 'task':
      if (PlanivroTask.fromJson(record.data).id != record.id) {
        throw const FormatException('Task identity');
      }
    case 'note':
      if (validateNoteDocument(PlanivroNote.fromJson(record.data)).id !=
          record.id) {
        throw const FormatException('Note identity');
      }
    case 'list':
      if (TaskList.fromJson(record.data).id != record.id) {
        throw const FormatException('List identity');
      }
    case 'occurrence':
      if (OccurrenceOverride.fromJson(record.data).key != record.id) {
        throw const FormatException('Occurrence identity');
      }
    case 'board_order':
      final rawKeys = record.data['taskKeys'];
      if (record.data['day'] != record.id ||
          (record.id != 'unscheduled' && !_isBoardDate(record.id)) ||
          rawKeys is! List) {
        throw const FormatException('Board order identity');
      }
      final seen = <String>{};
      for (final key in rawKeys) {
        if (key is! String || !_boardTaskKey.hasMatch(key) || !seen.add(key)) {
          throw const FormatException('Board order task key');
        }
        final original = key.split('@');
        if (original.length == 2 && !_isBoardDate(original.last)) {
          throw const FormatException('Board order occurrence date');
        }
      }
  }
}

final _boardTaskKey = RegExp(
  r'^[A-Za-z0-9_-]{1,80}(@[0-9]{4}-[0-9]{2}-[0-9]{2})?$',
);
final _boardDay = RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$');

bool _isBoardDate(String value) {
  if (!_boardDay.hasMatch(value)) return false;
  final parsed = parseDate(value);
  return parsed != null && parsed.year > 0 && dateKey(parsed) == value;
}
