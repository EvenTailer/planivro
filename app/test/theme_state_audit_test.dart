import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_theme.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/tasks/presentation/board_task_card.dart';
import 'package:planivro/features/tasks/presentation/task_card.dart';
import 'package:planivro/features/tasks/presentation/task_priority_ui.dart';
import 'package:planivro/features/tasks/presentation/planning_cover.dart';
import 'package:planivro/shared/ui/appearance_catalog.dart';
import 'package:planivro/shared/ui/planivro_theme_tokens.dart';
import 'package:planivro/shared/ui/sidebar_surface.dart';

void main() {
  testWidgets('drag highlights stay legible in all light and dark themes', (
    tester,
  ) async {
    final workspace = (await tester.runAsync(
      () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
    ))!;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(workspace.close);
    });
    final occurrence = TaskOccurrence(
      task: PlanivroTask(id: 'moving', title: 'Перенести задачу'),
      date: null,
      completed: false,
      key: 'moving',
    );
    final colors = <Color>{};
    for (final appearance in appearances) {
      for (final dark in [false, true]) {
        final theme = planivroTheme(dark: dark, appearanceId: appearance.id);
        final tokens = theme.extension<PlanivroThemeTokens>()!;
        final mode = '${appearance.id}/$dark';
        colors.add(tokens.dragAccent);
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 280,
                  child: BoardTaskCard(
                    occurrence: occurrence,
                    workspace: workspace,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final gesture = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey('task-status-moving'))),
          kind: PointerDeviceKind.mouse,
        );
        await gesture.moveBy(const Offset(24, 0));
        await tester.pumpAndSettle();
        final source = tester.widget<DecoratedBox>(
          find.byKey(const ValueKey('task-drag-source')),
        );
        final decoration = source.decoration as BoxDecoration;
        final line = (decoration.border! as Border).bottom.color;
        final tint = decoration.color!;
        final preview = tester.widget<Material>(
          find.descendant(
            of: find.byKey(const ValueKey('task-drag-preview')),
            matching: find.byKey(const ValueKey('task-card-moving')),
          ),
        );
        expect(line, tokens.dragAccent, reason: mode);
        expect((preview.shape! as RoundedRectangleBorder).side.color, line);
        expect(
          _contrast(line, preview.color!),
          greaterThanOrEqualTo(3),
          reason: mode,
        );
        expect(
          _contrast(line, theme.colorScheme.primaryContainer),
          greaterThanOrEqualTo(3),
          reason: mode,
        );

        for (final wallpaper in [Colors.black, Colors.white]) {
          final column = Color.alphaBlend(
            tokens.columnSurface.withValues(
              alpha: tokens.imageAsset == null ? 1 : (tokens.glass ? .48 : .76),
            ),
            wallpaper,
          );
          final body = Color.alphaBlend(
            tokens.taskSurface.withValues(alpha: tokens.glass ? .88 : .94),
            column,
          );
          expect(_contrast(line, body), greaterThanOrEqualTo(3), reason: mode);
          for (final (header, ink) in [
            for (final surface in tokens.cardSurfaces)
              (surface.withValues(alpha: .65), tokens.taskInk),
            (tokens.softCompletion, tokens.softCompletionInk),
          ]) {
            final highlighted = Color.alphaBlend(
              tint,
              Color.alphaBlend(header, body),
            );
            expect(
              _contrast(line, highlighted),
              greaterThanOrEqualTo(3),
              reason: mode,
            );
            expect(
              _contrast(Color.alphaBlend(tint, ink), highlighted),
              greaterThanOrEqualTo(4.5),
              reason: mode,
            );
          }
        }
        await gesture.cancel();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    }
    expect(colors, hasLength(appearances.length * 2));
  });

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
              prioritySurface(priority, priorityContext).computeLuminance(),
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

double _contrast(Color first, Color second) {
  final luminances = [first.computeLuminance(), second.computeLuminance()]
    ..sort();
  return (luminances.last + .05) / (luminances.first + .05);
}
