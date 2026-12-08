import 'support/workspace_database.dart';

import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqlite3/sqlite3.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';

Future<void> removeTestDirectory(Directory directory) async {
  final root = await Directory.systemTemp.resolveSymbolicLinks();
  final target = await directory.resolveSymbolicLinks();
  if (!path.isWithin(root, target) ||
      !path.basename(target).startsWith('planivro-draft-test-')) {
    throw StateError('Unexpected cleanup target');
  }
  await directory.delete(recursive: true);
}

TaskDraft exampleDraft({String? listId}) => TaskDraft(
  title: 'Сценарий в дороге',
  schedule: TaskSchedule.day,
  plannedDate: DateTime(2027, 1, 4),
  listId: listId,
  scheduledTime: '14:30',
  recurrence: RecurrenceRule(
    frequency: RepeatFrequency.weekly,
    weekdays: {1, 4},
    until: DateTime(2027, 2, 4),
  ),
);

class RefreshFailureDatabase extends PlanivroDatabase {
  RefreshFailureDatabase() : super(NativeDatabase.memory());
  bool failEntityReads = false;

  @override
  Future<List<Map<String, dynamic>>> readEntities(
    String kind,
    String accountId,
  ) {
    if (failEntityReads) throw StateError('Injected refresh read failure');
    return super.readEntities(kind, accountId);
  }
}

