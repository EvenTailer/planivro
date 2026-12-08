import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/tasks/presentation/week_board.dart';

import 'support/task_modal_harness.dart';
import 'support/workspace_harness.dart';
import 'support/board_navigation_harness.dart';

void main() {
  testWidgets('filtering a scrolled weekly list reveals the matching day', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final workspace = (await tester.runAsync(
      () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
    ))!;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(workspace.close);
    });
    final monday = weekStart(DateTime.now());
    await tester.runAsync(() async {
      await workspace.saveTask(
        PlanivroTask(
          title: 'Monday priority match',
          schedule: TaskSchedule.day,
          plannedDate: monday,
          priority: TaskPriority.high,
        ),
      );
      for (var index = 0; index < 20; index++) {
        await workspace.saveTask(
          PlanivroTask(
            title: 'Sunday task $index',
            schedule: TaskSchedule.day,
            plannedDate: addCalendarDays(monday, 6),
            priority: TaskPriority.low,
          ),
        );
      }
    });
    await tester.pumpWidget(PlanivroApp(controller: workspace));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Список'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Sunday task 19'),
      600,
      scrollable: find.byType(Scrollable).last,
      maxScrolls: 40,
    );
    await tester.tap(find.byKey(const ValueKey('task-filters')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Высокий').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Применить'));
    await tester.pumpAndSettle();
    expect(find.text('Monday priority match').hitTestable(), findsOneWidget);
    expect(find.text('воскресенье'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'the twenty-first weekly task appears immediately in weekly list view',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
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
      final monday = weekStart(DateTime.now());
      await tester.runAsync(() async {
        for (var index = 0; index < 20; index++) {
          await workspace.saveTask(
            PlanivroTask(
              title: 'Архивная задача ${index.toString().padLeft(2, '0')}',
              schedule: TaskSchedule.week,
              plannedDate: monday,
            ),
          );
        }
      });
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Список'));
      await tester.pumpAndSettle();
      await openTaskModal(tester);
      await tester.tap(find.widgetWithText(ChoiceChip, 'На неделю'));
      await settleWorkspace(tester, workspace);
      await enterTaskModalTitle(tester, workspace, 'Я новая недельная задача');
      await submitTaskModal(tester, workspace, 21);
      expect(
        workspace.tasks
            .singleWhere((task) => task.title == 'Я новая недельная задача')
            .schedule,
        TaskSchedule.week,
      );
      expect(
        find.text('Я новая недельная задача').hitTestable(),
        findsOneWidget,
        reason: 'A committed weekly task must be visible without scrolling past twenty older tasks.',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'phone gives the board space and keeps weekly and day add distinct',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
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
      final monday = weekStart(DateTime.now());
      await tester.runAsync(
        () => workspace.saveTask(
          PlanivroTask(
            title: 'План без дня',
            schedule: TaskSchedule.week,
            plannedDate: monday,
          ),
        ),
      );
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Канбан'));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(WeekBoard)).height, greaterThan(350));
      expect(find.text('План без дня').hitTestable(), findsNothing);
      await tester.tap(find.byKey(const ValueKey('show-weekly-tasks')));
      await tester.pumpAndSettle();
      expect(find.text('План без дня').hitTestable(), findsOneWidget);
      await openTaskModal(tester);
      await tester.tap(find.widgetWithText(ChoiceChip, 'На неделю'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'На неделю'))
            .selected,
        isTrue,
      );
      await closeTaskModal(tester, workspace);
      await tester.tap(find.byTooltip('Канбан'));
      await tester.pumpAndSettle();
      await showBoardStart(tester);
      final addMonday = find.byKey(ValueKey('add-${dateKey(monday)}'));
      await tester.ensureVisible(addMonday);
      await openTaskModal(tester, trigger: addMonday);
      expect(find.widgetWithText(ChoiceChip, 'На дату'), findsNothing);
      expect(find.widgetWithText(ChoiceChip, 'На неделю'), findsNothing);
      expect(find.textContaining('Когда сделать'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('dragging between days persists the selected date', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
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
    final monday = weekStart(DateTime.now());
    await tester.runAsync(
      () => workspace.saveTask(
        PlanivroTask(
          title: 'Перераспределить',
          schedule: TaskSchedule.day,
          plannedDate: monday,
        ),
      ),
    );
    await tester.pumpWidget(PlanivroApp(controller: workspace));
    await tester.pumpAndSettle();
    await showBoardStart(tester);
    Future<void> moveTo(Finder destination, {required bool mouse}) async {
      final gesture = await tester.startGesture(
        tester.getCenter(
          mouse
              ? find.byKey(const ValueKey('task-drag-handle'))
              : find.text('Перераспределить'),
        ),
        kind: mouse ? PointerDeviceKind.mouse : PointerDeviceKind.touch,
      );
      if (mouse) {
        await gesture.moveBy(const Offset(16, 0));
      } else {
        await tester.pump(const Duration(milliseconds: 300));
      }
      await gesture.moveTo(tester.getCenter(destination));
      await tester.pump(const Duration(milliseconds: 200));
      await gesture.up();
      await settleWorkspace(tester, workspace);
    }

    await moveTo(
      find.byKey(ValueKey('board-${dateKey(addCalendarDays(monday, 1))}')),
      mouse: true,
    );
    expect(workspace.tasks.single.schedule, TaskSchedule.day);
    expect(workspace.tasks.single.plannedDate, addCalendarDays(monday, 1));
    await moveTo(
      find.byKey(ValueKey('board-${dateKey(monday)}')),
      mouse: false,
    );
    expect(workspace.tasks.single.schedule, TaskSchedule.day);
    expect(workspace.tasks.single.plannedDate, monday);
    expect(tester.takeException(), isNull);
  });
}
