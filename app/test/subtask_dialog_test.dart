import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/tasks/presentation/task_dialog.dart';
import 'package:planivro/features/tasks/domain/recurrence.dart';

import 'support/workspace_database.dart';
import 'support/workspace_harness.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ru'));
  testWidgets(
    'day creation retains draft details and starts on selected weekday',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = (await tester.runAsync(
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await pumpWorkspaceOperation(tester, workspace.close);
      });
      final selected = DateTime(2026, 12, 9);
      await pumpWorkspaceOperation(
        tester,
        () => workspace.saveTaskDraft(
          TaskDraft(
            title: 'Продолжить черновик',
            schedule: TaskSchedule.day,
            plannedDate: DateTime(2026, 12, 7),
            scheduledTime: '14:30',
            priority: TaskPriority.high,
            subtasks: [TaskSubtask(id: 'preserved', title: 'Сохранённый шаг')],
            recurrence: RecurrenceRule(
              frequency: RepeatFrequency.weekly,
              weekdays: {1},
              until: DateTime(2026, 12, 7),
            ),
          ),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => FilledButton(
                onPressed: () => showTaskDialog(
                  context,
                  workspace,
                  date: selected,
                  fixedDay: true,
                ),
                child: const Text('На среду'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('На среду'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Повторять до 9'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Добавить задачу'));
      await waitForWorkspaceUI(
        tester,
        () =>
            workspace.tasks.length == 1 &&
            find.byType(AlertDialog).evaluate().isEmpty,
        description: 'fixed-day draft committed',
      );
      final task = workspace.tasks.single;
      expect(task.title, 'Продолжить черновик');
      expect(task.scheduledTime, '14:30');
      expect(task.priority, TaskPriority.high);
      expect(task.subtasks.single.id, 'preserved');
      expect(task.recurrence.weekdays, {1, 3});
      expect(task.recurrence.until, selected);
      expect(task.plannedDate, selected);
      expect(
        expandOccurrences([task], {}, selected, selected).single.date,
        selected,
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'card entry focuses a new subtask and saves checklist edits with recurrence unchanged',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = (await tester.runAsync(
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await pumpWorkspaceOperation(tester, workspace.close);
      });
      await tester.runAsync(
        () => workspace.saveTask(
          PlanivroTask(
            title: 'Повторяющийся план',
            schedule: TaskSchedule.day,
            plannedDate: DateTime(2026, 12, 7),
            recurrence: const RecurrenceRule(
              frequency: RepeatFrequency.weekly,
              weekdays: {1, 3},
            ),
            subtasks: [TaskSubtask(id: 'old-step', title: 'Старый шаг')],
          ),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => FilledButton(
                onPressed: () => showTaskDialog(
                  context,
                  workspace,
                  task: workspace.tasks.single,
                  focusSubtask: true,
                ),
                child: const Text('Добавить шаг на карточке'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Добавить шаг на карточке'));
      await tester.pumpAndSettle();
      final newField = find.byWidgetPredicate(
        (widget) =>
            widget is TextFormField &&
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith(
              'subtask-title-',
            ) &&
            widget.key != const ValueKey('subtask-title-old-step'),
      );
      expect(newField, findsOneWidget);
      final editable = tester.widget<EditableText>(
        find.descendant(of: newField, matching: find.byType(EditableText)),
      );
      expect(editable.focusNode.hasFocus, isTrue);
      await tester.enterText(newField, 'Новый сохраняемый шаг');
      await tester.pump();
      final oldRow = find.byKey(const ValueKey('subtask-row-old-step'));
      await tester.ensureVisible(oldRow);
      await tester.tap(
        find.descendant(
          of: oldRow,
          matching: find.byTooltip('Удалить подзадачу'),
        ),
      );
      await tester.pump();
      expect(
        tester.widget<TextFormField>(newField).initialValue,
        'Новый сохраняемый шаг',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Сохранить'));
      await waitForWorkspaceUI(
        tester,
        () => find.byType(AlertDialog).evaluate().isEmpty,
        description: 'recurring checklist template saved',
      );
      expect(
        workspace.tasks.single.subtasks.single.title,
        'Новый сохраняемый шаг',
      );
      expect(workspace.tasks.single.subtasks.single.completed, isFalse);
      expect(workspace.tasks.single.recurrence.weekdays, {1, 3});
      expect(
        workspace.tasks.single.recurrence.frequency,
        RepeatFrequency.weekly,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'subtask draft survives close and failed submission without losing input',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = (await tester.runAsync(
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await pumpWorkspaceOperation(tester, workspace.close);
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => FilledButton(
                onPressed: () => showTaskDialog(context, workspace),
                child: const Text('Открыть задачу'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Открыть задачу'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('task-dialog-title')),
        'Задача с шагом',
      );
      await tester.ensureVisible(find.byKey(const ValueKey('add-subtask')));
      await tester.tap(find.byKey(const ValueKey('add-subtask')));
      await settleWorkspace(tester, workspace);
      final id = workspace.taskDraft!.subtasks.single.id;
      final subtaskField = find.byKey(ValueKey('subtask-title-$id'));
      await tester.enterText(subtaskField, 'Не потерять подзадачу');
      await settleWorkspace(tester, workspace);
      await tester.tap(find.byTooltip('Закрыть'));
      await waitForWorkspaceUI(
        tester,
        () => find.byType(AlertDialog).evaluate().isEmpty,
        description: 'draft checklist flushed before close',
      );
      await tester.tap(find.text('Открыть задачу'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextFormField>(subtaskField).initialValue,
        'Не потерять подзадачу',
      );
      await pumpWorkspaceOperation(
        tester,
        () => databaseOf(workspace).customStatement(
          '''CREATE TEMP TRIGGER fail_subtask_dialog
      BEFORE INSERT ON outbox BEGIN SELECT RAISE(ABORT, 'injected-write-error'); END''',
        ),
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Добавить задачу'));
      await waitForWorkspaceUI(
        tester,
        () => find
            .text('Не удалось сохранить изменения. Повторите попытку.')
            .evaluate()
            .isNotEmpty,
        description: 'failed checklist submit retains editor',
      );
      expect(workspace.tasks, isEmpty);
      expect(
        workspace.taskDraft!.subtasks.single.title,
        'Не потерять подзадачу',
      );
      expect(find.byType(AlertDialog), findsOneWidget);
      await pumpWorkspaceOperation(
        tester,
        () =>
            databaseOf(workspace)
                .customStatement('DROP TRIGGER fail_subtask_dialog'),
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Добавить задачу'));
      await waitForWorkspaceUI(
        tester,
        () =>
            workspace.tasks.length == 1 &&
            find.byType(AlertDialog).evaluate().isEmpty,
        description: 'checklist retry commits once',
      );
      expect(workspace.tasks.single.subtasks.single.id, id);
      expect(workspace.taskDraft!.subtasks, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
}
