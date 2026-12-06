import '../../../core/database/planivro_database.dart';
import '../domain/task_list.dart';

class ListRepository {
  ListRepository(this.database, this.accountId);
  final PlanivroDatabase database;
  final String accountId;

  Future<List<TaskList>> load() async => (await database.readEntities(
    'list',
    accountId,
  )).map(TaskList.fromJson).toList();

  Future<void> save(TaskList list) => database.writeEntities(accountId, [
    EntityWrite('list', list.id, list.toJson()),
  ]);

  Future<void> delete(TaskList list) => database.writeEntities(accountId, [
    EntityWrite('list', list.id, list.toJson(), deleted: true),
  ]);
}
