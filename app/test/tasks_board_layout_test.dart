import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';

import 'support/board_navigation_harness.dart';

void main() {
  testWidgets(
    'wide columns scroll across all seven days and keep day add above a long list',
    (tester) async {
      final errors = captureRenderErrors();
      tester.view.physicalSize = const Size(2000, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = (await tester.runAsync(
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(workspace.close);
      final monday = weekStart(DateTime.now());
      await tester.runAsync(() async {
        for (var index = 0; index < 25; index++) {
          await workspace.saveTask(
            PlanivroTask(
              title: 'Плотный день $index',
              schedule: TaskSchedule.day,
              plannedDate: monday,
            ),
          );
        }
      });
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await settle(tester);
      final first = find.byKey(ValueKey('board-${dateKey(monday)}'));
      final last = find.byKey(
        ValueKey('board-${dateKey(addCalendarDays(monday, 6))}'),
      );
      await tester.tap(find.text('К выходным'));
      await settle(tester);
      expect(last.hitTestable(), findsOneWidget);
      expect(tester.getSize(last).width, greaterThanOrEqualTo(300));
      expect(find.byTooltip('Прокрутить доску вправо'), findsOneWidget);
      await showBoardStart(tester);
      expect(first.hitTestable(), findsOneWidget);
      final add = find.byKey(ValueKey('add-${dateKey(monday)}'));
      final initialTop = tester.getTopLeft(add).dy;
      await tester.drag(find.text('Плотный день 0'), const Offset(0, -300));
      await settle(tester);
      expect(tester.getTopLeft(add).dy, initialTop);
      await tester.tap(add);
      await settle(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(tester.takeException(), isNull, reason: errors.join('\n'));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'user lists expose list and kanban with unscheduled tasks and wheel scrolling',
    (tester) async {
      final errors = captureRenderErrors();
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = (await tester.runAsync(
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(workspace.close);
      await tester.runAsync(() async {
        await workspace.saveList(name: 'Мой проект');
        await workspace.saveTask(
          PlanivroTask(
            title: 'Без выбранного дня',
            listId: workspace.lists.single.id,
          ),
        );
        await workspace.saveTask(
          PlanivroTask(
            title: 'Дальняя дата',
            listId: workspace.lists.single.id,
            schedule: TaskSchedule.day,
            plannedDate: addCalendarDays(DateTime.now(), 400),
          ),
        );
      });
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await settle(tester);
      await tester.tap(find.widgetWithText(ListTile, 'Мой проект'));
      await settle(tester);
      expect(find.text('Дальняя дата'), findsOneWidget);
      expect(find.byKey(const ValueKey('board-unscheduled')), findsNothing);
      await tester.tap(find.byTooltip('Канбан'));
      await settle(tester);
      await showBoardStart(tester);
      final unscheduled = find.byKey(const ValueKey('board-unscheduled'));
      expect(unscheduled, findsOneWidget);
      expect(find.text('Без выбранного дня'), findsOneWidget);
      final before = tester.getTopLeft(unscheduled).dx;
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: tester.getTopLeft(unscheduled) + const Offset(50, 20),
          scrollDelta: const Offset(0, 180),
        ),
      );
      await settle(tester);
      expect(tester.getTopLeft(unscheduled).dx, lessThan(before));
      await tester.tap(find.byTooltip('Список'));
      await settle(tester);
      expect(find.text('Дальняя дата'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: errors.join('\n'));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

List<String> captureRenderErrors() {
  final errors = <String>[];
  final original = FlutterError.onError!;
  FlutterError.onError = (details) {
    errors.add(details.toString());
    original(details);
  };
  addTearDown(() => FlutterError.onError = original);
  return errors;
}

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 80));
  });
  await tester.pumpAndSettle();
}
