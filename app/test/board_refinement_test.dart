import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/tasks/presentation/task_checklist.dart';
import 'package:planivro/features/tasks/presentation/week_board.dart';

import 'support/workspace_harness.dart';

void main() {
  testWidgets('wide board starts on today and supports browsing other days', (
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
      await pumpWorkspaceOperation(tester, workspace.close);
    });
    await tester.pumpWidget(PlanivroApp(controller: workspace));
    await settleWorkspace(tester, workspace);
    final today = dateOnly(DateTime.now());
    final column = find.byKey(ValueKey('board-${dateKey(today)}'));
    expect(column.hitTestable(), findsOneWidget);
    expect(tester.getSize(column).width, greaterThanOrEqualTo(300));
    if (today.weekday == DateTime.sunday) {
      expect(
        tester.getRect(column).right,
        closeTo(tester.getRect(find.byType(WeekBoard)).right, 1),
      );
    }
    await tester.tap(find.byTooltip('Прокрутить доску влево'));
    await tester.pumpAndSettle();
    final horizontal = find.descendant(
      of: find.byType(WeekBoard),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.right,
      ),
    );
    final manualPosition = tester
        .state<ScrollableState>(horizontal)
        .position
        .pixels;
    await tester.pumpWidget(PlanivroApp(controller: workspace));
    await settleWorkspace(tester, workspace);
    expect(
      tester.state<ScrollableState>(horizontal).position.pixels,
      closeTo(manualPosition, 1),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'sidebar can be hidden and restored without opening creation menu',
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
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await settleWorkspace(tester, workspace);
      Focus.of(
        tester.element(find.byKey(const ValueKey('global-create-button'))),
      ).requestFocus();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('global-create-menu')), findsNothing);
      await tester.tap(find.widgetWithText(ListTile, 'Сегодня'));
      await settleWorkspace(tester, workspace);
      expect(find.byKey(const ValueKey('global-create-menu')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('toggle-sidebar')));
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(ListTile, 'Заметки').hitTestable(),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('toggle-sidebar')));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ListTile, 'Заметки'), findsOneWidget);
      expect(find.byKey(const ValueKey('global-create-menu')), findsNothing);
    },
  );

  testWidgets('collapsed checklist keeps count and restores every step', (
    tester,
  ) async {
    var toggled = 0;
    final item = TaskSubtask(title: 'Проверить финальную версию');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: TaskChecklist(
              items: [item],
              ink: Colors.black,
              onToggle: (_) => toggled++,
              onAdd: () {},
            ),
          ),
        ),
      ),
    );
    expect(find.text(item.title), findsNothing);
    expect(find.textContaining('0/1'), findsOneWidget);
    expect(find.byTooltip('Показать подзадачи'), findsOneWidget);
    await tester.tap(find.byTooltip('Показать подзадачи'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox));
    expect(toggled, 1);
    await tester.tap(find.byTooltip('Скрыть подзадачи'));
    await tester.pumpAndSettle();
    expect(find.text(item.title), findsNothing);
  });
}
