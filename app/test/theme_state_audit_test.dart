import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_theme.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/tasks/presentation/task_card.dart';
import 'package:planivro/features/tasks/presentation/task_priority_ui.dart';
import 'package:planivro/features/tasks/presentation/planning_cover.dart';
import 'package:planivro/shared/ui/appearance_catalog.dart';
import 'package:planivro/shared/ui/planivro_theme_tokens.dart';
import 'package:planivro/shared/ui/sidebar_surface.dart';

void main() {
  testWidgets(
    'all 28 modes have themed chrome, explicit states and calm card bodies and palette-specific status headers',
    (tester) async {
      final workspace = (await tester.runAsync(
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(workspace.close);
      });
      final active = PlanivroTask(
        id: 'active',
        title: 'Активная задача',
        priority: TaskPriority.high,
      );
      final done = PlanivroTask(
        id: 'done',
        title: 'Завершённая задача',
        completed: true,
      );
      final controls = <Color>{};
      final completionColors = <Color>{};
      for (final appearance in appearances) {
        for (final dark in [false, true]) {
          final theme = planivroTheme(dark: dark, appearanceId: appearance.id);
          final tokens = theme.extension<PlanivroThemeTokens>()!;
          controls.add(theme.colorScheme.primaryContainer);
          completionColors.add(tokens.completionAccent);
          for (final pair in [
            (tokens.softAccent, tokens.softAccentInk),
            (tokens.softCompletion, tokens.softCompletionInk),
          ]) {
            expect(pair.$1.a, lessThan(1));
            final levels = [
              Color.alphaBlend(pair.$1, tokens.taskSurface).computeLuminance(),
              pair.$2.computeLuminance(),
            ]..sort();
            expect(
              (levels.last + .05) / (levels.first + .05),
              greaterThanOrEqualTo(4.5),
              reason: '${appearance.id}/$dark',
            );
          }
          final luminances = [
            tokens.taskSurface.computeLuminance(),
            tokens.taskInk.computeLuminance(),
          ]..sort();
          expect(
            (luminances.last + .05) / (luminances.first + .05),
            greaterThanOrEqualTo(4.5),
            reason: '${appearance.id}/$dark',
          );
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: ListView(
                  children: [
                    const SizedBox(
                      height: 120,
                      child: SidebarSurface(child: Text('Боковая панель')),
                    ),
                    const PlanningCover(
                      title: 'Моя неделя',
                      subtitle: 'Спокойная обложка',
                    ),
                    TaskCard(
                      occurrence: TaskOccurrence(
                        task: active,
                        date: null,
                        completed: false,
                        key: 'active',
                      ),
                      workspace: workspace,
                    ),
                    TaskCard(
                      occurrence: TaskOccurrence(
                        task: done,
                        date: null,
                        completed: true,
                        key: 'done',
                      ),
                      workspace: workspace,
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final priorityContext = tester.element(find.byType(TaskCard).first);
          final priorityColors = <Color>{};
          for (final priority in [
            TaskPriority.low,
            TaskPriority.medium,
            TaskPriority.high,
          ]) {
            final color = priorityColor(priority, priorityContext);
            priorityColors.add(color);
            final levels = [
              color.computeLuminance(),
              Color.alphaBlend(
                color.withValues(alpha: .10),
                tokens.taskSurface,
              ).computeLuminance(),
            ]..sort();
            expect(
              (levels.last + .05) / (levels.first + .05),
              greaterThanOrEqualTo(4.5),
              reason: '${appearance.id}/$dark/$priority',
            );
          }
          expect(priorityColors.length, 3);
          expect(find.byKey(const ValueKey('priority-high')), findsOneWidget);
          final activeBody = tester
              .widget<Material>(find.byKey(const ValueKey('task-card-active')))
              .color;
          final doneBody = tester
              .widget<Material>(find.byKey(const ValueKey('task-card-done')))
              .color;
          expect(
            activeBody,
            doneBody,
            reason: 'Only the header carries completion color',
          );
          final activeHeader =
              tester
                      .widget<Container>(
                        find.byKey(const ValueKey('task-status-active')),
                      )
                      .decoration
                  as BoxDecoration;
          final doneHeader =
              tester
                      .widget<Container>(
                        find.byKey(const ValueKey('task-status-done')),
                      )
                      .decoration
                  as BoxDecoration;
          expect(doneHeader.color, tokens.softCompletion);
          expect(activeHeader.color, isNot(doneHeader.color));
          expect(find.text('Выполнено'), findsOneWidget);
          expect(find.text('В работе'), findsOneWidget);
          expect(tokens.sidebarSurface, isNot(theme.colorScheme.surface));
          final stopLuminance = tokens.coverEnd.computeLuminance();
          expect(1.05 / (stopLuminance + .05), greaterThanOrEqualTo(4.5));
          expect(
            find.descendant(
              of: find.byType(PlanningCover),
              matching: find.byType(Image),
            ),
            appearance.imageAsset == null ? findsNothing : findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        }
      }
      expect(
        completionColors.length,
        14,
        reason: "Each theme has an individually chosen completion color",
      );
      expect(
        controls.length,
        28,
        reason: 'Each light/dark appearance must supply its own control selection surface',
      );
    },
  );
}
