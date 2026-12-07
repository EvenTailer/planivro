import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/app/planivro_theme.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/tasks/presentation/week_board.dart';
import 'package:planivro/features/tasks/presentation/week_list.dart';

import 'support/workspace_harness.dart';
import 'support/board_navigation_harness.dart';

void main() {
  test('both themes keep essential text and primary actions readable', () {
    double contrast(Color a, Color b) {
      final first = a.computeLuminance();
      final second = b.computeLuminance();
      return first > second
          ? (first + .05) / (second + .05)
          : (second + .05) / (first + .05);
    }

    for (final dark in [false, true]) {
      final theme = planivroTheme(dark: dark);
      final scheme = theme.colorScheme;
      for (final surface in [
        scheme.surface,
        scheme.surfaceContainerLowest,
        scheme.surfaceContainerLow,
      ]) {
        expect(contrast(scheme.onSurface, surface), greaterThanOrEqualTo(4.5));
        expect(
          contrast(scheme.onSurfaceVariant, surface),
          greaterThanOrEqualTo(4.5),
        );
      }
      expect(
        contrast(scheme.primary, scheme.onPrimary),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  testWidgets(
    'phone starts with readable agenda and remembers explicit board',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = (await tester.runAsync(
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(workspace.close);
      });
      await tester.runAsync(
        () => workspace.saveTask(
          PlanivroTask(
            title: 'Подготовить сценарий и собрать материалы для съёмки',
            schedule: TaskSchedule.day,
            plannedDate: weekStart(DateTime.now()),
          ),
        ),
      );
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await settleWorkspace(tester, workspace);
      expect(find.byType(WeekList), findsOneWidget);
      expect(find.byType(WeekBoard), findsNothing);
      final title = find.text(workspace.tasks.single.title);
      expect(title.hitTestable(), findsOneWidget);
      expect(tester.getRect(title).right, lessThanOrEqualTo(390));
      final add = find.byKey(const ValueKey('global-create-button'));
      expect(tester.getSize(add).shortestSide, greaterThanOrEqualTo(44));

      await tester.tap(find.byTooltip('Канбан'));
      await tester.pumpAndSettle();
      expect(find.byType(WeekBoard), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('toggle-sidebar')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Сегодня'));
      await settleWorkspace(tester, workspace);
      await tester.tap(find.byKey(const ValueKey('toggle-sidebar')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Неделя'));
      await settleWorkspace(tester, workspace);
      expect(find.byType(WeekBoard), findsOneWidget);
      await showBoardStart(tester);
      expect(title.hitTestable(), findsOneWidget);

      tester.view.physicalSize = const Size(1440, 900);
      await tester.pumpAndSettle();
      expect(find.byType(WeekBoard), findsOneWidget);
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      expect(find.byType(WeekBoard), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
