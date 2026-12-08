import '../../core/database/planivro_database.dart';
import '../../features/lists/data/list_repository.dart';
import '../../features/lists/domain/task_list.dart';
import '../../features/notes/data/note_repository.dart';
import '../../features/notes/domain/planivro_note.dart';
import '../../features/tasks/data/task_draft_repository.dart';
import '../../features/tasks/data/task_repository.dart';
import '../../features/tasks/domain/task_draft.dart';
import '../../features/tasks/domain/task_models.dart';
import 'workspace_store.dart';

class SqliteWorkspaceStore implements WorkspaceStore {
  SqliteWorkspaceStore({
    required this.database,
    required this.accountId,
    required this.tasks,
    required this.lists,
    required this.notes,
    required this.drafts,
  });

  final PlanivroDatabase database;
  @override
  final String accountId;
  final TaskRepository tasks;
  final ListRepository lists;
  final NoteRepository notes;
  final TaskDraftRepository drafts;

  @override
  Future<T> transaction<T>(Future<T> Function() action) =>
      database.transaction(action);

  @override
  Future<WorkspaceSnapshot> load() async => WorkspaceSnapshot(
    tasks: await tasks.load(),
    lists: await lists.load(),
    notes: await notes.load(),
    overrides: await tasks.loadOverrides(),
    boardOrder: await database.readBoardOrder(accountId),
    pendingChanges: await pendingCount(),
  );

  @override
  Future<TaskDraft?> loadDraft() => drafts.load();
  @override
  Future<void> saveDraft(TaskDraft draft) => drafts.save(draft);
  @override
  Future<int> pendingCount() => database.pendingCount(accountId);
  @override
  Future<void> saveTask(PlanivroTask task) => tasks.save(task);
  @override
  Future<void> deleteTask(PlanivroTask task) => tasks.delete(task);
  @override
  Future<void> saveOverride(OccurrenceOverride value) =>
      tasks.saveOverride(value);
  @override
  Future<void> saveBoardOrder(String day, List<String> taskKeys) =>
      database.writeBoardOrder(accountId, day, taskKeys);
  @override
  Future<void> saveList(TaskList list) => lists.save(list);
  @override
  Future<void> deleteList(TaskList list) => transaction(() async {
    final affected = await tasks.load();
    for (final task in affected.where((task) => task.listId == list.id)) {
      await tasks.save(task.copyWith(clearList: true));
    }
    await lists.delete(list);
  });
  @override
  Future<void> saveNote(PlanivroNote note) => notes.save(note);
  @override
  Future<void> deleteNote(PlanivroNote note) => transaction(() async {
    final affected = await tasks.load();
    for (final task in affected.where((task) => task.noteId == note.id)) {
      await tasks.save(task.copyWith(clearNote: true));
    }
    await notes.delete(note);
  });
  @override
  Future<void> close() => database.close();
}
