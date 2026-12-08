import '../../features/lists/domain/task_list.dart';
import '../../features/notes/domain/planivro_note.dart';
import '../../features/tasks/domain/task_draft.dart';
import '../../features/tasks/domain/task_models.dart';

class WorkspaceSnapshot {
  const WorkspaceSnapshot({
    required this.tasks,
    required this.lists,
    required this.notes,
    required this.overrides,
    required this.boardOrder,
    required this.pendingChanges,
  });

  final List<PlanivroTask> tasks;
  final List<TaskList> lists;
  final List<PlanivroNote> notes;
  final Map<String, OccurrenceOverride> overrides;
  final Map<String, List<String>> boardOrder;
  final int pendingChanges;
}

/// Account-scoped local persistence. Successful transactions are durable;
/// failures roll back all entity, draft and outbox changes in their callback.
abstract interface class WorkspaceStore {
  String get accountId;
  Future<T> transaction<T>(Future<T> Function() action);
  Future<WorkspaceSnapshot> load();
  Future<TaskDraft?> loadDraft();
  Future<void> saveDraft(TaskDraft draft);
  Future<int> pendingCount();
  Future<void> saveTask(PlanivroTask task);
  Future<void> deleteTask(PlanivroTask task);
  Future<void> saveOverride(OccurrenceOverride value);
  Future<void> saveBoardOrder(String day, List<String> taskKeys);
  Future<void> saveList(TaskList list);
  Future<void> deleteList(TaskList list);
  Future<void> saveNote(PlanivroNote note);
  Future<void> deleteNote(PlanivroNote note);
  Future<void> close();
}
