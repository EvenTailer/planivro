import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter_localizations/flutter_localizations.dart'
    as localization;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/tasks/domain/calendar_bounds.dart';
import 'package:planivro/features/tasks/domain/task_validation.dart';
import 'package:planivro/features/tasks/presentation/task_card.dart';
import 'package:planivro/features/tasks/presentation/task_dialog.dart';
import 'package:planivro/features/tasks/presentation/task_repeat_dialog.dart';
import 'package:planivro/features/tasks/presentation/week_navigation.dart';
import 'package:planivro/features/tasks/presentation/week_board.dart';
import 'package:planivro/features/tasks/presentation/week_list.dart';

import 'support/workspace_harness.dart';

Widget calendarHost(Widget child) => MaterialApp(
  locale: const Locale('ru'),
  supportedLocales: const [Locale('ru')],
  localizationsDelegates: const [
    GlobalMaterialLocalizations.delegate,
    localization.GlobalWidgetsLocalizations.delegate,
    cupertino.GlobalCupertinoLocalizations.delegate,
  ],
  home: Scaffold(body: child),
);

Future<void> closeCalendar(WidgetTester tester, DateTime expected) async {
  final dialog = tester.widget<DatePickerDialog>(find.byType(DatePickerDialog));
  expect(dialog.initialDate, expected);
  expect(dialog.initialEntryMode, DatePickerEntryMode.calendar);
  expect(dialog.lastDate, lastSupportedDate);
  expect(tester.takeException(), isNull);
  Navigator.of(tester.element(find.byType(DatePickerDialog))).pop();
  await tester.pumpAndSettle();
}

