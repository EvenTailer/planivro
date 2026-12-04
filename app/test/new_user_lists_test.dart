import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/core/database/workspace_controller.dart';

void main() {
  testWidgets('new user explores own list and task lifecycle', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final workspace = (await tester.runAsync(
      () => WorkspaceController.withDatabase(PlanivroDatabase.memory()),
    ))!;
    addTearDown(() => tester.runAsync(workspace.close));
    await tester.pumpWidget(PlanivroApp(controller: workspace));
    await tester.pumpAndSettle();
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
    await tester.pumpAndSettle();
    // Creation dialog labels recorded.
    await tester.enterText(find.byType(TextField).last, 'Поездка 2035');
    await tester.runAsync(() async {
      await tester.tap(find.text('Сохранить'));
      await workspace.refresh();
    });
    await tester.pumpAndSettle();
    // Earlier observation: creation left week open; app now selects new list.
    await tester.tap(find.text('Поездка 2035').first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Добавить задачу').first);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextField).last,
      'Купить дорожную сумку',
    );
    await tester.runAsync(() async {
      await tester.tap(find.text('Добавить задачу').last);
      await workspace.refresh();
    });
    await tester.pumpAndSettle();
    expect(find.text('Купить дорожную сумку'), findsOneWidget);
    await tester.tap(find.text('Добавить задачу').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Билеты на 2035');
    await tester.tap(find.text('В определённый день'));
    await tester.pumpAndSettle();
    final currentDayCaption = tester
        .widgetList<Text>(find.byType(Text))
        .map((w) => w.data)
        .whereType<String>()
        .firstWhere(
          (v) =>
              v.endsWith(' ${DateTime.now().year}') &&
              v.split(' ').length == 3,
        );
    await tester.tap(find.text(currentDayCaption));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Переключиться на ручной ввод'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '15.06.2035');
    await tester.tap(find.text('ОК'));
    await tester.pumpAndSettle();

    await tester.runAsync(() async {
      await tester.tap(find.text('Добавить задачу').last);
      await workspace.refresh();
    });
    await tester.pumpAndSettle();
    expect(find.text('Билеты на 2035'), findsOneWidget);
    await tester.tap(find.text('Канбан'));
    await tester.pumpAndSettle();
    observe('own list kanban');
    expect(find.text('Купить дорожную сумку'), findsOneWidget);
    expect(find.text('Билеты на 2035'), findsNothing);
    await tester.tap(find.text('Список'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Действия со списком'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Переименовать'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Дальняя поездка');
    await tester.runAsync(() async {
      await tester.tap(find.text('Сохранить'));
      await workspace.refresh();
    });
    await tester.pumpAndSettle();
    expect(find.text('Билеты на 2035'), findsOneWidget);
    expect(find.text('Купить дорожную сумку'), findsOneWidget);
    final search = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == 'Найти задачу',
    );
    await tester.enterText(search, 'Билеты');
    await tester.pumpAndSettle();
    observe('future task search');
    expect(find.text('Купить дорожную сумку'), findsNothing);
    expect(find.text('Билеты на 2035'), findsOneWidget);
    await tester.enterText(search, '');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Действия со списком'));
    await tester.pumpAndSettle();
    await tester.runAsync(() => tester.tap(find.text('Удалить список')));
    await tester.pumpAndSettle();
    observe('delete list confirmation');
    expect(
      find.text(
        'Задачи останутся в «Все задачи», но больше не будут принадлежать этому списку.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

