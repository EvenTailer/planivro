import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';

import 'support/workspace_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('legacy payloads and draft upgrade additively, preserving account data and outbox', () async {
    final directory = await Directory.systemTemp.createTemp(
      'planivro-subtasks-',
    );
    final databasePath = path.join(directory.path, 'workspace.sqlite');
    var database = await PlanivroDatabase.openFile(databasePath);
    var workspace = await WorkspaceFactory.withDatabase(
      database,
      accountId: 'alice',
    );
    final legacy = PlanivroTask(
      id: 'existing',
      title: 'Старая задача',
      schedule: TaskSchedule.day,
      plannedDate: DateTime(2026, 12, 7),
      recurrence: const RecurrenceRule(frequency: RepeatFrequency.daily),
    ).toJson()..remove('subtasks');
    final oldOccurrence = OccurrenceOverride(
      taskId: 'existing',
      originalDate: DateTime(2026, 12, 7),
      completed: true,
      movedDate: DateTime(2026, 12, 9),
      hasMoved: true,
    ).toJson()..remove('completedSubtaskIds');
    final oldDraft = const TaskDraft(title: 'Недописанная задача').toJson()
      ..remove('subtasks');
    try {
      await database.writeEntities('alice', [
        EntityWrite('task', 'existing', legacy),
        EntityWrite('occurrence', 'existing@2026-12-07', oldOccurrence),
      ]);
      await database.writeEntities('bob', [
        EntityWrite('task', 'private', {...legacy, 'id': 'private'}),
      ]);
      await database.writeTaskDraft('alice', oldDraft);
      final oldOutbox = await database.pendingCount('alice');
      await workspace.close();
      database = await PlanivroDatabase.openFile(databasePath);
      workspace = await WorkspaceFactory.withDatabase(
        database,
        accountId: 'alice',
      );
      expect(workspace.tasks.single.subtasks, isEmpty);
      expect(workspace.taskDraft!.subtasks, isEmpty);
      expect(workspace.taskDraft!.title, 'Недописанная задача');
      expect(workspace.pendingChangesCount, oldOutbox);
      final migratedOccurrence = workspace
          .occurrences(DateTime(2026, 12, 9), DateTime(2026, 12, 9))
          .singleWhere((item) => item.originalDate == DateTime(2026, 12, 7));
      expect(migratedOccurrence.completed, isTrue);
      expect(migratedOccurrence.completedSubtaskIds, isEmpty);
      final step = TaskSubtask(id: 'step-1', title: 'Первый шаг');
      await workspace.saveTask(
        workspace.tasks.single.copyWith(subtasks: [step]),
      );
      expect(
        (await database.readEntities('task', 'bob')).single['subtasks'],
        isNull,
      );
      expect(workspace.pendingChangesCount, oldOutbox + 1);
      final operations = await database
          .customSelect(
            "SELECT payload FROM outbox WHERE user_id = 'alice' ORDER BY rowid",
          )
          .get();
      final last = jsonDecode(
        operations.last.read<String>('payload'),
      ) as Map<String, dynamic>;
      expect((last['data'] as Map)['subtasks'], [step.toJson()]);
      await workspace.close();
      workspace = await WorkspaceFactory.open(
        databasePath: databasePath,
        accountId: 'alice',
      );
      expect(workspace.tasks.single.subtasks.single.title, 'Первый шаг');
      expect(workspace.taskDraft!.title, 'Недописанная задача');
    } finally {
      await workspace.close();
      final target = await directory.resolveSymbolicLinks();
      final temporaryRoot = await Directory.systemTemp.resolveSymbolicLinks();
      if (!path.isWithin(temporaryRoot, target) ||
          !path.basename(target).startsWith('planivro-subtasks-')) {
        throw StateError('Unexpected test cleanup: $target');
      }
      await directory.delete(recursive: true);
    }
  });

  test(
    'subtask drafts submit atomically and survive failed writes for one retry',
    () async {
      final workspace = await WorkspaceFactory.withDatabase(
        PlanivroDatabase.memory(),
      );
      addTearDown(workspace.close);
      final step = TaskSubtask(id: 'step-1', title: 'Не потерять шаг');
      final draft = TaskDraft(title: 'План', subtasks: [step]);
      await workspace.saveTaskDraft(draft);
      final database = databaseOf(workspace);
      await database.customStatement('''CREATE TEMP TRIGGER reject_subtasks
      BEFORE INSERT ON outbox BEGIN SELECT RAISE(ABORT, 'write-error'); END''');
      await expectLater(workspace.submitTaskDraft(draft), throwsA(anything));
      expect(workspace.tasks, isEmpty);
      expect(workspace.taskDraft!.subtasks.single.id, step.id);
      expect((await database.readTaskDraft('local'))!['subtasks'], [
        step.toJson(),
      ]);
      expect(await database.pendingCount('local'), 0);
      await database.customStatement('DROP TRIGGER reject_subtasks');
      await workspace.submitTaskDraft(draft);
      expect(workspace.tasks.single.subtasks.single.title, step.title);
      expect(workspace.taskDraft!.subtasks, isEmpty);
      expect(workspace.pendingChangesCount, 1);
      final instance = workspace
          .occurrences(DateTime(2026, 12, 7), DateTime(2026, 12, 7))
          .single;
      await workspace.toggleSubtask(instance, step.id);
      expect(workspace.tasks.single.subtasks.single.completed, isTrue);
      expect(workspace.tasks.single.completed, isFalse);
    },
  );

  test('repeat marks belong to original occurrence even after move, rename and pruning', () async {
    final workspace = await WorkspaceFactory.withDatabase(
      PlanivroDatabase.memory(),
    );
    addTearDown(workspace.close);
    final first = DateTime(2026, 12, 7);
    final second = addCalendarDays(first, 1);
    await workspace.saveTask(
      PlanivroTask(
        id: 'daily',
        title: 'Ежедневный план',
        schedule: TaskSchedule.day,
        plannedDate: first,
        recurrence: const RecurrenceRule(frequency: RepeatFrequency.daily),
        subtasks: [
          TaskSubtask(id: 'step-1', title: 'Разминка'),
          TaskSubtask(id: 'step-2', title: 'Основная часть'),
        ],
      ),
    );
    var occurrences = workspace.occurrences(first, second);
    await workspace.toggleSubtask(occurrences.first, 'step-1');
    occurrences = workspace.occurrences(first, second);
    expect(occurrences.first.subtasks.first.completed, isTrue);
    expect(occurrences.last.subtasks.first.completed, isFalse);
    expect(workspace.tasks.single.subtasks.first.completed, isFalse);
    await workspace.moveOccurrence(occurrences.first, DateTime(2026, 12, 20));
    await workspace.saveTask(
      workspace.tasks.single.copyWith(
        subtasks: [
          workspace.tasks.single.subtasks.first.copyWith(
            title: 'Переименованная разминка',
          ),
          workspace.tasks.single.subtasks.last,
        ],
      ),
    );
    var moved = workspace
        .occurrences(DateTime(2026, 12, 20), DateTime(2026, 12, 20))
        .singleWhere((item) => item.originalDate == first);
    expect(moved.subtasks.first.completed, isTrue);
    expect(moved.subtasks.first.title, 'Переименованная разминка');
    await workspace.toggleSubtask(moved, 'step-2');
    final database = databaseOf(workspace);
    final beforePrune = workspace.pendingChangesCount;
    await database.customStatement('''CREATE TEMP TRIGGER reject_prune
      BEFORE INSERT ON outbox WHEN NEW.entity_kind = 'occurrence'
      BEGIN SELECT RAISE(ABORT, 'prune-failure'); END''');
    await expectLater(
      workspace.saveTask(
        workspace.tasks.single.copyWith(
          subtasks: [workspace.tasks.single.subtasks.last],
        ),
      ),
      throwsA(anything),
    );
    expect(workspace.tasks.single.subtasks, hasLength(2));
    expect(await database.pendingCount('local'), beforePrune);
    await database.customStatement('DROP TRIGGER reject_prune');
    await workspace.saveTask(
      workspace.tasks.single.copyWith(
        subtasks: [workspace.tasks.single.subtasks.last],
      ),
    );
    moved = workspace
        .occurrences(DateTime(2026, 12, 20), DateTime(2026, 12, 20))
        .singleWhere((item) => item.originalDate == first);
    expect(moved.subtasks.single.completed, isTrue);
    expect(moved.completedSubtaskIds, {'step-2'});
    expect(moved.originalDate, first);
    expect(
      workspace.occurrences(second, second).single.subtasks.single.completed,
      isFalse,
    );
    await database.customStatement('''CREATE TEMP TRIGGER reject_marks
      BEFORE INSERT ON outbox BEGIN SELECT RAISE(ABORT, 'write-error'); END''');
    final before = workspace.pendingChangesCount;
    await expectLater(
      workspace.toggleSubtask(moved, 'step-2'),
      throwsA(anything),
    );
    expect(
      workspace
          .occurrences(DateTime(2026, 12, 20), DateTime(2026, 12, 20))
          .singleWhere((item) => item.originalDate == first)
          .subtasks
          .single
          .completed,
      isTrue,
    );
    expect(await database.pendingCount('local'), before);
  });

  test(
    'invalid checklist is rejected before replacing the stored task',
    () async {
      final workspace = await WorkspaceFactory.withDatabase(
        PlanivroDatabase.memory(),
      );
      addTearDown(workspace.close);
      final task = PlanivroTask(title: 'План');
      await workspace.saveTask(task);
      final pending = workspace.pendingChangesCount;
      for (final items in [
        [TaskSubtask(id: 'step', title: '')],
        [
          TaskSubtask(id: 'same', title: 'Один'),
          TaskSubtask(id: 'same', title: 'Два'),
        ],
        List.generate(
          101,
          (index) => TaskSubtask(id: 'step-$index', title: 'Шаг'),
        ),
      ]) {
        await expectLater(
          workspace.saveTask(task.copyWith(subtasks: items)),
          throwsArgumentError,
        );
        expect(workspace.tasks.single.subtasks, isEmpty);
        expect(workspace.pendingChangesCount, pending);
      }
    },
  );
}
