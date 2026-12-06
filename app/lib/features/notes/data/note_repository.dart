import '../../../core/database/planivro_database.dart';
import '../domain/planivro_note.dart';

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

  Future<void> delete(PlanivroNote note) => database.writeEntities(accountId, [
    EntityWrite('note', note.id, note.toJson(), deleted: true),
  ]);
}
