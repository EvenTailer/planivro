import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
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
  testWidgets('reordering by the card header works in both board layouts', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final workspace = (await tester.runAsync(
      () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
    ))!;
    addTearDown(workspace.dispose);
    final monday = weekStart(DateTime.now());
    await tester.runAsync(() async {
      for (final title in ['Альфа', 'Бета', 'Гамма']) {
        await workspace.saveTask(
          PlanivroTask(
            title: title,
            schedule: TaskSchedule.day,
            plannedDate: monday,
          ),
        );
      }
    });
    Finder card(String title, String prefix) {
      final id = workspace.tasks
          .singleWhere((value) => value.title == title)
          .id;
      return find.byKey(ValueKey('$prefix-$id'));
    }

    Future<void> drop(
      String title,
      String anchor, {
      required bool after,
      required PointerDeviceKind kind,
    }) async {
      final origin = tester.getCenter(card(title, 'task-status'));
      final target = tester.getRect(card(anchor, 'task-card'));
      final gesture = await tester.startGesture(origin, kind: kind);
      if (kind == PointerDeviceKind.touch) {
        await tester.pump(const Duration(milliseconds: 1100));
      }
      await gesture.moveBy(Offset(0, after ? 24 : -24));
      await gesture.moveTo(
        Offset(target.center.dx, after ? target.bottom + 2 : target.top + 6),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('task-insertion-line')), findsOneWidget);
      await gesture.up();
      await settleWorkspace(tester, workspace);
    }

    await tester.pumpWidget(PlanivroApp(controller: workspace));
    await settleWorkspace(tester, workspace);
    await showBoardStart(tester);
    await drop('Гамма', 'Альфа', after: false, kind: PointerDeviceKind.mouse);
    expect(
      tester.getTopLeft(card('Гамма', 'task-card')).dy,
      lessThan(tester.getTopLeft(card('Альфа', 'task-card')).dy),
    );
    await tester.tap(find.byKey(const ValueKey('week-zoom')));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(card('Гамма', 'task-card')).dy,
      lessThan(tester.getTopLeft(card('Альфа', 'task-card')).dy),
    );
    await drop('Гамма', 'Бета', after: true, kind: PointerDeviceKind.touch);
    expect(
      tester.getTopLeft(card('Гамма', 'task-card')).dy,
      greaterThan(tester.getTopLeft(card('Бета', 'task-card')).dy),
    );
    expect(workspace.tasks.every((item) => item.plannedDate == monday), isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpWorkspaceOperation(tester, workspace.close);
  });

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

  testWidgets('mouse drag is immediate and touch requires a hold', (
    tester,
  ) async {
    final haptics = <Object?>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments);
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });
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
    final header = find.byKey(
      ValueKey('task-status-${workspace.tasks.single.id}'),
    );
    final source = find.byKey(const ValueKey('task-drag-source'));
    final preview = find.byKey(const ValueKey('task-drag-preview'));
    void expectDragFeedback() {
      expect(source, findsOneWidget);
      final liftedCard = tester.widget<Material>(
        find.descendant(
          of: preview,
          matching: find.byKey(
            ValueKey('task-card-${workspace.tasks.single.id}'),
          ),
        ),
      );
      expect(liftedCard.elevation, greaterThan(0));
      expect((liftedCard.shape! as RoundedRectangleBorder).side.width, 2);
      expect(haptics.last, 'HapticFeedbackType.mediumImpact');
    }

    final horizontal = tester.state<ScrollableState>(
      find.ancestor(
        of: header,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.right,
        ),
      ),
    );
    final initialOffset = horizontal.position.pixels;
    await tester.drag(header, const Offset(-180, 0));
    await settleWorkspace(tester, workspace);
    expect(horizontal.position.pixels, greaterThan(initialOffset));
    expect(workspace.tasks.single.plannedDate, monday);
    expect(source, findsNothing);
    expect(preview, findsNothing);
    expect(haptics, isEmpty);
    await showBoardStart(tester);

    Future<void> moveTo(Finder destination, {required bool mouse}) async {
      final previousHaptics = haptics.length;
      final gesture = await tester.startGesture(
        tester.getCenter(header),
        kind: mouse ? PointerDeviceKind.mouse : PointerDeviceKind.touch,
      );
      if (!mouse) {
        await tester.pump(const Duration(seconds: 1));
        expect(preview, findsNothing);
        expect(source, findsNothing);
        expect(haptics, hasLength(previousHaptics));
        await tester.pump(const Duration(milliseconds: 100));
        expectDragFeedback();
      }
      await gesture.moveBy(const Offset(24, 0));
      await gesture.moveTo(tester.getCenter(destination));
      await tester.pump();
      expectDragFeedback();
      expect(haptics, hasLength(previousHaptics + 1));
      await gesture.up();
      await settleWorkspace(tester, workspace);
      expect(source, findsNothing);
      expect(preview, findsNothing);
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
    final cancelled = await tester.startGesture(tester.getCenter(header));
    await tester.pump(const Duration(milliseconds: 1100));
    expectDragFeedback();
    await cancelled.cancel();
    await tester.pumpAndSettle();
    expect(source, findsNothing);
    expect(preview, findsNothing);
    expect(workspace.tasks.single.plannedDate, monday);
    expect(tester.takeException(), isNull);
  });
}
