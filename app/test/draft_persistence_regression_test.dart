import 'support/workspace_database.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/features/tasks/data/task_draft_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('complete draft survives reopening a real SQLite file without content outbox', () async {
    final directory = await Directory.systemTemp.createTemp('planivro-round3-');
    final databasePath = path.join(directory.path, 'draft.sqlite');
    var workspace = await WorkspaceFactory.open(
      databasePath: databasePath,
      accountId: 'personal',
    );
    try {
      await workspace.saveList(name: 'Сценарии');
      final draft = TaskDraft(
        title: 'Не потерять недописанную мысль',
        listId: workspace.lists.single.id,
        schedule: TaskSchedule.day,
        plannedDate: DateTime(2035, 6, 11),
        scheduledTime: '19:35',
        recurrence: RecurrenceRule(
          frequency: RepeatFrequency.weekly,
          weekdays: {1, 4},
          until: DateTime(2035, 7, 30),
        ),
      );
      final outboxBefore = workspace.pendingChangesCount;
      await workspace.saveTaskDraft(draft);
      await workspace.close();
      workspace = await WorkspaceFactory.open(
        databasePath: databasePath,
        accountId: 'personal',
      );
      expect(workspace.taskDraft!.toJson(), draft.toJson());
      expect(workspace.tasks, isEmpty);
      expect(workspace.pendingChangesCount, outboxBefore);
    } finally {
      await workspace.close();
      final target = await directory.resolveSymbolicLinks();
      final temporaryRoot = await Directory.systemTemp.resolveSymbolicLinks();
      if (!path.isWithin(temporaryRoot, target) ||
          !path.basename(target).startsWith('planivro-round3-')) {
        throw StateError('Refusing unexpected test cleanup: $target');
      }
      await directory.delete(recursive: true);
    }
  });

  test(
    'drafts are isolated by account and do not create content operations',
    () async {
      final db = PlanivroDatabase.memory();
      addTearDown(db.close);
      final first = TaskDraftRepository(db, 'first');
      final second = TaskDraftRepository(db, 'second');
      await first.save(const TaskDraft(title: 'Первый'));
      await second.save(const TaskDraft(title: 'Другой'));
      await first.save(const TaskDraft());
      expect((await second.load())!.title, 'Другой');
      expect((await first.load())!.title, isEmpty);
      expect(await db.pendingCount('first'), 0);
      expect(await db.pendingCount('second'), 0);
    },
  );

  test('failure while clearing submitted draft rolls task and outbox back together', () async {
    final workspace = await WorkspaceFactory.withDatabase(
      PlanivroDatabase.memory(),
    );
    addTearDown(workspace.close);
    const draft = TaskDraft(title: 'Транзакционная задача');
    await workspace.saveTaskDraft(draft);
    await databaseOf(workspace)
        .customStatement('''CREATE TEMP TRIGGER reject_clear
      BEFORE UPDATE ON task_drafts WHEN json_extract(NEW.payload, '\$.title') = ''
      BEGIN SELECT RAISE(ABORT, 'draft-clear-failure'); END''');
    await expectLater(workspace.submitTaskDraft(draft), throwsA(anything));
    expect(await databaseOf(workspace).readEntities('task', 'local'), isEmpty);
    expect(await databaseOf(workspace).pendingCount('local'), 0);
    expect(
      (await databaseOf(workspace).readTaskDraft('local'))!['title'],
      draft.title,
    );
    expect(workspace.taskDraft!.title, draft.title);
    await databaseOf(workspace).customStatement('DROP TRIGGER reject_clear');
    await workspace.submitTaskDraft(draft);
    expect(workspace.tasks, hasLength(1));
    expect(workspace.pendingChangesCount, 1);
    expect(
      (await databaseOf(workspace).readTaskDraft('local'))!['title'],
      isEmpty,
    );
  });

  test(
    'outbox failure preserves the complete draft for a single successful retry',
    () async {
      final workspace = await WorkspaceFactory.withDatabase(
        PlanivroDatabase.memory(),
      );
      addTearDown(workspace.close);
      final draft = TaskDraft(
        title: 'Сохранить параметры',
        schedule: TaskSchedule.day,
        plannedDate: DateTime(2035, 6, 11),
        scheduledTime: '08:45',
        recurrence: RecurrenceRule(
          frequency: RepeatFrequency.daily,
          until: DateTime(2035, 6, 20),
        ),
      );
      await workspace.saveTaskDraft(draft);
      await databaseOf(workspace).customStatement(
        '''CREATE TEMP TRIGGER reject_task
      BEFORE INSERT ON outbox BEGIN SELECT RAISE(ABORT, 'outbox-failure'); END''',
      );
      await expectLater(workspace.submitTaskDraft(draft), throwsA(anything));
      expect(workspace.taskDraft!.toJson(), draft.toJson());
      expect(
        await databaseOf(workspace).readTaskDraft('local'),
        draft.toJson(),
      );
      expect(workspace.tasks, isEmpty);
      await databaseOf(workspace).customStatement('DROP TRIGGER reject_task');
      await workspace.submitTaskDraft(draft);
      expect(workspace.tasks, hasLength(1));
      expect(workspace.tasks.single.scheduledTime, '08:45');
      expect(workspace.tasks.single.recurrence.until, DateTime(2035, 6, 20));
      expect(workspace.taskDraft!.title, isEmpty);
      expect(workspace.taskDraft!.scheduledTime, isNull);
      expect(workspace.taskDraft!.recurrence.frequency, RepeatFrequency.none);
    },
  );

  test(
    'submission cannot erase a newer draft queued before its transaction runs',
    () async {
      final workspace = await WorkspaceFactory.withDatabase(
        PlanivroDatabase.memory(),
      );
      addTearDown(workspace.close);
      const oldDraft = TaskDraft(title: 'Отправляемая задача');
      const newDraft = TaskDraft(title: 'Уже следующая мысль');
      await workspace.saveTaskDraft(oldDraft);
      final submitted = workspace.submitTaskDraft(oldDraft);
      final persisted = workspace.saveTaskDraft(newDraft);
      await submitted;
      await persisted;
      expect(workspace.tasks.single.title, oldDraft.title);
      expect(workspace.taskDraft!.title, newDraft.title);
      expect(
        (await databaseOf(workspace).readTaskDraft('local'))!['title'],
        newDraft.title,
      );
    },
  );

  test(
    'list deletion and its draft reassignment roll back as one operation',
    () async {
      final workspace = await WorkspaceFactory.withDatabase(
        PlanivroDatabase.memory(),
      );
      addTearDown(workspace.close);
      await workspace.saveList(name: 'Нельзя удалить частично');
      final listId = workspace.lists.single.id;
      await workspace.saveTask(PlanivroTask(title: 'В списке', listId: listId));
      await workspace.saveTaskDraft(
        TaskDraft(title: 'Ещё черновик', listId: listId),
      );
      final countBefore = workspace.pendingChangesCount;
      await databaseOf(workspace).customStatement(
        '''CREATE TEMP TRIGGER reject_reassignment
      BEFORE UPDATE ON task_drafts BEGIN SELECT RAISE(ABORT, 'draft-write-failure'); END''',
      );
      await expectLater(workspace.deleteList(listId), throwsA(anything));
      expect(
        await databaseOf(workspace).readEntities('list', 'local'),
        hasLength(1),
      );
      expect(
        (await databaseOf(
          workspace,
        ).readEntities('task', 'local')).single['listId'],
        listId,
      );
      expect(await databaseOf(workspace).pendingCount('local'), countBefore);
      expect(workspace.taskDraft!.listId, listId);
      await databaseOf(workspace)
          .customStatement('DROP TRIGGER reject_reassignment');
      await workspace.deleteList(listId);
      expect(workspace.lists, isEmpty);
      expect(workspace.tasks.single.listId, isNull);
      expect(workspace.taskDraft!.listId, isNull);
    },
  );

  test('a failed draft write is visibly dirty and can be flushed without losing latest text', () async {
    final workspace = await WorkspaceFactory.withDatabase(
      PlanivroDatabase.memory(),
    );
    addTearDown(workspace.close);
    await workspace.saveTaskDraft(const TaskDraft(title: 'Старое'));
    await databaseOf(workspace).customStatement(
      '''CREATE TEMP TRIGGER reject_draft
      BEFORE UPDATE ON task_drafts BEGIN SELECT RAISE(ABORT, 'disk-write-failure'); END''',
    );
    await expectLater(
      workspace.saveTaskDraft(const TaskDraft(title: 'Новое несохранённое')),
      throwsA(anything),
    );
    expect(workspace.taskDraft!.title, 'Новое несохранённое');
    expect(workspace.taskDraftDirty, isTrue);
    expect(workspace.taskDraftError, isNotNull);
    expect(
      (await databaseOf(workspace).readTaskDraft('local'))!['title'],
      'Старое',
    );
    await workspace.refresh();
    expect(
      workspace.taskDraftDirty,
      isTrue,
      reason:
          'A successful content refresh cannot mark an unsaved draft durable',
    );
    expect(workspace.taskDraftError, isNotNull);
    await expectLater(
      workspace.flushPendingWrites(),
      throwsA(anything),
      reason: 'The exit/navigation gate must keep rejecting while storage still fails',
    );
    await databaseOf(workspace).customStatement('DROP TRIGGER reject_draft');
    await workspace.flushPendingWrites();
    expect(workspace.taskDraftDirty, isFalse);
    expect(workspace.taskDraftError, isNull);
    expect(
      (await databaseOf(workspace).readTaskDraft('local'))!['title'],
      'Новое несохранённое',
    );
  });
}
