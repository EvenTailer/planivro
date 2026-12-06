import 'support/workspace_harness.dart';
import 'support/task_modal_harness.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/features/tasks/presentation/week_board.dart';

void main() {
  testWidgets('new user explores own list and task lifecycle', (tester) async {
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
    await tester.pumpWidget(PlanivroApp(controller: workspace));
    await settleWorkspace(tester, workspace);
    void observe(String stage) {
      final texts = tester
          .widgetList<Text>(find.byType(Text))
          .map((w) => w.data ?? w.textSpan?.toPlainText())
          .toList();
      final tips = tester
          .widgetList<Tooltip>(find.byType(Tooltip))
          .map((w) => w.message)
          .toList();
      debugPrint('OBSERVATION $stage TEXTS=$texts TOOLTIPS=$tips');
    }

    // First launch labels recorded in report.
    await tester.tap(find.byTooltip('Создать список'));
    await settleWorkspace(tester, workspace);
    // Creation dialog labels recorded.
    await tester.enterText(find.byType(TextField).last, 'Поездка 2035');
    await tester.tap(find.text('Сохранить'));
    await settleWorkspace(tester, workspace);
    // Earlier observation: creation left week open; app now selects new list.
    await tester.tap(find.text('Поездка 2035').first);
    await settleWorkspace(tester, workspace);

    await tester.tap(find.byType(FloatingActionButton));
    await settleWorkspace(tester, workspace);

    await tester.enterText(
      find.byType(TextField).last,
      'Купить дорожную сумку',
    );
    await settleWorkspace(tester, workspace);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Без даты'));
    await settleWorkspace(tester, workspace);
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Добавить задачу').last,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Добавить задачу').last);
    await settleWorkspace(tester, workspace);
    await waitForWorkspaceUI(
      tester,
      () => taskModalTitle.evaluate().isEmpty,
      description: 'first task saved',
    );
    await settleWorkspace(tester, workspace);
    expect(find.text('Купить дорожную сумку'), findsOneWidget);
    await tester.tap(find.byType(FloatingActionButton));
    await settleWorkspace(tester, workspace);
    await tester.enterText(find.byType(TextField).last, 'Билеты на 2035');
    await settleWorkspace(tester, workspace);
    await tester.tap(find.widgetWithText(ChoiceChip, 'День'));
    await settleWorkspace(tester, workspace);
    final currentDayCaption = tester
        .widgetList<Text>(find.byType(Text))
        .map((w) => w.data)
        .whereType<String>()
        .firstWhere(
          (v) =>
              v.endsWith(' ${DateTime.now().year}') && v.split(' ').length == 3,
        );
    await tester.tap(find.text(currentDayCaption));
    await settleWorkspace(tester, workspace);
    await tester.tap(find.byTooltip('Переключиться на ручной ввод'));
    await settleWorkspace(tester, workspace);
    await tester.enterText(find.byType(TextField).last, '15.06.2035');
    await tester.tap(find.text('ОК', findRichText: true).last);
    await settleWorkspace(tester, workspace);

    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Добавить задачу').last,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Добавить задачу').last);
    await waitForWorkspaceUI(
      tester,
      () => taskModalTitle.evaluate().isEmpty,
      description: 'future task saved',
    );
    await settleWorkspace(tester, workspace);
    expect(find.text('Билеты на 2035'), findsOneWidget);
    await tester.tap(find.text('Канбан'));
    await settleWorkspace(tester, workspace);
    observe('own list kanban');
    expect(
      find.text('Билеты на 2035').hitTestable(),
      findsOneWidget,
      reason: 'Creating a distant task now reveals its week before switching to kanban',
    );
    expect(
      workspace.tasks.map((task) => task.title),
      containsAll(['Купить дорожную сумку', 'Билеты на 2035']),
    );
    await tester.drag(find.byType(WeekBoard), const Offset(1800, 0));
    await settleWorkspace(tester, workspace);
    expect(find.text('Купить дорожную сумку').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Список'));
    await settleWorkspace(tester, workspace);

    await tester.tap(find.byTooltip('Действия со списком'));
    await settleWorkspace(tester, workspace);
    await tester.tap(find.text('Переименовать'));
    await settleWorkspace(tester, workspace);
    await tester.enterText(find.byType(TextField).last, 'Дальняя поездка');
    await tester.tap(find.text('Сохранить'));
    await settleWorkspace(tester, workspace);
    expect(find.text('Билеты на 2035'), findsOneWidget);
    expect(find.text('Купить дорожную сумку'), findsOneWidget);
    final search = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == 'Найти задачу',
    );
    await tester.enterText(search, 'Билеты');
    await settleWorkspace(tester, workspace);
    observe('future task search');
    expect(find.text('Купить дорожную сумку'), findsNothing);
    expect(find.text('Билеты на 2035'), findsOneWidget);
    await tester.enterText(search, '');
    await settleWorkspace(tester, workspace);
    await tester.tap(find.byTooltip('Действия со списком'));
    await settleWorkspace(tester, workspace);
    await tester.tap(
      find.widgetWithText(PopupMenuItem<String>, 'Удалить список'),
    );
    await settleWorkspace(tester, workspace);
    observe('delete list confirmation');
    expect(
      find.text(
        'Задачи останутся в «Все задачи», но больше не будут принадлежать этому списку.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Отмена'));
    await settleWorkspace(tester, workspace);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
