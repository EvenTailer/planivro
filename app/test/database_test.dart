import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';

void main() {
  test(
    'day order and its pending operation are durable and account-scoped',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'planivro-db-test-',
      );
      final dbPath = path.join(directory.path, 'workspace.sqlite');
      final database = await PlanivroDatabase.openFile(dbPath);
      var workspace = await WorkspaceFactory.withDatabase(
        database,
        accountId: 'first',
      );
      final day = DateTime(2026, 12, 8);
      final titles = ['Альфа', 'Бета', 'Гамма'];
      Future<void> seed() async {
        for (final (index, title) in titles.indexed) {
          await workspace.saveTask(
            PlanivroTask(
              id: 'task-$index',
              title: title,
              schedule: TaskSchedule.day,
              plannedDate: day,
              recurrence: const RecurrenceRule(
                frequency: RepeatFrequency.daily,
              ),
            ),
          );
        }
      }

      Iterable<String> order() => workspace
          .orderedBoardDay(day, workspace.occurrences(day, day))
          .map((item) => item.task.title);
      try {
        await seed();
        final tasks = workspace.occurrences(day, day);
        await database.customStatement('''
          CREATE TRIGGER fail_board_order BEFORE INSERT ON outbox
          WHEN NEW.entity_kind = 'board_order'
          BEGIN SELECT RAISE(ABORT, 'test failure'); END
        ''');
        await expectLater(
          workspace.reorderBoardDay(tasks[2], tasks[0], after: false),
          throwsA(anything),
        );
        expect(order(), titles);
        expect(workspace.pendingChangesCount, 3);
        await database.customStatement('DROP TRIGGER fail_board_order');
        await workspace.reorderBoardDay(tasks[2], tasks[0], after: false);
        expect(order(), [titles[2], titles[0], titles[1]]);
        final tomorrow = addCalendarDays(day, 1);
        expect(
          workspace
              .orderedBoardDay(
                tomorrow,
                workspace.occurrences(tomorrow, tomorrow),
              )
              .map((item) => item.task.title),
          titles,
        );
        expect(workspace.pendingChangesCount, 4);
        await workspace.close();
        workspace.dispose();
        workspace = await WorkspaceFactory.open(
          databasePath: dbPath,
          accountId: 'second',
        );
        await seed();
        expect(order(), titles);
        await workspace.close();
        workspace.dispose();
        workspace = await WorkspaceFactory.open(
          databasePath: dbPath,
          accountId: 'first',
        );
        expect(order(), [titles[2], titles[0], titles[1]]);
        expect(
          workspace.tasks.every((item) => item.plannedDate == day),
          isTrue,
        );
      } finally {
        await workspace.close();
        workspace.dispose();
        final resolved = await directory.resolveSymbolicLinks();
        final temp = await Directory.systemTemp.resolveSymbolicLinks();
        if (!path.isWithin(temp, resolved) ||
            !path.basename(resolved).startsWith('planivro-db-test-')) {
          throw StateError(
            'Refusing to remove unexpected test directory: $resolved',
          );
        }
        await directory.delete(recursive: true);
      }
    },
  );

  test('tasks, lists, rich text and occurrence exceptions survive reopening SQLite', () async {
    final directory = await Directory.systemTemp.createTemp(
      'planivro-db-test-',
    );
    final dbPath = '${directory.path}/workspace.sqlite';
    var workspace = await WorkspaceFactory.open(databasePath: dbPath);
    try {
      await workspace.saveList(name: 'Работа');
      final list = workspace.lists.single;
      final delta = jsonEncode([
        {
          'insert': 'Важная мысль',
          'attributes': {'bold': true, 'size': '24'},
        },
        {'insert': '\n'},
      ]);
      final note = PlanivroNote(title: 'Свободная запись', deltaJson: delta);
      await workspace.saveNote(note);
      final task = PlanivroTask(
        title: 'Повтор',
        listId: list.id,
        noteId: note.id,
        schedule: TaskSchedule.day,
        plannedDate: DateTime(2026, 12, 4),
        recurrence: RecurrenceRule(
          frequency: RepeatFrequency.daily,
          until: DateTime(2026, 12, 6),
        ),
      );
      await workspace.saveTask(task);
      final instance = workspace
          .occurrences(DateTime(2026, 12, 4), DateTime(2026, 12, 4))
          .single;
      await workspace.toggleOccurrence(instance);
      await workspace.moveOccurrence(instance, DateTime(2026, 12, 10));
      await workspace.close();
      workspace.dispose();
      workspace = await WorkspaceFactory.open(databasePath: dbPath);
      expect(workspace.notes.single.deltaJson, delta);
      expect(workspace.notes.single.plainText, 'Важная мысль\n');
      final moved = workspace
          .occurrences(DateTime(2026, 12, 10), DateTime(2026, 12, 10))
          .single;
      expect(moved.completed, isTrue);
      expect(moved.originalDate, DateTime(2026, 12, 4));
      await workspace.deleteOccurrence(moved);
      await workspace.close();
      workspace.dispose();
      workspace = await WorkspaceFactory.open(databasePath: dbPath);
      expect(
        workspace
            .occurrences(DateTime(2026, 12, 4), DateTime(2026, 12, 10))
            .map((item) => item.date),
        [DateTime(2026, 12, 5), DateTime(2026, 12, 6)],
      );
      await workspace.deleteList(list.id);
      expect(workspace.tasks.single.listId, isNull);
      expect(workspace.notes, hasLength(1));
      expect(workspace.tasks.single.noteId, note.id);
      await workspace.deleteNote(note.id);
      expect(workspace.tasks.single.noteId, isNull);
      expect(workspace.pendingChangesCount, greaterThan(0));
    } finally {
      await workspace.close();
      workspace.dispose();
      final target = await directory.resolveSymbolicLinks();
      final tempRoot = await Directory.systemTemp.resolveSymbolicLinks();
      if (!path.isWithin(tempRoot, target) ||
          !path.basename(target).startsWith('planivro-db-test-')) {
        throw StateError(
          'Refusing to remove unexpected test directory: $target',
        );
      }
      await directory.delete(recursive: true);
    }
  });

  test('outbox insertion failure rolls entity write back', () async {
    final database = PlanivroDatabase.memory();
    final workspace = await WorkspaceFactory.withDatabase(database);
    try {
      await database.customStatement(
        '''CREATE TRIGGER fail_outbox BEFORE INSERT ON outbox
        BEGIN SELECT RAISE(ABORT, 'test failure'); END''',
      );
      await expectLater(
        workspace.saveTask(PlanivroTask(title: 'Must not survive')),
        throwsA(anything),
      );
      expect(await database.readEntities('task', 'local'), isEmpty);
      expect(await database.pendingCount('local'), 0);
      expect(workspace.tasks, isEmpty);
    } finally {
      await workspace.close();
      workspace.dispose();
    }
  });

  test(
    'list deletion and task reassignment roll back together if outbox fails',
    () async {
      final database = PlanivroDatabase.memory();
      final workspace = await WorkspaceFactory.withDatabase(database);
      try {
        await workspace.saveList(name: 'Keep');
        final list = workspace.lists.single;
        await workspace.saveTask(
          PlanivroTask(title: 'Keep task', listId: list.id),
        );
        final count = workspace.pendingChangesCount;
        await database.customStatement(
          '''CREATE TRIGGER fail_list_delete BEFORE INSERT ON outbox
        WHEN NEW.entity_kind = 'list' BEGIN SELECT RAISE(ABORT, 'test failure'); END''',
        );
        await expectLater(workspace.deleteList(list.id), throwsA(anything));
        await workspace.refresh();
        expect(workspace.lists.single.id, list.id);
        expect(workspace.tasks.single.listId, list.id);
        expect(workspace.pendingChangesCount, count);
      } finally {
        await workspace.close();
        workspace.dispose();
      }
    },
  );

  test('invalid recurrence and corrupted delta are rejected without destroying saved content', () async {
    final workspace = await WorkspaceFactory.withDatabase(
      PlanivroDatabase.memory(),
    );
    try {
      final note = PlanivroNote(
        title: 'Keep',
        deltaJson: '[{"insert":"Keep\\n"}]',
      );
      await workspace.saveNote(note);
      await expectLater(
        workspace.saveNote(note.copyWith(deltaJson: '{broken')),
        throwsFormatException,
      );
      expect(workspace.notes.single.deltaJson, note.deltaJson);
      await expectLater(
        workspace.saveTask(
          PlanivroTask(
            title: 'Invalid',
            schedule: TaskSchedule.week,
            plannedDate: DateTime(2026, 12, 4),
            recurrence: const RecurrenceRule(frequency: RepeatFrequency.daily),
          ),
        ),
        throwsArgumentError,
      );
      await expectLater(
        workspace.saveTask(
          PlanivroTask(
            title: 'Invalid',
            schedule: TaskSchedule.day,
            plannedDate: DateTime(2026, 12, 4),
            recurrence: RecurrenceRule(
              frequency: RepeatFrequency.daily,
              until: DateTime(2026, 12, 3),
            ),
          ),
        ),
        throwsArgumentError,
      );
      expect(workspace.tasks, isEmpty);
    } finally {
      await workspace.close();
      workspace.dispose();
    }
  });

  test(
    'time and absolute reminder persist, invalid time cannot overwrite a task',
    () async {
      final workspace = await WorkspaceFactory.withDatabase(
        PlanivroDatabase.memory(),
      );
      try {
        final reminder = DateTime.utc(2027, 1, 2, 8, 45);
        final task = PlanivroTask(
          title: 'Встреча',
          schedule: TaskSchedule.day,
          plannedDate: DateTime(2027, 1, 2),
          scheduledTime: '12:00',
          reminderAt: reminder,
        );
        await workspace.saveTask(task);
        await workspace.refresh();
        expect(workspace.tasks.single.scheduledTime, '12:00');
        expect(workspace.tasks.single.reminderAt, reminder);
        final count = workspace.pendingChangesCount;
        await expectLater(
          workspace.saveTask(task.copyWith(scheduledTime: '24:99')),
          throwsArgumentError,
        );
        expect(workspace.pendingChangesCount, count);
        expect(workspace.tasks.single.scheduledTime, '12:00');
        await workspace.moveOccurrence(
          workspace
              .occurrences(DateTime(2027, 1, 2), DateTime(2027, 1, 2))
              .single,
          null,
        );
        expect(workspace.tasks.single.schedule, TaskSchedule.unscheduled);
        expect(workspace.tasks.single.scheduledTime, isNull);
        expect(workspace.tasks.single.reminderAt, isNull);
        await workspace.saveTask(task.copyWith(schedule: TaskSchedule.week));
        expect(workspace.tasks.single.scheduledTime, isNull);
        expect(workspace.tasks.single.reminderAt, isNull);
        expect(
          workspace.tasks.single.plannedDate,
          weekStart(DateTime(2027, 1, 2)),
        );
      } finally {
        await workspace.close();
        workspace.dispose();
      }
    },
  );

  test(
    'local note snapshots coalesce atomically with fresh operation IDs',
    () async {
      final database = PlanivroDatabase.memory();
      final workspace = await WorkspaceFactory.withDatabase(database);
      try {
        final note = PlanivroNote(title: 'Черновик');
        await workspace.saveNote(note);
        final first = await database
            .customSelect('SELECT operation_id FROM outbox')
            .getSingle();
        for (var i = 1; i <= 20; i++) {
          await workspace.saveNote(
            note.copyWith(
              deltaJson: jsonEncode([
                {'insert': 'Текст $i\n'},
              ]),
            ),
          );
        }
        expect(await database.pendingCount('local'), 1);
        final latest = await database
            .customSelect('SELECT operation_id, payload FROM outbox')
            .getSingle();
        expect(
          latest.read<String>('operation_id'),
          isNot(first.read<String>('operation_id')),
        );
        expect(latest.read<String>('payload'), contains('Текст 20'));
        await database.customStatement(
          '''CREATE TEMP TRIGGER reject_note_snapshot
        BEFORE INSERT ON outbox BEGIN SELECT RAISE(ABORT, 'snapshot failure'); END''',
        );
        await expectLater(
          workspace.saveNote(note.copyWith(title: 'Несохранённая версия')),
          throwsA(anything),
        );
        final afterFailure = await database
            .customSelect('SELECT operation_id, payload FROM outbox')
            .getSingle();
        expect(
          afterFailure.read<String>('operation_id'),
          latest.read<String>('operation_id'),
        );
        expect(
          afterFailure.read<String>('payload'),
          latest.read<String>('payload'),
        );
        expect(workspace.notes.single.title, 'Черновик');
        expect(workspace.notes.single.plainText, 'Текст 20\n');
      } finally {
        await workspace.close();
        workspace.dispose();
      }
    },
  );
}
