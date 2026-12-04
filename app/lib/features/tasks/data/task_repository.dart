import '../../../core/database/planivro_database.dart';
import '../domain/task_models.dart';

class TaskRepository {
  TaskRepository(this.database, this.accountId);
  final PlanivroDatabase database;
  final String accountId;

  Future<List<PlanivroTask>> load() async => (await database.readEntities(
    'task',
    accountId,
  )).map(PlanivroTask.fromJson).toList();

  Future<Map<String, OccurrenceOverride>> loadOverrides() async {
    final values = (await database.readEntities(
      'occurrence',
      accountId,
    )).map(OccurrenceOverride.fromJson);
    return {for (final value in values) value.key: value};
  }

  Future<void> save(PlanivroTask task) => database.writeEntities(accountId, [
    EntityWrite('task', task.id, task.toJson()),
  ]);

  Future<void> saveOverride(OccurrenceOverride value) => database.writeEntities(
    accountId,
    [EntityWrite('occurrence', value.key, value.toJson())],
  );

  Future<void> delete(PlanivroTask task) => database.writeEntities(accountId, [
    EntityWrite('task', task.id, task.toJson(), deleted: true),
  ]);
}
