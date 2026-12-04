import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter_localizations/flutter_localizations.dart'
    as localization;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_theme.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/core/database/workspace_controller.dart';
import 'package:planivro/features/tasks/presentation/tasks_view.dart';
import 'package:planivro/features/tasks/presentation/week_navigation.dart';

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
      await tester.tap(find.text('Выбрать неделю'));
      await settle(tester);
      await tester.enterText(
        find.descendant(
          of: find.byType(DatePickerDialog),
          matching: find.byType(TextField),
        ),
        '15.06.2035',
      );
      await tester.tap(find.text('Показать неделю'));
      await settle(tester);
      expect(selected, weekStart(DateTime(2035, 6, 15)));
      await tester.tap(find.byTooltip('Следующая неделя'));
      await settle(tester);
      expect(selected, addCalendarDays(weekStart(DateTime(2035, 6, 15)), 7));
      await tester.tap(find.byTooltip('Предыдущая неделя'));
      await settle(tester);
      expect(selected, weekStart(DateTime(2035, 6, 15)));
      await tester.tap(find.text('Эта неделя'));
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
        () => WorkspaceController.withDatabase(PlanivroDatabase.memory()),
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
        find.descendant(of: card, matching: find.text('Изменить')),
      );
      await settle(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
      debugPrint('navigation fixture: edit works');
      await tester.tap(find.text('Отмена'));
      await settle(tester);
      await tester.tap(
        find.descendant(of: card, matching: find.text('Перенести')),
      );
      await settle(tester);
      expect(find.text('На другой день…'), findsOneWidget);
      expect(tester.takeException(), isNull);
      debugPrint('navigation fixture: close');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(workspace.flushPendingWrites);
      debugPrint('navigation fixture: complete');
    },
  );

  testWidgets(
    'week and list view survive leaving and returning to the section',
    (tester) async {
      final workspace = (await tester.runAsync(
        () => WorkspaceController.withDatabase(PlanivroDatabase.memory()),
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
      await tester.tap(find.text('Выбрать неделю'));
      await settle(tester);
      await tester.enterText(
        find.descendant(
          of: find.byType(DatePickerDialog),
          matching: find.byType(TextField),
        ),
        '15.06.2035',
      );
      await tester.tap(find.text('Показать неделю'));
      await settle(tester);
      await tester.tap(find.text('Список'));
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
          () => WorkspaceController.withDatabase(PlanivroDatabase.memory()),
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
        await tester.tap(find.text('Список'));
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
        expect(
          find
              .descendant(of: card, matching: find.text('Изменить'))
              .hitTestable(),
          findsOneWidget,
        );
        expect(
          find
              .descendant(of: card, matching: find.text('Перенести'))
              .hitTestable(),
          findsOneWidget,
        );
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
