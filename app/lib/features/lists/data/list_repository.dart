import '../../../core/database/planivro_database.dart';
import '../../tasks/data/task_repository.dart';
import 'task_list.dart';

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

  Future<void> delete(TaskList list) => database.transaction(() async {
    final affected = (await TaskRepository(
      database,
      accountId,
    ).load()).where((task) => task.listId == list.id);
    await database.writeEntities(accountId, [
      for (final task in affected)
        EntityWrite('task', task.id, task.copyWith(clearList: true).toJson()),
      EntityWrite('list', list.id, list.toJson(), deleted: true),
    ]);
  });
}
