import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';

import 'support/workspace_harness.dart';

void main() {
  testWidgets('weekly navigation opens monthly totals and moves one repeat', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final workspace = (await tester.runAsync(
      () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
    ))!;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpWorkspaceOperation(tester, workspace.close);
      workspace.dispose();
    });

    final original = weekStart(DateTime.now());
    final destination = DateTime(
      original.year,
      original.month,
      original.day == 1 ? 2 : 1,
    );
    const title = 'Проверить отчёт';
    await pumpWorkspaceOperation(
      tester,
      () => workspace.saveTask(
        PlanivroTask(
          title: title,
          schedule: TaskSchedule.day,
          plannedDate: original,
          recurrence: RecurrenceRule(
            frequency: RepeatFrequency.daily,
            until: original,
          ),
        ),
      ),
    );
    final originalKey = workspace.occurrences(original, original).single.key;
    await tester.pumpWidget(PlanivroApp(controller: workspace));
    await tester.pumpAndSettle();
    final totals = find.byKey(const ValueKey('open-task-summary'));
    await tester.ensureVisible(totals);
    await tester.tap(totals);
    await tester.pumpAndSettle();
    expect(find.text('Выполнено по дням'), findsOneWidget);

    await tester.tap(find.text('Месяц'));
    await tester.pumpAndSettle();
    expect(find.text('Выполнено по неделям'), findsOneWidget);
    final row = find.widgetWithText(ListTile, title);
    expect(row, findsOneWidget);
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('Куда перенести этот повтор?'), findsOneWidget);

    final calendar = find.byType(DatePickerDialog);
    final targetDay = find.descendant(
      of: calendar,
      matching: find.text('${destination.day}'),
    );
    await tester.tap(targetDay);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Перенести'));
    await waitForWorkspaceUI(
      tester,
      () => workspace.occurrences(destination, destination).length == 1,
      description: 'the selected repeat moves to another calendar day',
    );
    expect(
      workspace.occurrences(destination, destination).single.key,
      originalKey,
    );
    expect(workspace.occurrences(original, original), isEmpty);
    expect(workspace.tasks.single.plannedDate, original);
    expect(tester.takeException(), isNull);
  });
}
