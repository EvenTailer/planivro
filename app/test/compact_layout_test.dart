import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/core/database/workspace_controller.dart';

void main() {
  testWidgets(
    'weekly search brings a Saturday result into view without empty days',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = (await tester.runAsync(
        () => WorkspaceController.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() => tester.runAsync(workspace.close));
      await tester.runAsync(
        () => workspace.saveTask(
          PlanivroTask(
            title: 'Субботний результат',
            schedule: TaskSchedule.day,
            plannedDate: addCalendarDays(weekStart(DateTime.now()), 5),
          ),
        ),
      );
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await tester.pumpAndSettle();
      final search = find.widgetWithText(TextField, 'Найти задачу');
      await tester.enterText(search, 'Субботний результат');
      await tester.pumpAndSettle();
      expect(
        find
            .byWidgetPredicate(
              (widget) =>
                  widget is Text && widget.data == 'Субботний результат',
            )
            .hitTestable(),
        findsOneWidget,
      );
      await tester.enterText(search, '');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Список'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Найти задачу'),
        'Субботний результат',
      );
      await tester.pumpAndSettle();
      expect(
        find
            .byWidgetPredicate(
              (widget) =>
                  widget is Text && widget.data == 'Субботний результат',
            )
            .hitTestable(),
        findsOneWidget,
      );
      expect(find.text('Пока без задач'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('weekly plan and bottom entry fit above an on-screen keyboard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final workspace = (await tester.runAsync(
      () => WorkspaceController.withDatabase(PlanivroDatabase.memory()),
    ))!;
    addTearDown(() => tester.runAsync(workspace.close));
    await tester.pumpWidget(PlanivroApp(controller: workspace));
    await tester.pumpAndSettle();
    final composer = find.byKey(const ValueKey('quick-task-composer'));
    expect(tester.getRect(composer).bottom, lessThanOrEqualTo(544));
    expect(
      find.byTooltip('Добавить задачу из строки').hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Выбрать дату задачи').hitTestable());
    await tester.pumpAndSettle();
    expect(find.byType(SimpleDialog), findsOneWidget);
    expect(
      tester.getRect(find.text('Выбрать день…')).bottom,
      lessThanOrEqualTo(544),
    );
    expect(find.text('Выбрать день…').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