void main() {
  test('committed submission succeeds without a fallible post-commit entity refresh', () async {
    final database = RefreshFailureDatabase();
    final workspace = await WorkspaceFactory.withDatabase(database);
    try {
      final draft = exampleDraft().copyWith(title: '  Без дубликата  ');
      await workspace.saveTaskDraft(draft);
      database.failEntityReads = true;
      final saved = await workspace.submitTaskDraft(draft);
      expect(saved.title, 'Без дубликата');
      expect(workspace.tasks.single.id, saved.id);
      expect(workspace.tasks.single.title, saved.title);
      expect(workspace.pendingChangesCount, 1);
      expect(workspace.taskDraft!.title, isEmpty);
      expect(workspace.taskDraftDirty, isFalse);
      expect(workspace.error, isNull);
      // Prove the fault is active, rather than silently disabling its assertion.
      await expectLater(workspace.refresh(), throwsStateError);
      database.failEntityReads = false;
      await workspace.refresh();
      expect(workspace.tasks, hasLength(1));
      expect(workspace.tasks.single.id, saved.id);
      expect(workspace.pendingChangesCount, 1);
      expect((await database.readTaskDraft('local'))!['title'], isEmpty);
    } finally {
      await workspace.close();
    }
  });
  test('full unfinished draft survives reopening and stays account-scoped without outbox', () async {
    final directory = await Directory.systemTemp.createTemp(
      'planivro-draft-test-',
    );
    final file = path.join(directory.path, 'workspace.sqlite');
    var workspace = await WorkspaceFactory.open(
      databasePath: file,
      accountId: 'first',
    );
    try {
      await workspace.saveList(id: null, name: 'Видео');
      final draft = exampleDraft(listId: workspace.lists.single.id);
      await workspace.saveTaskDraft(draft);
      expect(workspace.tasks, isEmpty);
      expect(
        workspace.pendingChangesCount,
        1,
        reason: 'Only the list belongs in outbox',
      );
      await workspace.close();
      workspace = await WorkspaceFactory.open(
        databasePath: file,
        accountId: 'second',
      );
      expect(workspace.taskDraft, isNull);
      expect(workspace.lists, isEmpty);
      await workspace.saveTaskDraft(const TaskDraft(title: 'Другой аккаунт'));
      await workspace.close();
      workspace = await WorkspaceFactory.open(
        databasePath: file,
        accountId: 'first',
      );
      expect(workspace.taskDraft!.toJson(), draft.toJson());
      expect(workspace.tasks, isEmpty);
      expect(workspace.taskDraftDirty, isFalse);
    } finally {
      await workspace.close();
      await removeTestDirectory(directory);
    }
  });

  test('submission and draft clear roll back together; success only clears entry fields', () async {
    final db = PlanivroDatabase.memory();
    final workspace = await WorkspaceFactory.withDatabase(db);
    try {
      final draft = exampleDraft();
      await workspace.saveTaskDraft(draft);
      await db.customStatement(
        '''CREATE TEMP TRIGGER reject_draft BEFORE UPDATE ON task_drafts
        BEGIN SELECT RAISE(ABORT, 'draft-clear-failure'); END''',
      );
      await expectLater(workspace.submitTaskDraft(draft), throwsA(anything));
      expect(workspace.tasks, isEmpty);
      expect(await db.pendingCount('local'), 0);
      expect(workspace.taskDraft!.toJson(), draft.toJson());
      expect(await db.readTaskDraft('local'), draft.toJson());
      await db.customStatement('DROP TRIGGER reject_draft');
      final task = await workspace.submitTaskDraft(draft);
      expect(workspace.tasks.single.id, task.id);
      expect(workspace.taskDraft!.title, isEmpty);
      expect(workspace.taskDraft!.scheduledTime, isNull);
      expect(workspace.taskDraft!.recurrence.frequency, RepeatFrequency.none);
      expect(workspace.taskDraft!.schedule, draft.schedule);
      expect(workspace.taskDraft!.plannedDate, draft.plannedDate);
      expect(workspace.taskDraft!.userEdited, isFalse);
      expect(await db.pendingCount('local'), 1);
    } finally {
      await workspace.close();
    }
  });

  test('latest edit during submission survives and dirty drafts block flush until retry succeeds', () async {
    final db = PlanivroDatabase.memory();
    final workspace = await WorkspaceFactory.withDatabase(db);
    try {
      final draft = exampleDraft();
      await workspace.saveTaskDraft(draft);
      final submitted = workspace.submitTaskDraft(draft);
      final newer = draft.copyWith(title: 'Следующая мысль');
      final saved = workspace.saveTaskDraft(newer);
      await submitted;
      await saved;
      expect(workspace.taskDraft!.title, newer.title);
      expect((await db.readTaskDraft('local'))!['title'], newer.title);
      await db.customStatement(
        '''CREATE TEMP TRIGGER reject_save BEFORE UPDATE ON task_drafts
        BEGIN SELECT RAISE(ABORT, 'draft-save-failure'); END''',
      );
      final failed = newer.copyWith(title: 'Не терять при ошибке');
      await expectLater(workspace.saveTaskDraft(failed), throwsA(anything));
      expect(workspace.taskDraft!.title, failed.title);
      expect(workspace.taskDraftDirty, isTrue);
      await expectLater(workspace.flushPendingWrites(), throwsA(anything));
      await db.customStatement('DROP TRIGGER reject_save');
      await workspace.flushPendingWrites();
      expect(workspace.taskDraftDirty, isFalse);
      expect(workspace.taskDraftError, isNull);
      expect((await db.readTaskDraft('local'))!['title'], failed.title);
    } finally {
      await workspace.close();
    }
  });

  test('v1 to v2 migration preserves existing tasks and outbox before adding draft storage', () async {
    final directory = await Directory.systemTemp.createTemp(
      'planivro-draft-test-',
    );
    final file = path.join(directory.path, 'legacy.sqlite');
    final legacy = sqlite3.open(file);
    final task = PlanivroTask(
      id: 'legacy-task',
      title: 'Уже сохранённая задача',
    );
    for (final table in ['tasks', 'task_lists', 'notes', 'task_occurrences']) {
      legacy.execute(
        '''CREATE TABLE $table(user_id TEXT NOT NULL, id TEXT NOT NULL,
        payload TEXT NOT NULL, revision INTEGER NOT NULL DEFAULT 1, deleted INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY(user_id,id))''',
      );
    }
    legacy.execute(
      '''CREATE TABLE outbox(operation_id TEXT PRIMARY KEY, user_id TEXT NOT NULL,
      entity_kind TEXT NOT NULL, entity_id TEXT NOT NULL, payload TEXT NOT NULL, created_at TEXT NOT NULL)''',
    );
    legacy.execute('INSERT INTO tasks(user_id,id,payload) VALUES(?,?,?)', [
      'local',
      task.id,
      jsonEncode(task.toJson()),
    ]);
    legacy.execute('INSERT INTO outbox VALUES(?,?,?,?,?,?)', [
      'existing-operation',
      'local',
      'task',
      task.id,
      '{}',
      '2026-12-04',
    ]);
    legacy.execute('PRAGMA user_version = 1');
    legacy.close();
    final workspace = await WorkspaceFactory.open(databasePath: file);
    try {
      expect(workspace.tasks.single.title, task.title);
      expect(workspace.pendingChangesCount, 1);
      expect(workspace.taskDraft, isNull);
      await workspace.saveTaskDraft(exampleDraft());
      expect(
        await databaseOf(workspace).readTaskDraft('local'),
        exampleDraft().toJson(),
      );
      expect(workspace.pendingChangesCount, 1);
      final version = await databaseOf(workspace)
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.data.values.single, 5);
    } finally {
      await workspace.close();
      await removeTestDirectory(directory);
    }
  });
}