void main() {
  test(
    'persisted task dates accept calendar bounds and reject years outside them',
    () async {
      for (final date in [firstSupportedDate, lastSupportedDate]) {
        final task = validateTask(
          PlanivroTask(
            title: 'Дата',
            schedule: TaskSchedule.day,
            plannedDate: date,
          ),
          listIds: [],
          noteIds: [],
        );
        expect(task.plannedDate, date);
      }
      expect(weekStart(firstSupportedDate), firstSupportedDate);
      for (final date in [DateTime(0, 12, 31), DateTime(10000)]) {
        expect(
          () => validateTask(
            PlanivroTask(title: 'Дата', plannedDate: date),
            listIds: [],
            noteIds: [],
          ),
          throwsArgumentError,
        );
        expect(
          () => validateTask(
            PlanivroTask(
              title: 'Повтор',
              schedule: TaskSchedule.day,
              plannedDate: DateTime(2026),
              recurrence: RecurrenceRule(
                frequency: RepeatFrequency.daily,
                until: date,
              ),
            ),
            listIds: [],
            noteIds: [],
          ),
          throwsArgumentError,
        );
      }
      final workspace = await WorkspaceFactory.withDatabase(
        PlanivroDatabase.memory(),
      );
      addTearDown(workspace.close);
      final task = PlanivroTask(
        title: 'Перенос',
        schedule: TaskSchedule.day,
        plannedDate: DateTime(2200),
      );
      await workspace.saveTask(task);
      final occurrence = workspace
          .occurrences(DateTime(2200), DateTime(2200))
          .single;
      await expectLater(
        workspace.moveOccurrence(occurrence, DateTime(10000)),
        throwsArgumentError,
      );
      expect(workspace.tasks.single.plannedDate, DateTime(2200));
      expect(workspace.pendingChangesCount, 1);
    },
  );

  testWidgets(
    'last supported week offers only valid add and drop targets in board and list',
    (tester) async {
      tester.view.physicalSize = const Size(2000, 1100);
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
      final week = weekStart(lastSupportedDate);
      final days = supportedWeekDays(week);
      expect(days, hasLength(5));
      expect(supportedWeekDays(DateTime(2026, 12, 7)), hasLength(7));
      await tester.runAsync(
        () => workspace.saveTask(
          PlanivroTask(
            title: 'Крайняя задача',
            schedule: TaskSchedule.day,
            plannedDate: lastSupportedDate,
          ),
        ),
      );
      final added = <DateTime>[];
      await tester.pumpWidget(
        calendarHost(
          WeekBoard(
            workspace: workspace,
            week: week,
            items: workspace.occurrences(week, lastSupportedDate),
            onAdd: (date) => added.add(date!),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final date in days) {
        final column = find.byKey(ValueKey('board-${dateKey(date)}'));
        expect(
          find
              .descendant(
                of: column,
                matching: find.byType(DragTarget<TaskOccurrence>),
              )
              .first,
          findsOneWidget,
        );
        await tester.tap(find.byKey(ValueKey('add-${dateKey(date)}')));
      }
      expect(added, days);
      for (final offset in [1, 2]) {
        final invalid = addCalendarDays(lastSupportedDate, offset);
        expect(find.byKey(ValueKey('board-${dateKey(invalid)}')), findsNothing);
        expect(find.byKey(ValueKey('add-${dateKey(invalid)}')), findsNothing);
      }
      final destination = find.byKey(ValueKey('board-${dateKey(week)}'));
      Future<void> dragToFirstDay(Finder source) async {
        final gesture = await tester.startGesture(tester.getCenter(source));
        await tester.pump(const Duration(milliseconds: 1100));
        await gesture.moveBy(const Offset(-24, 0));
        await gesture.moveTo(tester.getCenter(destination));
        await tester.pump();
        await gesture.up();
        await settleWorkspace(tester, workspace);
      }

      await dragToFirstDay(find.text('Крайняя задача'));
      expect(workspace.tasks.single.plannedDate, lastSupportedDate);
      await dragToFirstDay(
        find.byKey(ValueKey('task-status-${workspace.tasks.single.id}')),
      );
      expect(workspace.tasks.single.plannedDate, week);

      added.clear();
      await tester.pumpWidget(
        calendarHost(
          WeekList(
            workspace: workspace,
            week: week,
            items: workspace.occurrences(week, lastSupportedDate),
            onAdd: added.add,
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final date in days) {
        expect(
          find.byKey(ValueKey('week-list-${dateKey(date)}')),
          findsOneWidget,
        );
      }
      final dayButtons = find.widgetWithText(OutlinedButton, 'Добавить');
      expect(dayButtons, findsNWidgets(days.length));
      for (final button in dayButtons.evaluate().toList()) {
        await tester.tap(find.byWidget(button.widget));
      }
      expect(added, days);
      for (final offset in [1, 2]) {
        expect(
          find.byKey(
            ValueKey(
              'week-list-${dateKey(addCalendarDays(lastSupportedDate, offset))}',
            ),
          ),
          findsNothing,
        );
      }
      expect(tester.takeException(), isNull);
    },
  );

  for (final year in [1, 1900, 2200, 9999]) {
    testWidgets('every task calendar opens for the supported year $year', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1400, 1200);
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
      final date = year == 9999 ? lastSupportedDate : DateTime(year, 1, 1);
      final task = PlanivroTask(
        title: 'Сохранённая задача',
        schedule: TaskSchedule.day,
        plannedDate: date,
        recurrence: const RecurrenceRule(frequency: RepeatFrequency.daily),
      );
      await tester.runAsync(() async {
        await workspace.saveTask(task);
        await workspace.saveTaskDraft(
          TaskDraft(
            title: 'Черновик',
            schedule: TaskSchedule.day,
            plannedDate: date,
            recurrence: task.recurrence,
          ),
        );
      });
      await tester.pumpWidget(
        calendarHost(
          Builder(
            builder: (context) => Column(
              children: [
                TextButton(
                  onPressed: () =>
                      showTaskDialog(context, workspace, task: task),
                  child: const Text('Открыть задачу'),
                ),
                WeekNavigation(week: weekStart(date), onChanged: (_) {}),
                TaskCard(
                  workspace: workspace,
                  occurrence: TaskOccurrence(
                    task: task,
                    date: date,
                    originalDate: date,
                    completed: false,
                    key: '${task.id}@${dateKey(date)}',
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Открыть задачу'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(DateFormat('d MMMM yyyy', 'ru').format(date)));
      await tester.pumpAndSettle();
      await closeCalendar(tester, date);
      final repeatButton = find.widgetWithText(OutlinedButton, 'Каждый день');
      await tester.ensureVisible(repeatButton);
      await tester.tap(repeatButton);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(SwitchListTile, 'Дата окончания'));
      await tester.pumpAndSettle();
      final until = find.descendant(
        of: find.byType(TaskRepeatDialog),
        matching: find.textContaining('Повторять до'),
      );
      await tester.ensureVisible(until);
      await tester.tap(until);
      await tester.pumpAndSettle();
      await closeCalendar(
        tester,
        clampToSupportedDate(addCalendarDays(date, 30)),
      );
      Navigator.of(tester.element(find.byType(TaskRepeatDialog))).pop();
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.text('Изменить задачу'))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Выбрать неделю'));
      await tester.pumpAndSettle();
      await closeCalendar(tester, weekStart(date));

      await tester.tap(find.byKey(const ValueKey('task-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Перенести на день…'));
      await tester.pumpAndSettle();
      await closeCalendar(tester, date);
      expect(tester.takeException(), isNull);
    });
  }
}
