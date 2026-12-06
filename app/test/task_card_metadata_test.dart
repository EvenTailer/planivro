import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/features/tasks/presentation/task_card.dart';

void main() {
  for (final scale in [1.0, 2.0]) {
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
