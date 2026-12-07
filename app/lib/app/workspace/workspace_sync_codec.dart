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
  }
}
