import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/features/tasks/presentation/task_card.dart';
import 'package:planivro/features/tasks/presentation/week_board.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ru'));
  for (final scale in [1.0, 2.0]) {
    testWidgets(
      'weekly column keeps card controls reachable with a long title at scale $scale',
      (tester) async {
        tester.view.physicalSize = const Size(600, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final workspace = (await tester.runAsync(
          () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
        ))!;
        addTearDown(() => tester.runAsync(workspace.close));
        late PlanivroTask task;
        await tester.runAsync(() async {
          await workspace.saveList(name: List.filled(80, 'Ш').join());
          final note = PlanivroNote(title: 'Сценарий');
          await workspace.saveNote(note);
          task = PlanivroTask(
            title: List.filled(30, 'Важное').join(' '),
            listId: workspace.lists.single.id,
            noteId: note.id,
            priority: TaskPriority.high,
            schedule: TaskSchedule.day,
            plannedDate: dateOnly(DateTime.now()),
          );
          await workspace.saveTask(task);
        });
        String? openedNote;
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: WeekBoard(
                    week: weekStart(DateTime.now()),
                    workspace: workspace,
                    items: workspace.occurrences(
                      weekStart(DateTime.now()),
                      addCalendarDays(weekStart(DateTime.now()), 6),
                    ),
                    onAdd: (_) {},
                    onOpenNote: (id) => openedNote = id,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byTooltip(task.title), findsOneWidget);
        expect(
          find.byKey(const ValueKey('task-actions')).hitTestable(),
          findsOneWidget,
        );
        // Enlarged labels can extend below the column viewport; scroll the
        // existing day list rather than introducing a nested card scroller.
        await tester.ensureVisible(find.widgetWithText(TextButton, 'Заметка'));
        await tester.pumpAndSettle();
        expect(
          find.widgetWithText(TextButton, 'Заметка').hitTestable(),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(TaskCard),
            matching: find.byType(SingleChildScrollView),
          ),
          findsNothing,
        );
        await tester.tap(find.widgetWithText(TextButton, 'Заметка'));
        expect(openedNote, task.noteId);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets('long list name fits a narrow task card at text scale $scale', (
      tester,
    ) async {
      final workspace = (await tester.runAsync(
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() => tester.runAsync(workspace.close));
      final name = List.filled(80, 'Ш').join();
      late PlanivroTask task;
      await tester.runAsync(() async {
        await workspace.saveList(name: name);
        task = PlanivroTask(
          title: 'Проверка',
          listId: workspace.lists.single.id,
        );
        await workspace.saveTask(task);
      });
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 220,
                  child: TaskCard(
                    occurrence: TaskOccurrence(
                      task: task,
                      date: null,
                      completed: false,
                      key: task.id,
                    ),
                    workspace: workspace,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final label = find.text(name);
      expect(label, findsOneWidget);
      expect(find.byTooltip(name), findsOneWidget);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: label, matching: find.byType(RichText)),
      );
      expect(paragraph.didExceedMaxLines, isTrue);
      expect(
        tester.getRect(label).right,
        lessThanOrEqualTo(tester.getRect(find.byType(TaskCard)).right),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
