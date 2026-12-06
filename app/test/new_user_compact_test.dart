import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/tasks/presentation/task_repeat_dialog.dart';

import 'support/task_modal_harness.dart';
import 'support/workspace_database.dart';
import 'support/workspace_harness.dart';

void main() {
  for (final size in [const Size(390, 844), const Size(1024, 768)]) {
    testWidgets('new user compact modal ${size.width.toInt()}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final workspace = (await tester.runAsync(
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await pumpWorkspaceOperation(tester, workspace.close);
      });
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await settleWorkspace(tester, workspace);
      await openTaskModal(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Добавить задачу'));
      await tester.pumpAndSettle();
      expect(find.text('Введите название задачи'), findsOneWidget);
      await enterTaskModalTitle(tester, workspace, 'Записаться на плавание');
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      final submit = find.widgetWithText(FilledButton, 'Добавить задачу');
      expect(submit.hitTestable(), findsOneWidget);
      expect(
        tester.getRect(submit).bottom,
        lessThanOrEqualTo(size.height - 300),
      );
      final day = find.widgetWithText(ChoiceChip, 'На дату');
      await tester.ensureVisible(day);
      await tester.tap(day);
      await settleWorkspace(tester, workspace);
      final repeat = find.widgetWithText(OutlinedButton, 'Повтор');
      await tester.ensureVisible(repeat);
      await tester.tap(repeat);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Не повторять').hitTestable());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Еженедельно').hitTestable());
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Пн'));
      await tester.tap(find.text('Пн').hitTestable());
      await tester.ensureVisible(find.text('Ср'));
      await tester.tap(find.text('Ср').hitTestable());
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.widgetWithText(SwitchListTile, 'Дата окончания'),
      );
      await tester.tap(find.widgetWithText(SwitchListTile, 'Дата окончания'));
      await tester.pumpAndSettle();
      final until = find.descendant(
        of: find.byType(TaskRepeatDialog),
        matching: find.textContaining('Повторять до'),
      );
      await tester.ensureVisible(until);
      expect(until.hitTestable(), findsOneWidget);
      await tester.tap(until);
      await tester.pumpAndSettle();
      await tester.tap(find.text('ОК').hitTestable());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Применить').hitTestable());
      await tester.pumpAndSettle();
      final time = find.widgetWithText(OutlinedButton, 'Время');
      await tester.ensureVisible(time);
      await tester.tap(time);
      await tester.pumpAndSettle();
      await tester.tap(find.text('ОК').hitTestable());
      await tester.pumpAndSettle();
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await waitForWorkspaceUI(
        tester,
        () => workspace.tasks.length == 1 && taskModalTitle.evaluate().isEmpty,
        description: 'compact task saved with time and repeat',
      );
      await settleWorkspace(tester, workspace);
      expect(workspace.tasks.single.scheduledTime, isNotNull);
      expect(
        workspace.tasks.single.recurrence.frequency,
        RepeatFrequency.weekly,
      );
      expect(workspace.tasks.single.recurrence.until, isNotNull);
      await tester.ensureVisible(find.byTooltip('Следующая неделя'));
      await tester.tap(find.byTooltip('Следующая неделя').hitTestable());
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('Предыдущая неделя'));
      await tester.tap(find.byTooltip('Предыдущая неделя').hitTestable());
      await tester.pumpAndSettle();
      final search = find.widgetWithText(TextField, 'Найти задачу');
      await tester.enterText(search, 'плавание');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Очистить поиск').hitTestable());
      await tester.pumpAndSettle();

      await openTaskModal(tester);
      await enterTaskModalTitle(tester, workspace, 'Не потерять ввод');
      await pumpWorkspaceOperation(
        tester,
        () => databaseOf(workspace).customStatement(
          "CREATE TEMP TRIGGER fail_compact BEFORE INSERT ON outbox BEGIN SELECT RAISE(ABORT, 'compact-write-error'); END",
        ),
      );
      await tester.tap(submit);
      await waitForWorkspaceUI(
        tester,
        () => find
            .text('Не удалось сохранить изменения. Повторите попытку.')
            .evaluate()
            .isNotEmpty,
        description: 'failed task remains editable',
      );
      await settleWorkspace(tester, workspace);
      expect(workspace.tasks, hasLength(1));
      expect(
        tester.widget<TextFormField>(taskModalTitle).controller!.text,
        'Не потерять ввод',
      );
      expect(
        tester
            .widget<TextField>(
              find.descendant(
                of: taskModalTitle,
                matching: find.byType(TextField),
              ),
            )
            .focusNode!
            .hasFocus,
        isTrue,
      );
      expect(find.textContaining('compact-write-error'), findsNothing);
      await pumpWorkspaceOperation(
        tester,
        () =>
            databaseOf(workspace).customStatement('DROP TRIGGER fail_compact'),
      );
      await tester.tap(submit);
      await waitForWorkspaceUI(
        tester,
        () => workspace.tasks.length == 2 && taskModalTitle.evaluate().isEmpty,
        description: 'retry saves once after storage recovers',
      );
      expect(workspace.taskDraft!.title, isEmpty);
      expect(tester.takeException(), isNull);
    });
  }
}
