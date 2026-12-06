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

void main() {
  testWidgets('automatic cross-week reveal preserves the next task day', (
    tester,
  ) async {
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
    await tester.pumpWidget(PlanivroApp(controller: workspace));
    await settleWorkspace(tester, workspace);
    await tester.tap(find.byTooltip('Добавить задачу из строки'));
    await settleWorkspace(tester, workspace);
    expect(workspace.tasks.single.plannedDate, futureDay);
    final field = find.byKey(const ValueKey('quick-task-title'));
    await tester.enterText(field, 'Вторая задача на тот же день');
    await settleWorkspace(tester, workspace);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settleWorkspace(tester, workspace);
    final second = workspace.tasks.singleWhere(
      (task) => task.title == 'Вторая задача на тот же день',
    );
    expect(second.schedule, TaskSchedule.day);
    expect(second.plannedDate, futureDay);

    await tester.ensureVisible(find.byTooltip('Следующая неделя'));
    await tester.tap(find.byTooltip('Следующая неделя').hitTestable());
    await settleWorkspace(tester, workspace);
    await tester.enterText(field, 'Задача после ручного выбора недели');
    await settleWorkspace(tester, workspace);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settleWorkspace(tester, workspace);
    final third = workspace.tasks.singleWhere(
      (task) => task.title == 'Задача после ручного выбора недели',
    );
    expect(third.schedule, TaskSchedule.week);
    expect(third.plannedDate, addCalendarDays(weekStart(futureDay), 7));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'bottom entry creates one weekly task with Enter and keeps focus',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = (await tester.runAsync(
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() => tester.runAsync(workspace.close));
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('quick-task-title'));
      final composerRect = tester.getRect(
        find.byKey(const ValueKey('quick-task-composer')),
      );
      expect(composerRect.bottom, greaterThan(900));
      expect(composerRect.contains(tester.getCenter(field)), isTrue);
      expect(
        find.text('Одна задача на неделю, без привязки к дню'),
        findsOneWidget,
      );
      await tester.runAsync(() async {
        await tester.enterText(field, 'Продумать сценарий');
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
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() => tester.runAsync(workspace.close));
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('quick-task-title'));
      await tester.runAsync(() async {
        await tester.enterText(field, 'Не потерять ввод');
        await workspace.flushPendingWrites();
        await databaseOf(workspace).customStatement(
          "CREATE TEMP TRIGGER fail_quick BEFORE INSERT ON outbox BEGIN SELECT RAISE(ABORT, 'test-write-error'); END",
        );
      });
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
        await databaseOf(workspace).customStatement('DROP TRIGGER fail_quick');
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
