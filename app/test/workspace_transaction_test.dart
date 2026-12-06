import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';

class SnapshotFailureDatabase extends PlanivroDatabase {
  SnapshotFailureDatabase() : super(NativeDatabase.memory());
  bool failReads = false;

  @override
  Future<List<Map<String, dynamic>>> readEntities(
    String kind,
    String accountId,
  ) {
    if (failReads) throw StateError('injected private SQL details');
    return super.readEntities(kind, accountId);
  }
}

void main() {
  test(
    'failed post-write snapshot rolls task and outbox back before retry',
    () async {
      final database = SnapshotFailureDatabase();
      final workspace = await WorkspaceFactory.withDatabase(database);
      addTearDown(workspace.close);
      database.failReads = true;
      await expectLater(
        workspace.saveTask(PlanivroTask(title: 'Сохранить')),
        throwsStateError,
      );
      expect(workspace.tasks, isEmpty);
      expect(workspace.error, isNot(contains('private SQL')));
      database.failReads = false;
      expect(await database.readEntities('task', 'local'), isEmpty);
      expect(await database.pendingCount('local'), 0);
      await workspace.saveTask(PlanivroTask(title: 'Сохранить'));
      expect(workspace.tasks, hasLength(1));
      expect(await database.pendingCount('local'), 1);
    },
  );

  test(
    'failed delete snapshot retains list, task link and durable draft',
    () async {
      final database = SnapshotFailureDatabase();
      final workspace = await WorkspaceFactory.withDatabase(database);
      addTearDown(workspace.close);
      await workspace.saveList(name: 'Мои дела');
      final list = workspace.lists.single;
      await workspace.saveTask(PlanivroTask(title: 'Задача', listId: list.id));
      final draft = TaskDraft(title: 'Черновик', listId: list.id);
      await workspace.saveTaskDraft(draft);
      final pending = workspace.pendingChangesCount;
      database.failReads = true;
      await expectLater(workspace.deleteList(list.id), throwsStateError);
      expect(workspace.taskDraft!.listId, list.id);
      expect(workspace.lists.single.id, list.id);
      database.failReads = false;
      expect((await database.readTaskDraft('local'))!['listId'], list.id);
      expect(
        (await database.readEntities('task', 'local')).single['listId'],
        list.id,
      );
      expect(await database.pendingCount('local'), pending);
      await workspace.deleteList(list.id);
      expect(workspace.lists, isEmpty);
      expect(workspace.tasks.single.listId, isNull);
      expect(workspace.taskDraft!.listId, isNull);
      expect((await database.readTaskDraft('local'))!['listId'], isNull);
    },
  );
}
