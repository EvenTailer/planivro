import 'support/workspace_harness.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/core/database/workspace_controller.dart';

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
      () => WorkspaceController.withDatabase(PlanivroDatabase.memory()),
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
    final field = find.byKey(const ValueKey('quick-task-title'));
    await tester.enterText(field, 'Подготовить план недели');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settleWorkspace(tester, workspace);
    expect(workspace.tasks.single.title, 'Подготовить план недели');
    dumpScreen(tester, 'weekly task created');

    await tester.tap(find.text('Подготовить план недели'));
    await settleWorkspace(tester, workspace);
    dumpScreen(tester, 'task opened');
    await tester.enterText(
      find.widgetWithText(TextField, 'Подготовить план недели'),
      'Уточнить план недели',
    );
    await tester.tap(find.text('Сохранить'));
    await settleWorkspace(tester, workspace);
    expect(workspace.tasks.single.title, 'Уточнить план недели');
    await tester.tap(find.byTooltip('Выбрать дату задачи'));
    await settleWorkspace(tester, workspace);
    dumpScreen(tester, 'composer date menu');
    await tester.tap(find.text('Завтра'));
    await settleWorkspace(tester, workspace);
    for (var index = 1; index <= 21; index++) {
      await tester.enterText(field, 'Субботнее дело $index');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settleWorkspace(tester, workspace);
    }
    expect(workspace.tasks, hasLength(22));
    dumpScreen(tester, '21 tasks tomorrow before scroll');

    await tester.ensureVisible(find.text('Список').first);
    await settleWorkspace(tester, workspace);
    await tester.tap(find.text('Список').hitTestable().first);
    await settleWorkspace(tester, workspace);
    dumpScreen(tester, 'list view');
    final search = find.widgetWithText(TextField, 'Найти задачу');
    await tester.enterText(search, 'Субботнее дело 21');
    await settleWorkspace(tester, workspace);
    dumpScreen(tester, 'find task 21');
    await tester.tap(find.text('Все задачи'));
    await settleWorkspace(tester, workspace);
    await tester.enterText(
      find.widgetWithText(TextField, 'Найти задачу'),
      'Субботнее дело 21',
    );
    await settleWorkspace(tester, workspace);
    dumpScreen(tester, 'all tasks search result');
    await tester.tap(find.byTooltip('Действия с задачей').first);
    await settleWorkspace(tester, workspace);
    dumpScreen(tester, 'task actions');
    await tester.tap(find.text('Перенести на день…'));
    await settleWorkspace(tester, workspace);
    dumpScreen(tester, 'move calendar');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
