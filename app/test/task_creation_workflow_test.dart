import 'support/workspace_database.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter_localizations/flutter_localizations.dart'
    as localization;
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/features/tasks/presentation/task_repeat_dialog.dart';

import 'support/workspace_harness.dart';
import 'support/task_modal_harness.dart';

void main() {
  Future<WorkspaceController> mountWorkspace(
    WidgetTester tester,
    Size size,
  ) async {
    tester.view.physicalSize = size;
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
    return workspace;
  }

  testWidgets(
    'automatic cross-week reveal keeps day creation and manual week defaults',
    (tester) async {
      final workspace = await mountWorkspace(tester, const Size(1440, 1000));
      final futureDay = DateTime(2035, 6, 13);
      await tester.runAsync(
        () => workspace.saveTaskDraft(
          TaskDraft(
            title: 'Первая задача на день',
            schedule: TaskSchedule.day,
            plannedDate: futureDay,
          ),
        ),
      );
      await openTaskModal(tester);
      await submitTaskModal(tester, workspace, 1);
      expect(workspace.tasks.single.plannedDate, futureDay);
      final addToDay = find.byKey(ValueKey('add-${dateKey(futureDay)}'));
      await tester.ensureVisible(addToDay);
      await openTaskModal(tester, trigger: addToDay);
      await enterTaskModalTitle(
        tester,
        workspace,
        'Вторая задача на тот же день',
      );
      await submitTaskModal(tester, workspace, 2);
      final second = workspace.tasks.singleWhere(
        (task) => task.title == 'Вторая задача на тот же день',
      );
      expect(second.schedule, TaskSchedule.day);
      expect(second.plannedDate, futureDay);
      await tester.ensureVisible(find.byTooltip('Следующая неделя'));
      await tester.tap(find.byTooltip('Следующая неделя').hitTestable());
      await settleWorkspace(tester, workspace);
      await openTaskModal(tester);
      await enterTaskModalTitle(
        tester,
        workspace,
        'Задача после ручного выбора недели',
      );
      await submitTaskModal(tester, workspace, 3);
      final third = workspace.tasks.singleWhere(
        (task) => task.title == 'Задача после ручного выбора недели',
      );
      expect(third.schedule, TaskSchedule.week);
      expect(third.plannedDate, addCalendarDays(weekStart(futureDay), 7));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'bottom round add creates one weekly task with Enter and reopens ready for input',
    (tester) async {
      final workspace = await mountWorkspace(tester, const Size(1440, 1000));
      final add = find.byKey(const ValueKey('add-task-floating'));
      expect(tester.getRect(add).bottom, greaterThan(900));
      expect(find.byKey(const ValueKey('quick-task-composer')), findsNothing);
      await openTaskModal(tester);
      await enterTaskModalTitle(tester, workspace, 'Продумать сценарий');
      await submitTaskModal(tester, workspace, 1);
      expect(workspace.tasks.single.schedule, TaskSchedule.week);
      expect(workspace.tasks.single.plannedDate, weekStart(DateTime.now()));
      await openTaskModal(tester);
      expect(
        tester.widget<TextFormField>(taskModalTitle).controller!.text,
        isEmpty,
      );
      final editable = find.descendant(
        of: taskModalTitle,
        matching: find.byType(EditableText),
      );
      expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
      expect(tester.takeException(), isNull);
      await closeTaskModal(tester, workspace);
    },
  );

  testWidgets(
    'compact add preserves failed input and commits exactly one task after retry',
    (tester) async {
      final workspace = await mountWorkspace(tester, const Size(390, 844));
      expect(
        find.byKey(const ValueKey('add-task-floating')).hitTestable(),
        findsOneWidget,
      );
      await openTaskModal(tester);
      await enterTaskModalTitle(tester, workspace, 'Не потерять ввод');
      await tester.runAsync(
        () => databaseOf(workspace).customStatement(
          "CREATE TEMP TRIGGER fail_quick BEFORE INSERT ON outbox BEGIN SELECT RAISE(ABORT, 'test-write-error'); END",
        ),
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settleWorkspace(tester, workspace);
      expect(workspace.tasks, isEmpty);
      expect(
        tester.widget<TextFormField>(taskModalTitle).controller!.text,
        'Не потерять ввод',
      );
      expect(workspace.taskDraft!.title, 'Не потерять ввод');
      expect(find.textContaining('test-write-error'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.runAsync(
        () => databaseOf(workspace).customStatement('DROP TRIGGER fail_quick'),
      );
      await tester.showKeyboard(taskModalTitle);
      await submitTaskModal(tester, workspace, 1);
      expect(workspace.tasks.single.title, 'Не потерять ввод');
      expect(workspace.taskDraft!.title, isEmpty);
      await openTaskModal(tester);
      expect(
        tester.widget<TextFormField>(taskModalTitle).controller!.text,
        isEmpty,
      );
      await closeTaskModal(tester, workspace);
    },
  );

  testWidgets('repeat end date stays visible at compact size and large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final today = dateOnly(DateTime.now());
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          localization.GlobalWidgetsLocalizations.delegate,
          cupertino.GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(1.6)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              onPressed: () => showDialog<RecurrenceRule>(
                context: context,
                builder: (_) => TaskRepeatDialog(
                  start: today,
                  rule: RecurrenceRule(
                    frequency: RepeatFrequency.weekly,
                    weekdays: {1, 2, 3, 4, 5, 6, 7},
                    until: addCalendarDays(today, 30),
                  ),
                ),
              ),
              child: const Text('Открыть повтор'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Открыть повтор'));
    await tester.pumpAndSettle();
    // The actual date label is dynamic; inspect the button containing its prefix.
    final dateLabel = find.textContaining('Повторять до');
    expect(dateLabel, findsOneWidget);
    final dateButton = find.ancestor(
      of: dateLabel,
      matching: find.byType(OutlinedButton),
    );
    expect(dateButton, findsOneWidget);
    final rect = tester.getRect(dateButton);
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.bottom, lessThan(844));
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(390));
    expect(find.byType(FilterChip), findsNWidgets(7));
    expect(tester.takeException(), isNull);
    await tester.tap(dateButton);
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
