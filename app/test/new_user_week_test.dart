import 'support/workspace_harness.dart';
import 'support/task_modal_harness.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/features/tasks/presentation/week_board.dart';

void dumpScreen(WidgetTester tester, String stage) {
  final texts = tester
      .widgetList<Text>(find.byType(Text))
      .map((w) => w.data ?? w.textSpan?.toPlainText())
      .whereType<String>()
      .toList();
  final tips = tester
      .widgetList<Tooltip>(find.byType(Tooltip))
      .map((w) => w.message)
      .toList();
  debugPrint('NEW_USER_WEEK $stage TEXTS: $texts TOOLTIPS: $tips');
}

void main() {
  testWidgets('new user plans a week through visible controls', (tester) async {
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
    final boundaryKey = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: PlanivroApp(controller: workspace),
      ),
    );
    await settleWorkspace(tester, workspace);
    dumpScreen(tester, 'initial');
    await openTaskModal(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, 'На неделю'));
    await settleWorkspace(tester, workspace);
    await enterTaskModalTitle(tester, workspace, 'Подготовить план недели');
    await submitTaskModal(tester, workspace, 1);
    expect(workspace.tasks.single.title, 'Подготовить план недели');
    dumpScreen(tester, 'weekly task created');

    await tester.tap(find.byKey(const ValueKey('task-actions')).first);
    await settleWorkspace(tester, workspace);
    await tester.tap(find.text('Изменить задачу'));
    await settleWorkspace(tester, workspace);
    dumpScreen(tester, 'task opened');
    await tester.enterText(taskModalTitle, 'Уточнить план недели');
    await submitTaskModal(tester, workspace, 1);
    expect(workspace.tasks.single.title, 'Уточнить план недели');
    // Weekly tasks open the agenda; switch back to the day board explicitly.
    await tester.tap(find.byTooltip('Канбан'));
    await settleWorkspace(tester, workspace);
    final saturday = addCalendarDays(weekStart(DateTime.now()), 5);
    final addToSaturday = find.byKey(ValueKey('add-${dateKey(saturday)}'));
    for (var index = 1; index <= 21; index++) {
      if (addToSaturday.evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          addToSaturday,
          300,
          scrollable: find
              .descendant(
                of: find.byType(WeekBoard),
                matching: find.byType(Scrollable),
              )
              .first,
        );
      }
      await tester.ensureVisible(addToSaturday);
      await openTaskModal(tester, trigger: addToSaturday);
      await enterTaskModalTitle(tester, workspace, 'Субботнее дело $index');
      await submitTaskModal(tester, workspace, index + 1);
    }
    expect(workspace.tasks, hasLength(22));
    expect(
      workspace.tasks.where((task) => task.plannedDate == saturday),
      hasLength(21),
    );
    dumpScreen(tester, '21 Saturday tasks before scroll');

    await tester.ensureVisible(find.byTooltip('Список').first);
    await settleWorkspace(tester, workspace);
    await tester.tap(find.byTooltip('Список').hitTestable().first);
    await settleWorkspace(tester, workspace);
    dumpScreen(tester, 'list view');
    final search = find.widgetWithText(TextField, 'Найти задачу');
    await tester.enterText(search, 'Субботнее дело 21');
    await settleWorkspace(tester, workspace);
    dumpScreen(tester, 'find task 21');
    await tester.tap(find.widgetWithText(ListTile, 'Все задачи'));
    await settleWorkspace(tester, workspace);
    await tester.enterText(
      find.widgetWithText(TextField, 'Найти задачу'),
      'Субботнее дело 21',
    );
    await settleWorkspace(tester, workspace);
    dumpScreen(tester, 'all tasks search result');
    await tester.tap(find.byKey(const ValueKey('task-actions')).first);
    await settleWorkspace(tester, workspace);
    dumpScreen(tester, 'task actions');
    await tester.tap(find.text('Перенести на день…'));
    await settleWorkspace(tester, workspace);
    dumpScreen(tester, 'move calendar');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
