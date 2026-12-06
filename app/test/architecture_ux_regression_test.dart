import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/app/workspace_sidebar.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';

import 'support/task_modal_harness.dart';
import 'support/workspace_harness.dart';
import 'support/calendar_harness.dart';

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
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await pumpWorkspaceOperation(tester, workspace.close);
      });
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
      await openTaskModal(tester);
      final input = taskModalTitle;
      expect(tester.widget<TextFormField>(input).controller!.text, isEmpty);
      await closeTaskModal(tester, workspace);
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
      await openTaskModal(tester);
      await enterTaskModalTitle(
        tester,
        workspace,
        'Текст после выбора параметров',
      );
      await closeTaskModal(tester, workspace);
      debugPrint('Round3: entered draft title');
      await tester.pumpAndSettle();
      await tester.runAsync(workspace.flushPendingWrites);
      debugPrint('Round3: title persisted');
      for (final section in [('Заметки', 'notes'), ('Сегодня', 'today')]) {
        await navigateSection(tester, section.$1, section.$2);
      }
      await openTaskModal(tester);
      expect(
        tester.widget<TextFormField>(input).controller!.text,
        'Текст после выбора параметров',
      );
      await closeTaskModal(tester, workspace);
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
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await pumpWorkspaceOperation(tester, workspace.close);
      });
      await tester.runAsync(
        () => workspace.saveTaskDraft(const TaskDraft(userEdited: false)),
      );
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => tester.tap(find.widgetWithText(ListTile, 'Сегодня')),
      );
      await tester.pumpAndSettle();
      await openTaskModal(tester);
      await enterTaskModalTitle(tester, workspace, 'Действительно сегодня');
      await submitTaskModal(tester, workspace, 1);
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
      () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
    ))!;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpWorkspaceOperation(tester, workspace.close);
    });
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
    await tester.tap(find.byTooltip('Выбрать неделю'));
    await tester.pumpAndSettle();
    final dateInput = await calendarDateInput(tester);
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
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await pumpWorkspaceOperation(tester, workspace.close);
      });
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
      await openTaskModal(tester);
      await enterTaskModalTitle(tester, workspace, 'Новая карточка21');
      await submitTaskModal(tester, workspace, 21);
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
}
