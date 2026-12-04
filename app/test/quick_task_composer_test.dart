import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/core/database/workspace_controller.dart';

void main() {
  testWidgets(
    'bottom entry creates one weekly task with Enter and keeps focus',
    (tester) async {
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
      final field = find.byKey(const ValueKey('quick-task-title'));
      expect(tester.getRect(field).bottom, greaterThan(800));
      expect(
        find.text('Одна задача на неделю, без привязки к дню'),
        findsOneWidget,
      );
      await tester.enterText(field, 'Продумать сценарий');
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await workspace.refresh();
      });
      await tester.pumpAndSettle();
      expect(workspace.tasks, hasLength(1));
      expect(workspace.tasks.single.schedule, TaskSchedule.week);
      expect(workspace.tasks.single.plannedDate, weekStart(DateTime.now()));
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'small viewport exposes composer and submit errors preserve draft',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = (await tester.runAsync(
        () => WorkspaceController.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() => tester.runAsync(workspace.close));
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('quick-task-title'));
      await tester.enterText(field, 'Не потерять ввод');
      await tester.runAsync(
        () => workspace.database.customStatement(
          "CREATE TEMP TRIGGER fail_quick BEFORE INSERT ON outbox BEGIN SELECT RAISE(ABORT, 'test-write-error'); END",
        ),
      );
      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('Добавить задачу из строки'));
        await workspace.refresh();
      });
      await tester.pumpAndSettle();
      expect(workspace.tasks, isEmpty);
      expect(
        tester.widget<TextField>(field).controller!.text,
        'Не потерять ввод',
      );
      expect(
        find.textContaining('Не удалось добавить задачу.'),
        findsOneWidget,
      );
      expect(find.textContaining('test-write-error'), findsNothing);
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        await workspace.database.customStatement('DROP TRIGGER fail_quick');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await workspace.refresh();
      });
      await tester.pumpAndSettle();
      expect(workspace.tasks, hasLength(1));
      expect(workspace.tasks.single.title, 'Не потерять ввод');
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      expect(find.textContaining('Не удалось добавить задачу.'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
