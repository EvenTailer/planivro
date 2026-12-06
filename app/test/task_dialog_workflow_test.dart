import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter_localizations/flutter_localizations.dart'
    as localization;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/tasks/presentation/task_dialog.dart';

import 'support/workspace_harness.dart';

Widget dialogHost(WorkspaceController workspace, {PlanivroTask? task}) =>
    MaterialApp(
      locale: const Locale('ru'),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        localization.GlobalWidgetsLocalizations.delegate,
        cupertino.GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        body: Builder(
          builder: (context) => FilledButton(
            onPressed: () => showTaskDialog(context, workspace, task: task),
            child: const Text('Открыть'),
          ),
        ),
      ),
    );

void main() {
  testWidgets(
    'modal restores and submits the durable draft with its priority',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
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
        () => workspace.saveTaskDraft(
          TaskDraft(
            title: 'Сценарий на неделю',
            priority: TaskPriority.high,
            schedule: TaskSchedule.week,
            plannedDate: DateTime(2035, 6, 13),
          ),
        ),
      );
      await tester.pumpWidget(dialogHost(workspace));
      await tester.tap(find.text('Открыть'));
      await tester.pumpAndSettle();
      final title = find.byType(TextFormField).first;
      expect(
        tester.widget<TextFormField>(title).controller!.text,
        'Сценарий на неделю',
      );
      expect(
        tester
            .widget<PopupMenuButton<TaskPriority>>(
              find.byKey(const ValueKey('task-priority-picker')),
            )
            .initialValue,
        TaskPriority.high,
      );
      await tester.tap(find.byKey(const ValueKey('task-priority-picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Низкий').last);
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => tester.enterText(title, 'Уточнённый сценарий'),
      );
      await tester.runAsync(() => tester.tap(find.text('Отмена')));
      await waitForWorkspaceUI(
        tester,
        () => find.byType(AlertDialog).evaluate().isEmpty,
        description: 'draft persisted before modal closes',
      );
      expect(workspace.taskDraft!.title, 'Уточнённый сценарий');
      expect(workspace.taskDraft!.priority, TaskPriority.low);
      expect(workspace.tasks, isEmpty);

      await tester.tap(find.text('Открыть'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).first)
            .controller!
            .text,
        'Уточнённый сценарий',
      );
      await tester.runAsync(
        () => tester.tap(find.widgetWithText(FilledButton, 'Добавить задачу')),
      );
      await waitForWorkspaceUI(
        tester,
        () => find.byType(AlertDialog).evaluate().isEmpty,
        description: 'draft committed as a task',
      );
      expect(workspace.tasks.single.title, 'Уточнённый сценарий');
      expect(workspace.tasks.single.priority, TaskPriority.low);
      expect(workspace.tasks.single.schedule, TaskSchedule.week);
      expect(
        workspace.tasks.single.plannedDate,
        weekStart(DateTime(2035, 6, 13)),
      );
      expect(workspace.taskDraft!.title, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('editing a task preserves a separate unfinished task draft', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1000);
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
    final pending = TaskDraft(
      title: 'Другой несохранённый замысел',
      priority: TaskPriority.high,
    );
    final task = PlanivroTask(title: 'Существующая задача');
    await tester.runAsync(() async {
      await workspace.saveTaskDraft(pending);
      await workspace.saveTask(task);
    });
    await tester.pumpWidget(dialogHost(workspace, task: task));
    await tester.tap(find.text('Открыть'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).first,
      'Изменённая задача',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('task-priority-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Средний').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Сохранить'));
    await waitForWorkspaceUI(
      tester,
      () => find.byType(AlertDialog).evaluate().isEmpty,
      description: 'edited task saved',
    );
    expect(workspace.tasks.single.id, task.id);
    expect(workspace.tasks.single.title, 'Изменённая задача');
    expect(workspace.tasks.single.priority, TaskPriority.medium);
    expect(workspace.taskDraft!.toJson(), pending.toJson());
    expect(tester.takeException(), isNull);
  });
}
