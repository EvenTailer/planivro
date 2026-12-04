import '../../../core/database/planivro_database.dart';
import '../../tasks/data/task_repository.dart';
import 'planivro_note.dart';

class NoteRepository {
  NoteRepository(this.database, this.accountId);
  final PlanivroDatabase database;
  final String accountId;

  Future<List<PlanivroNote>> load() async => (await database.readEntities(
    'note',
    accountId,
  )).map(PlanivroNote.fromJson).toList();

  Future<void> save(PlanivroNote note) => database.writeEntities(accountId, [
    EntityWrite('note', note.id, note.toJson()),
  ]);

  Future<void> delete(PlanivroNote note) => database.transaction(() async {
    final affected = (await TaskRepository(
      database,
      accountId,
    ).load()).where((task) => task.noteId == note.id);
    await database.writeEntities(accountId, [
      for (final task in affected)
        EntityWrite('task', task.id, task.copyWith(clearNote: true).toJson()),
      EntityWrite('note', note.id, note.toJson(), deleted: true),
    ]);
  });
}
