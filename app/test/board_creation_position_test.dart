import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/tasks/presentation/week_board.dart';

import 'support/task_modal_harness.dart';
import 'support/workspace_harness.dart';

void main() {
  testWidgets(
    'creating in a visible Tuesday preserves horizontal position after refresh',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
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
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await settleWorkspace(tester, workspace);
      final scrollbar = find.descendant(
        of: find.byType(WeekBoard),
        matching: find.byType(Scrollbar),
      );
      final scroll = tester.widget<Scrollbar>(scrollbar).controller!;
      scroll.jumpTo(0);
      await tester.pumpAndSettle();
      final tuesday = addCalendarDays(weekStart(DateTime.now()), 1);
      final before = scroll.offset;
      final add = find.byKey(ValueKey('add-${dateKey(tuesday)}'));
      expect(add.hitTestable(), findsOneWidget);
      await tester.tap(add);
      await waitForWorkspaceUI(
        tester,
        () => taskModalTitle.evaluate().isNotEmpty,
      );
      await tester.pumpAndSettle();
      await enterTaskModalTitle(tester, workspace, 'Задача на видимый вторник');
      await submitTaskModal(tester, workspace, 1);
      expect(scroll.offset, closeTo(before, .5));
      expect(
        find.text('Задача на видимый вторник').hitTestable(),
        findsOneWidget,
      );
      await pumpWorkspaceOperation(tester, workspace.refresh);
      await tester.pumpAndSettle();
      expect(scroll.offset, closeTo(before, .5));
      expect(tester.takeException(), isNull);
    },
  );
}
