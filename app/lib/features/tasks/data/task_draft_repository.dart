import '../../../core/database/planivro_database.dart';
import '../domain/task_draft.dart';

class TaskDraftRepository {
  const TaskDraftRepository(this.database, this.accountId);
  final PlanivroDatabase database;
  final String accountId;

  Future<TaskDraft?> load() async {
    final json = await database.readTaskDraft(accountId);
    return json == null ? null : TaskDraft.fromJson(json);
  }

  Future<void> save(TaskDraft draft) =>
      database.writeTaskDraft(accountId, draft.toJson());
}
