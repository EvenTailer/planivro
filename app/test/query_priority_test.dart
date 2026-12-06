import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/notes/domain/note_query.dart';
import 'package:planivro/features/tasks/domain/task_query.dart';

TaskOccurrence occurrence(
  String title, {
  TaskPriority priority = TaskPriority.none,
  bool completed = false,
  String? listId,
  DateTime? date,
  TaskSchedule schedule = TaskSchedule.day,
  DateTime? updated,
}) {
  final task = PlanivroTask(
    id: title,
    title: title,
    priority: priority,
    completed: completed,
    listId: listId,
    plannedDate: date,
    schedule: schedule,
    updatedAt: updated ?? DateTime(2026),
  );
  return TaskOccurrence(
    task: task,
    date: date,
    completed: completed,
    key: task.id,
  );
}

void main() {
  test('task and draft priorities round trip while legacy payloads default to none', () {
    final task = PlanivroTask(title: 'Важно', priority: TaskPriority.high);
    expect(PlanivroTask.fromJson(task.toJson()).priority, TaskPriority.high);
    expect(task.copyWith(title: 'Новое').priority, TaskPriority.high);
    final legacy = task.toJson()..remove('priority');
    expect(PlanivroTask.fromJson(legacy).priority, TaskPriority.none);
    const draft = TaskDraft(
      title: 'Мысль',
      priority: TaskPriority.medium,
      noteId: 'note',
    );
    expect(TaskDraft.fromJson(draft.toJson()).priority, TaskPriority.medium);
    expect(TaskDraft.fromJson(draft.toJson()).noteId, 'note');
    expect(draft.copyWith(title: 'Другая').priority, TaskPriority.medium);
    expect(draft.toTask().priority, TaskPriority.medium);
    expect(draft.toTask().noteId, 'note');
    expect(draft.afterSubmission().noteId, isNull);
    expect(draft.afterSubmission().priority, TaskPriority.none);
    final oldDraft = draft.toJson()
      ..remove('priority')
      ..remove('noteId');
    expect(TaskDraft.fromJson(oldDraft).priority, TaskPriority.none);
    expect(TaskDraft.fromJson(oldDraft).noteId, isNull);
  });

  test('task filters compose status priority list schedule dates and independent search', () {
    final monday = DateTime(2026, 12, 7);
    final active = occurrence(
      'Написать сценарий',
      priority: TaskPriority.high,
      listId: 'work',
      date: monday,
    );
    final done = occurrence(
      'Написать черновик',
      priority: TaskPriority.high,
      completed: true,
      listId: 'work',
      date: monday,
    );
    final withoutList = occurrence(
      'Написать идею',
      priority: TaskPriority.low,
      date: monday,
    );
    final weekly = occurrence(
      'Сценарий на неделю',
      priority: TaskPriority.high,
      listId: 'work',
      date: monday,
      schedule: TaskSchedule.week,
    );
    final source = [done, withoutList, weekly, active];
    final query = TaskQuery(
      status: TaskStatusFilter.active,
      priority: TaskPriority.high,
      listId: 'work',
      schedule: TaskSchedule.day,
      from: monday,
      until: monday,
    );
    expect(query.apply(source, search: ' НАПИСАТЬ ').map((item) => item.key), [
      active.key,
    ]);
    expect(
      query
          .copyWith(status: TaskStatusFilter.completed)
          .apply(source)
          .single
          .key,
      done.key,
    );
    expect(
      query.copyWith(status: TaskStatusFilter.all).apply(source),
      hasLength(2),
    );
    expect(
      const TaskQuery(withoutList: true).apply(source).single.key,
      withoutList.key,
    );
    expect(
      TaskQuery(
        schedule: TaskSchedule.week,
        from: addCalendarDays(monday, 4),
        until: addCalendarDays(monday, 4),
      ).apply(source).single.key,
      weekly.key,
    );
    expect(query.apply(source, search: 'нет совпадений'), isEmpty);
    expect(
      source.first,
      done,
      reason: 'queries must not reorder caller-owned data',
    );
  });

  test(
    'task sorting changes order in a stable way and keeps undated tasks last',
    () {
      final source = [
        occurrence(
          'Beta',
          priority: TaskPriority.high,
          date: DateTime(2026, 12, 9),
          updated: DateTime(2026, 12, 10),
        ),
        occurrence(
          'Alpha',
          priority: TaskPriority.low,
          date: DateTime(2026, 12, 8),
          updated: DateTime(2026, 12, 11),
        ),
        occurrence('Gamma', schedule: TaskSchedule.unscheduled),
      ];
      List<String> titles(TaskSort sort) =>
          TaskQuery(sort: sort)
              .apply(source)
              .map((item) => item.task.title)
              .toList();
      expect(titles(TaskSort.title), ['Alpha', 'Beta', 'Gamma']);
      expect(titles(TaskSort.date), ['Alpha', 'Beta', 'Gamma']);
      expect(titles(TaskSort.priority), ['Beta', 'Alpha', 'Gamma']);
      expect(titles(TaskSort.updated), ['Alpha', 'Beta', 'Gamma']);
      expect(
        () => TaskQuery(
          from: DateTime(2026, 2),
          until: DateTime(2026),
        ).apply(source),
        throwsArgumentError,
      );
    },
  );

  test('note queries filter content search and inclusive updated dates with real sorting', () {
    final notes = [
      PlanivroNote(
        id: 'a',
        title: 'Zulu',
        plainText: 'Сценарий',
        updatedAt: DateTime(2026, 12, 8, 23),
      ),
      PlanivroNote(
        id: 'b',
        title: 'Alpha',
        plainText: '',
        updatedAt: DateTime(2026, 12, 9),
      ),
      PlanivroNote(
        id: 'c',
        title: 'Beta',
        plainText: 'Сценарий и идея',
        updatedAt: DateTime(2026, 12, 8, 10),
      ),
    ];
    expect(
      const NoteQuery(sort: NoteSort.title).apply(notes).map((note) => note.id),
      ['b', 'c', 'a'],
    );
    expect(const NoteQuery().apply(notes).map((note) => note.id), [
      'b',
      'a',
      'c',
    ]);
    expect(
      NoteQuery(
        content: NoteContentFilter.nonempty,
        updatedFrom: DateTime(2026, 12, 8),
        updatedUntil: DateTime(2026, 12, 8),
      ).apply(notes, search: 'ИДЕЯ').single.id,
      'c',
    );
    expect(
      const NoteQuery(content: NoteContentFilter.empty).apply(notes).single.id,
      'b',
    );
    expect(
      () => NoteQuery(
        updatedFrom: DateTime(2026, 2),
        updatedUntil: DateTime(2026),
      ).apply(notes),
      throwsArgumentError,
    );
  });

  test('priority persists through storage cascades and deleting a note clears draft link atomically', () async {
    final database = PlanivroDatabase.memory();
    final workspace = await WorkspaceFactory.withDatabase(database);
    addTearDown(workspace.close);
    final note = PlanivroNote(title: 'Идея');
    await workspace.saveNote(note);
    await workspace.saveList(name: 'Работа');
    final list = workspace.lists.single;
    final task = PlanivroTask(
      title: 'Важно',
      priority: TaskPriority.high,
      listId: list.id,
      noteId: note.id,
    );
    await workspace.saveTask(task);
    final draft = TaskDraft(
      title: 'Не потерять',
      priority: TaskPriority.medium,
      noteId: note.id,
    );
    await workspace.saveTaskDraft(draft);
    await database.customStatement(
      '''CREATE TEMP TRIGGER reject_draft_unlink BEFORE UPDATE ON task_drafts
      BEGIN SELECT RAISE(ABORT, 'draft unlink failure'); END''',
    );
    await expectLater(workspace.deleteNote(note.id), throwsA(anything));
    expect(workspace.notes.single.id, note.id);
    expect(workspace.taskDraft!.noteId, note.id);
    expect(workspace.tasks.single.noteId, note.id);
    await database.customStatement('DROP TRIGGER reject_draft_unlink');
    await workspace.deleteNote(note.id);
    await workspace.deleteList(list.id);
    expect(workspace.taskDraft!.noteId, isNull);
    expect(workspace.taskDraft!.priority, TaskPriority.medium);
    expect(workspace.tasks.single.priority, TaskPriority.high);
    expect(workspace.tasks.single.listId, isNull);
    final persisted = (await database.readEntities('task', 'local')).single;
    expect(PlanivroTask.fromJson(persisted).priority, TaskPriority.high);
    final savedDraft = jsonDecode(
      (await database
              .customSelect('SELECT payload FROM task_drafts')
              .getSingle())
          .read<String>('payload'),
    );
    expect(savedDraft['noteId'], isNull);
  });
}
