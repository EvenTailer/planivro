import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/app/planivro_theme.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/settings/presentation/settings_controller.dart';
import 'package:planivro/features/settings/presentation/settings_dialog.dart';
import 'package:planivro/features/settings/presentation/appearance_gallery.dart';
import 'package:planivro/features/tasks/domain/task_query.dart';
import 'package:planivro/features/tasks/presentation/task_card.dart';
import 'package:planivro/shared/ui/planivro_theme_tokens.dart';

import 'support/workspace_harness.dart';

void main() {
  testWidgets(
    'fresh workspace shows active and completed tasks, with a softly highlighted today header',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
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
      final today = dateOnly(DateTime.now());
      await tester.runAsync(() async {
        await workspace.saveTask(
          PlanivroTask(
            title: 'Нужно сделать',
            schedule: TaskSchedule.day,
            plannedDate: today,
          ),
        );
        await workspace.saveTask(
          PlanivroTask(
            title: 'Уже готово',
            schedule: TaskSchedule.day,
            plannedDate: today,
            completed: true,
          ),
        );
      });
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await settleWorkspace(tester, workspace);
      expect(find.text('Нужно сделать'), findsOneWidget);
      expect(find.text('Уже готово'), findsOneWidget);
      expect(find.text('В работе'), findsOneWidget);
      expect(find.text('Выполнено'), findsOneWidget);
      expect(find.text('Сегодня · задач: 2'), findsOneWidget);
      final header = find.byKey(ValueKey('day-header-${dateKey(today)}'));
      final decoration =
          tester.widget<DecoratedBox>(header).decoration as BoxDecoration;
      expect(
        decoration.color,
        PlanivroThemeTokens.of(tester.element(header)).softAccent,
      );
      final column = tester.widget<AnimatedContainer>(
        find
            .ancestor(of: header, matching: find.byType(AnimatedContainer))
            .first,
      );
      expect((column.decoration as BoxDecoration).border, isNull);
      expect(
        tester.getRect(find.byType(TaskCard).first).top -
            tester.getRect(header).bottom,
        greaterThanOrEqualTo(16),
      );
      expect(const TaskQuery().status, TaskStatusFilter.all);
      expect(const TaskQuery().activeFilters, 0);
      expect(const TaskQuery(status: TaskStatusFilter.active).activeFilters, 1);
    },
  );

  testWidgets(
    'theme accordion starts closed and keeps later settings accessible',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final settings = SettingsController();
      addTearDown(settings.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: planivroTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () =>
                    showSettingsDialog(context, settings, onProfile: () {}),
                child: const Text('Открыть настройки'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Открыть настройки'));
      await tester.pumpAndSettle();
      expect(find.byType(AppearanceGallery), findsNothing);
      expect(find.text('Аккаунт и безопасность').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Коллекция настроений'));
      await tester.pumpAndSettle();
      expect(find.byType(AppearanceGallery), findsOneWidget);
      expect(
        tester
            .getSize(find.byKey(const ValueKey('appearance-gallery-scroll')))
            .height,
        lessThanOrEqualTo(380),
      );
      await tester.tap(find.text('Коллекция настроений'));
      await tester.pumpAndSettle();
      expect(find.byType(AppearanceGallery), findsNothing);
      expect(find.text('Аккаунт и безопасность').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
