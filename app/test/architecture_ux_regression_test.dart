import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as path;
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/app/workspace_sidebar.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/core/database/workspace_controller.dart';
import 'package:planivro/features/tasks/data/task_draft_repository.dart';

Future<void> enterPersistedDraft(
  WidgetTester tester,
  Finder field,
  String text,
  WorkspaceController workspace,
) async {
  await tester.showKeyboard(field);
  await tester.pump();
  await tester.runAsync(() async {
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      ),
    );
    await workspace.flushPendingWrites();
  });
  await tester.pumpAndSettle();
}

Future<void> navigateSection(
  WidgetTester tester,
  String label,
  String id,
) async {
  await tester.tap(find.widgetWithText(ListTile, label));
  for (var attempt = 0; attempt < 200; attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump();
    if (tester
            .widget<WorkspaceSidebar>(find.byType(WorkspaceSidebar))
            .section ==
        id) {
      await tester.pumpAndSettle();
      return;
    }
  }
  fail('Navigation to $label did not complete after the storage/notes flush');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'parameter-only draft and later text survive Notes and changed section defaults',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = (await tester.runAsync(
        () => WorkspaceController.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() => tester.runAsync(workspace.close));
      late TaskDraft draft;
      await tester.runAsync(() async {
        await workspace.saveList(name: 'Будущие сценарии');
        draft = TaskDraft(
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
        await workspace.saveTaskDraft(draft);
      });
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await tester.pumpAndSettle();
      debugPrint('Round3: parameter draft mounted');
      final input = find.byKey(const ValueKey('quick-task-title'));
      expect(tester.widget<TextField>(input).controller!.text, isEmpty);
      expect(
        workspace.taskDraft!.toJson(),
        draft.toJson(),
        reason: 'No title does not mean untouched parameters',
      );
      for (final section in [
        ('Заметки', 'notes'),
        ('Сегодня', 'today'),
        ('Заметки', 'notes'),
        ('Неделя', 'week'),
      ]) {
        debugPrint('Round3: navigating $section with parameter-only draft');
        await navigateSection(tester, section.$1, section.$2);
        expect(
          workspace.taskDraft!.toJson(),
          draft.toJson(),
          reason:
              '$section must not replace an explicit draft with its defaults',
        );
      }
      await enterPersistedDraft(
        tester,
        input,
        'Текст после выбора параметров',
        workspace,
      );
      debugPrint('Round3: entered draft title');
      await tester.pumpAndSettle();
      await tester.runAsync(workspace.flushPendingWrites);
      debugPrint('Round3: title persisted');
      for (final section in [('Заметки', 'notes'), ('Сегодня', 'today')]) {
        await navigateSection(tester, section.$1, section.$2);
      }
      expect(
        tester.widget<TextField>(input).controller!.text,
        'Текст после выбора параметров',
      );
      expect(workspace.taskDraft!.plannedDate, draft.plannedDate);
      expect(workspace.taskDraft!.scheduledTime, draft.scheduledTime);
      expect(
        workspace.taskDraft!.recurrence.toJson(),
        draft.recurrence.toJson(),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'untouched empty draft from an earlier section does not defeat Today defaults',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = (await tester.runAsync(
        () => WorkspaceController.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() => tester.runAsync(workspace.close));
      await tester.runAsync(
        () => workspace.saveTaskDraft(const TaskDraft(userEdited: false)),
      );
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => tester.tap(find.widgetWithText(ListTile, 'Сегодня')),
      );
      await tester.pumpAndSettle();
      await enterPersistedDraft(
        tester,
        find.byKey(const ValueKey('quick-task-title')),
        'Действительно сегодня',
        workspace,
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('Добавить задачу из строки'));
        await workspace.flushPendingWrites();
      });
      await tester.pumpAndSettle();
      expect(workspace.tasks.single.schedule, TaskSchedule.day);
      expect(workspace.tasks.single.plannedDate, dateOnly(DateTime.now()));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('week picker jumps directly to a 2035 task', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final workspace = (await tester.runAsync(
      () => WorkspaceController.withDatabase(PlanivroDatabase.memory()),
    ))!;
    addTearDown(() => tester.runAsync(workspace.close));
    final selectedDate = weekStart(DateTime(2035, 6, 11));
    await tester.runAsync(
      () => workspace.saveTask(
        PlanivroTask(
          title: 'Далёкая задача2035',
          schedule: TaskSchedule.day,
          plannedDate: selectedDate,
        ),
      ),
    );
    await tester.pumpWidget(PlanivroApp(controller: workspace));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Выбрать неделю'));
    await tester.pumpAndSettle();
    final dialog = find.byType(DatePickerDialog);
    expect(dialog, findsOneWidget);
    final dateInput = find.descendant(
      of: dialog,
      matching: find.byType(TextFormField),
    );
    expect(dateInput, findsOneWidget);
    await tester.enterText(dateInput, '11.06.2035');
    await tester.tap(find.text('Показать неделю'));
    await tester.pumpAndSettle();
    expect(find.text('Далёкая задача2035').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'submitting into a distant day with twenty tasks reveals the new card',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = (await tester.runAsync(
        () => WorkspaceController.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() => tester.runAsync(workspace.close));
      final destination = addCalendarDays(weekStart(DateTime(2035, 6, 11)), 6);
      await tester.runAsync(() async {
        for (var i = 0; i < 20; i++) {
          await workspace.saveTask(
            PlanivroTask(
              title: 'Старая карточка$i',
              schedule: TaskSchedule.day,
              plannedDate: destination,
            ),
          );
        }
        await workspace.saveTaskDraft(
          TaskDraft(schedule: TaskSchedule.day, plannedDate: destination),
        );
      });
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await tester.pumpAndSettle();
      await enterPersistedDraft(
        tester,
        find.byKey(const ValueKey('quick-task-title')),
        'Новая карточка21',
        workspace,
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('Добавить задачу из строки'));
        await workspace.flushPendingWrites();
      });
      await tester.pumpAndSettle();
      expect(workspace.tasks, hasLength(21));
      final created = workspace.tasks.singleWhere(
        (task) => task.title == 'Новая карточка21',
      );
      expect(created.plannedDate, destination);
      expect(
        find.byKey(ValueKey('task-card-${created.id}')).hitTestable(),
        findsOneWidget,
        reason: 'Success must reveal the distant destination and the new card without scrolling past twenty older cards',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test('complete draft survives reopening a real SQLite file without content outbox', () async {
    final directory = await Directory.systemTemp.createTemp('planivro-round3-');
    final databasePath = path.join(directory.path, 'draft.sqlite');
    var workspace = await WorkspaceController.open(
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
      workspace = await WorkspaceController.open(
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
    final workspace = await WorkspaceController.withDatabase(
      PlanivroDatabase.memory(),
    );
    addTearDown(workspace.close);
    const draft = TaskDraft(title: 'Транзакционная задача');
    await workspace.saveTaskDraft(draft);
    await workspace.database.customStatement('''CREATE TEMP TRIGGER reject_clear
      BEFORE UPDATE ON task_drafts WHEN json_extract(NEW.payload, '\$.title') = ''
      BEGIN SELECT RAISE(ABORT, 'draft-clear-failure'); END''');
    await expectLater(workspace.submitTaskDraft(draft), throwsA(anything));
    expect(await workspace.database.readEntities('task', 'local'), isEmpty);
    expect(await workspace.database.pendingCount('local'), 0);
    expect(
      (await workspace.database.readTaskDraft('local'))!['title'],
      draft.title,
    );
    expect(workspace.taskDraft!.title, draft.title);
    await workspace.database.customStatement('DROP TRIGGER reject_clear');
    await workspace.submitTaskDraft(draft);
    expect(workspace.tasks, hasLength(1));
    expect(workspace.pendingChangesCount, 1);
    expect(
      (await workspace.database.readTaskDraft('local'))!['title'],
      isEmpty,
    );
  });

  test(
    'outbox failure preserves the complete draft for a single successful retry',
    () async {
      final workspace = await WorkspaceController.withDatabase(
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
      await workspace.database.customStatement(
        '''CREATE TEMP TRIGGER reject_task
      BEFORE INSERT ON outbox BEGIN SELECT RAISE(ABORT, 'outbox-failure'); END''',
      );
      await expectLater(workspace.submitTaskDraft(draft), throwsA(anything));
      expect(workspace.taskDraft!.toJson(), draft.toJson());
      expect(await workspace.database.readTaskDraft('local'), draft.toJson());
      expect(workspace.tasks, isEmpty);
      await workspace.database.customStatement('DROP TRIGGER reject_task');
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
      final workspace = await WorkspaceController.withDatabase(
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
        (await workspace.database.readTaskDraft('local'))!['title'],
        newDraft.title,
      );
    },
  );

  test(
    'list deletion and its draft reassignment roll back as one operation',
    () async {
      final workspace = await WorkspaceController.withDatabase(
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
      await workspace.database.customStatement(
        '''CREATE TEMP TRIGGER reject_reassignment
      BEFORE UPDATE ON task_drafts BEGIN SELECT RAISE(ABORT, 'draft-write-failure'); END''',
      );
      await expectLater(workspace.deleteList(listId), throwsA(anything));
      expect(
        await workspace.database.readEntities('list', 'local'),
        hasLength(1),
      );
      expect(
        (await workspace.database.readEntities(
          'task',
          'local',
        )).single['listId'],
        listId,
      );
      expect(await workspace.database.pendingCount('local'), countBefore);
      expect(workspace.taskDraft!.listId, listId);
      await workspace.database.customStatement(
        'DROP TRIGGER reject_reassignment',
      );
      await workspace.deleteList(listId);
      expect(workspace.lists, isEmpty);
      expect(workspace.tasks.single.listId, isNull);
      expect(workspace.taskDraft!.listId, isNull);
    },
  );

  test('a failed draft write is visibly dirty and can be flushed without losing latest text', () async {
    final workspace = await WorkspaceController.withDatabase(
      PlanivroDatabase.memory(),
    );
    addTearDown(workspace.close);
    await workspace.saveTaskDraft(const TaskDraft(title: 'Старое'));
    await workspace.database.customStatement(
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
      (await workspace.database.readTaskDraft('local'))!['title'],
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
    await workspace.database.customStatement('DROP TRIGGER reject_draft');
    await workspace.flushPendingWrites();
    expect(workspace.taskDraftDirty, isFalse);
    expect(workspace.taskDraftError, isNull);
    expect(
      (await workspace.database.readTaskDraft('local'))!['title'],
      'Новое несохранённое',
    );
  });
}
