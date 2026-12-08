import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter_localizations/flutter_localizations.dart'
    as localization;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_theme.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/features/tasks/presentation/tasks_view.dart';
import 'package:planivro/features/tasks/presentation/task_card.dart';
import 'package:planivro/features/tasks/presentation/week_navigation.dart';
import 'package:planivro/features/tasks/presentation/week_board.dart';
import 'package:planivro/features/tasks/presentation/week_overview.dart';

import 'support/calendar_harness.dart';
import 'support/workspace_harness.dart'
    show pumpWorkspaceOperation, settleWorkspace;

Widget host(Widget child) => MaterialApp(
  theme: planivroTheme(),
  locale: const Locale('ru'),
  supportedLocales: const [Locale('ru')],
  localizationsDelegates: const [
    GlobalMaterialLocalizations.delegate,
    localization.GlobalWidgetsLocalizations.delegate,
    cupertino.GlobalCupertinoLocalizations.delegate,
  ],
  home: Scaffold(body: child),
);

void main() {
  testWidgets(
    'choose a distant week directly and retain previous next and current week',
    (tester) async {
      var selected = weekStart(DateTime.now());
      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, change) => WeekNavigation(
              week: selected,
              onChanged: (value) => change(() => selected = value),
            ),
          ),
        ),
      );
      await settle(tester);
      await tester.tap(find.byTooltip('Выбрать неделю'));
      await settle(tester);
      await tester.enterText(await calendarDateInput(tester), '15.06.2035');
      await tester.tap(find.text('Показать неделю'));
      await settle(tester);
      expect(selected, weekStart(DateTime(2035, 6, 15)));
      await tester.tap(find.byTooltip('Следующая неделя'));
      await settle(tester);
      expect(selected, addCalendarDays(weekStart(DateTime(2035, 6, 15)), 7));
      await tester.tap(find.byTooltip('Предыдущая неделя'));
      await settle(tester);
      expect(selected, weekStart(DateTime(2035, 6, 15)));
      await tester.tap(find.byTooltip('Эта неделя'));
      await settle(tester);
      expect(selected, weekStart(DateTime.now()));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a created twenty first task is visible on a distant Sunday with named actions',
    (tester) async {
      tester.view.physicalSize = const Size(900, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = (await tester.runAsync(
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(workspace.close);
      final sunday = addCalendarDays(weekStart(DateTime(2035, 6, 15)), 6);
      debugPrint('navigation fixture: seed');
      await tester.runAsync(() async {
        for (var index = 0; index < 20; index++) {
          await workspace.saveTask(
            PlanivroTask(
              title: 'Ранее созданная $index',
              schedule: TaskSchedule.day,
              plannedDate: sunday,
            ),
          );
        }
      });
      PlanivroTask? reveal;
      debugPrint('navigation fixture: mount');
      late StateSetter update;
      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, change) {
              update = change;
              return TasksView(
                workspace: workspace,
                mode: TasksViewMode.week,
                taskToReveal: reveal,
              );
            },
          ),
        ),
      );
      await settle(tester);
      debugPrint('navigation fixture: create');
      final created = PlanivroTask(
        id: 'created-21',
        title: 'Новая видимая задача',
        schedule: TaskSchedule.day,
        plannedDate: sunday,
      );
      await tester.runAsync(() => workspace.saveTask(created));
      update(() => reveal = created);
      await settle(tester);
      debugPrint('navigation fixture: revealed');
      final card = find.byKey(const ValueKey('task-card-created-21'));
      expect(card, findsOneWidget);
      final bounds = tester.getRect(card);
      expect(bounds.left, greaterThanOrEqualTo(0));
      expect(bounds.right, lessThanOrEqualTo(900));
      expect(bounds.top, greaterThanOrEqualTo(0));
      expect(bounds.bottom, lessThan(1000));
      expect(
        tester.widget<WeekNavigation>(find.byType(WeekNavigation)).week,
        weekStart(sunday),
      );
      await tester.tap(
        find.descendant(of: card, matching: find.text('Новая видимая задача')),
      );
      await settle(tester);
      expect(find.byType(AlertDialog), findsNothing);
      final actions = find.descendant(
        of: card,
        matching: find.byKey(const ValueKey('task-actions')),
      );
      await tester.tap(actions);
      await settle(tester);
      await tester.tap(find.text('Изменить задачу'));
      await settle(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
      debugPrint('navigation fixture: edit works');
      await tester.tap(find.text('Отмена'));
      await settle(tester);
      await tester.tap(
        find.descendant(
          of: card,
          matching: find.byKey(const ValueKey('task-actions')),
        ),
      );
      await settle(tester);
      expect(find.text('Перенести на день…'), findsOneWidget);
      await tester.tap(find.text('Перенести на день…'));
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      Navigator.of(tester.element(find.byType(DatePickerDialog))).pop();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      debugPrint('navigation fixture: close');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(workspace.flushPendingWrites);
      debugPrint('navigation fixture: complete');
    },
  );

  testWidgets(
    'compact week keeps the zoom control in place and tasks editable',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final monday = DateTime(2035, 6, 11);
      final tuesday = addCalendarDays(monday, 1);
      DateTime? addedDay;
      final workspace = (await tester.runAsync(
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(workspace.dispose);
      await tester.runAsync(
        () => workspace.saveTask(
          PlanivroTask(
            title: 'Тренировка',
            schedule: TaskSchedule.day,
            plannedDate: monday,
            recurrence: const RecurrenceRule(frequency: RepeatFrequency.daily),
          ),
        ),
      );
      await tester.pumpWidget(
        host(
          ListenableBuilder(
            listenable: workspace,
            builder: (context, _) => WeekBoard(
              workspace: workspace,
              week: monday,
              items: workspace.occurrences(monday, addCalendarDays(monday, 6)),
              onAdd: (day) => addedDay = day,
            ),
          ),
        ),
      );
      await settle(tester);
      final zoom = find.byKey(const ValueKey('week-zoom'));
      final zoomPosition = tester.getRect(zoom);
      expect(find.byTooltip('Уместить всю неделю'), findsOneWidget);
      await tester.tap(zoom);
      await settle(tester);
      expect(tester.getRect(zoom), zoomPosition);
      expect(find.byTooltip('Вернуть обычный масштаб'), findsOneWidget);
      for (var index = 0; index < 7; index++) {
        final day = addCalendarDays(monday, index);
        final column = find.byKey(ValueKey('overview-${dateKey(day)}'));
        expect(column, findsOneWidget);
        expect(tester.getRect(column).right, lessThanOrEqualTo(390));
      }
      await tester.tap(
        find.byKey(ValueKey('add-overview-${dateKey(tuesday)}')),
      );
      expect(addedDay, tuesday);
      final source = find.descendant(
        of: find.byKey(ValueKey('overview-${dateKey(monday)}')),
        matching: find.byKey(
          ValueKey('task-status-${workspace.tasks.single.id}'),
        ),
      );
      final target = find.byKey(ValueKey('overview-${dateKey(tuesday)}'));
      final drag = await tester.startGesture(tester.getCenter(source));
      await tester.pump(const Duration(milliseconds: 1100));
      await drag.moveBy(const Offset(18, 0));
      await drag.moveTo(tester.getCenter(target));
      await tester.pump();
      await drag.up();
      await settleWorkspace(tester, workspace);
      expect(workspace.occurrences(monday, monday), isEmpty);
      expect(workspace.occurrences(tuesday, tuesday), hasLength(2));
      expect(
        workspace
            .occurrences(tuesday, tuesday)
            .map((item) => item.originalDate),
        containsAll([monday, tuesday]),
      );
      final moved = find.byWidgetPredicate(
        (widget) =>
            widget is TaskCard && widget.occurrence.originalDate == monday,
      );
      final actions = find.descendant(
        of: moved,
        matching: find.byKey(const ValueKey('task-actions')),
      );
      final checkbox = find.descendant(
        of: moved,
        matching: find.byType(Checkbox),
      );
      await tester.tap(checkbox);
      await settleWorkspace(tester, workspace);
      expect(
        workspace
            .occurrences(tuesday, tuesday)
            .singleWhere((item) => item.originalDate == monday)
            .completed,
        isTrue,
      );
      await tester.tap(actions);
      await settle(tester);
      await tester.tap(find.text('Изменить задачу'));
      await settle(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Отмена'));
      await settle(tester);
      expect(find.byType(WeekOverview), findsOneWidget);
      await tester.tap(actions);
      await settle(tester);
      expect(find.text('Удалить всю серию'), findsOneWidget);
      await tester.tap(find.text('Удалить задачу на эту дату'));
      await settle(tester);
      expect(find.text('Удалить только эту задачу?'), findsOneWidget);
      expect(
        find.textContaining('Повторы в другие даты сохранятся.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Удалить'));
      await settleWorkspace(tester, workspace);
      expect(workspace.tasks, hasLength(1));
      expect(
        workspace.occurrences(tuesday, tuesday).single.originalDate,
        tuesday,
      );
      await tester.tap(zoom);
      await settle(tester);
      expect(find.byType(WeekOverview), findsNothing);
      expect(tester.getRect(zoom), zoomPosition);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpWorkspaceOperation(tester, workspace.close);
    },
  );

  testWidgets(
    'week and list view survive leaving and returning to the section',
    (tester) async {
      final workspace = (await tester.runAsync(
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(workspace.close);
      final bucket = PageStorageBucket();
      var show = true;
      late StateSetter update;
      await tester.pumpWidget(
        host(
          PageStorage(
            bucket: bucket,
            child: StatefulBuilder(
              builder: (context, change) {
                update = change;
                return show
                    ? TasksView(workspace: workspace, mode: TasksViewMode.week)
                    : const Text('Другой раздел');
              },
            ),
          ),
        ),
      );
      await settle(tester);
      await tester.tap(find.byTooltip('Выбрать неделю'));
      await settle(tester);
      await tester.enterText(await calendarDateInput(tester), '15.06.2035');
      await tester.tap(find.text('Показать неделю'));
      await settle(tester);
      await tester.tap(find.byTooltip('Список'));
      await settle(tester);
      update(() => show = false);
      await settle(tester);
      update(() => show = true);
      await settle(tester);
      expect(
        tester.widget<WeekNavigation>(find.byType(WeekNavigation)).week,
        weekStart(DateTime(2035, 6, 15)),
      );
      expect(
        tester
            .widget<SegmentedButton<bool>>(find.byType(SegmentedButton<bool>))
            .selected,
        {false},
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  for (final repeating in [false, true]) {
    testWidgets(
      'compact week list reveals a new task below weekly cards (repeat=$repeating)',
      (tester) async {
        tester.view.physicalSize = const Size(1024, 768);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final workspace = (await tester.runAsync(
          () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
        ))!;
        addTearDown(() => tester.runAsync(workspace.close));
        final week = weekStart(DateTime(2035, 6, 15));
        final date = addCalendarDays(week, repeating ? 2 : 6);
        await tester.runAsync(() async {
          await workspace.saveTask(
            PlanivroTask(
              title: 'Общий результат недели',
              schedule: TaskSchedule.week,
              plannedDate: week,
            ),
          );
          for (var index = 0; index < 20; index++) {
            await workspace.saveTask(
              PlanivroTask(
                title: 'Задача перед новой $index',
                schedule: TaskSchedule.day,
                plannedDate: date,
              ),
            );
          }
        });
        PlanivroTask? reveal;
        late StateSetter update;
        await tester.pumpWidget(
          host(
            Column(
              children: [
                const SizedBox(height: 140),
                Expanded(
                  child: StatefulBuilder(
                    builder: (context, change) {
                      update = change;
                      return TasksView(
                        workspace: workspace,
                        mode: TasksViewMode.week,
                        taskToReveal: reveal,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
        await settle(tester);
        await tester.tap(find.byTooltip('Список'));
        await settle(tester);
        final created = PlanivroTask(
          id: 'week-list-created',
          title: 'Новая карточка в недельном списке',
          schedule: TaskSchedule.day,
          plannedDate: date,
          recurrence: repeating
              ? RecurrenceRule(
                  frequency: RepeatFrequency.daily,
                  until: addCalendarDays(date, 6),
                )
              : const RecurrenceRule(),
        );
        await tester.runAsync(() => workspace.saveTask(created));
        update(() => reveal = created);
        await settle(tester);
        final card = find
            .byKey(const ValueKey('task-card-week-list-created'))
            .first;
        expect(
          find
              .descendant(
                of: card,
                matching: find.text('Новая карточка в недельном списке'),
              )
              .hitTestable(),
          findsOneWidget,
        );
        final actions = find.descendant(
          of: card,
          matching: find.byKey(const ValueKey('task-actions')),
        );
        await tester.tap(actions);
        await settle(tester);
        await tester.tap(find.text('Изменить задачу'));
        await settle(tester);
        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.tap(find.text('Отмена'));
        await settle(tester);
        await tester.tap(
          find.descendant(
            of: card,
            matching: find.byKey(const ValueKey('task-actions')),
          ),
        );
        await settle(tester);
        await tester.tap(find.text('Перенести на день…'));
        await tester.pumpAndSettle();
        expect(find.byType(DatePickerDialog), findsOneWidget);
        Navigator.of(tester.element(find.byType(DatePickerDialog))).pop();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(workspace.flushPendingWrites);
      },
    );
  }
}

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 80));
  });
  await tester.pumpAndSettle();
}
