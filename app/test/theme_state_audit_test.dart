import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_theme.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/tasks/presentation/task_card.dart';
import 'package:planivro/features/tasks/presentation/planning_cover.dart';
import 'package:planivro/shared/ui/appearance_catalog.dart';
import 'package:planivro/shared/ui/planivro_theme_tokens.dart';
import 'package:planivro/shared/ui/sidebar_surface.dart';

void main() {
  testWidgets(
    'all 28 modes have themed chrome, explicit states and character-free covers',
    (tester) async {
      final workspace = (await tester.runAsync(
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(workspace.close);
      });
      final active = PlanivroTask(id: 'active', title: 'Активная задача');
      final done = PlanivroTask(
        id: 'done',
        title: 'Завершённая задача',
        completed: true,
      );
      final controls = <Color>{};
      for (final appearance in appearances) {
        for (final dark in [false, true]) {
          final theme = planivroTheme(dark: dark, appearanceId: appearance.id);
          final tokens = theme.extension<PlanivroThemeTokens>()!;
          controls.add(theme.colorScheme.primaryContainer);
          final luminances = [
            tokens.completedSurface.computeLuminance(),
            tokens.completedInk.computeLuminance(),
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
          expect(
            tester
                .widget<Material>(
                  find.byKey(const ValueKey('task-card-active')),
                )
                .color,
            isNot(
              tester
                  .widget<Material>(
                    find.byKey(const ValueKey('task-card-done')),
                  )
                  .color,
            ),
            reason: '${appearance.id}/$dark',
          );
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
            tokens.glass ? findsOneWidget : findsNothing,
          );
          expect(tester.takeException(), isNull);
        }
      }
      expect(
        controls.length,
        28,
        reason: 'Each light/dark appearance must supply its own control selection surface',
      );
    },
  );
}
