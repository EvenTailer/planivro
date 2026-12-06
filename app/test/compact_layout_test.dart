import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';

import 'support/task_modal_harness.dart';

void main() {
  testWidgets(
    'weekly search brings a Saturday result into view without empty days',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = (await tester.runAsync(
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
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
      await tester.tap(find.byTooltip('Список'));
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

  testWidgets(
    'weekly add button and task modal fit above an on-screen keyboard',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final workspace = (await tester.runAsync(
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() => tester.runAsync(workspace.close));
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await tester.pumpAndSettle();
      final add = find.byKey(const ValueKey('global-create-button'));
      expect(tester.getRect(add).bottom, lessThanOrEqualTo(844));
      expect(
        find.byKey(const ValueKey('global-create-button')).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await openTaskModal(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('global-create-button')), findsNothing);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        tester
            .getRect(
              find
                  .descendant(
                    of: find.byType(AlertDialog),
                    matching: find.byType(Material),
                  )
                  .first,
            )
            .bottom,
        lessThanOrEqualTo(544),
      );
      expect(taskModalTitle.hitTestable(), findsOneWidget);
      expect(
        find.widgetWithText(FilledButton, 'Добавить задачу').hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
