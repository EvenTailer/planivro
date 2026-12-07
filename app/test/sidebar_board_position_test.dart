import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/tasks/presentation/week_board.dart';

import 'support/workspace_harness.dart';

void main() {
  testWidgets(
    'sidebar hide/restore preserves weekend, middle and Monday board positions',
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
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await settleWorkspace(tester, workspace);
      final bar = find.descendant(
        of: find.byType(WeekBoard),
        matching: find.byType(Scrollbar),
      );
      final scroll = tester.widget<Scrollbar>(bar).controller!;
      for (final fraction in [1.0, .5, 0.0]) {
        scroll.jumpTo(scroll.position.maxScrollExtent * fraction);
        await tester.pumpAndSettle();
        // Lazy slivers refine their extent after building the last columns.
        final original = scroll.offset;
        await tester.tap(find.byKey(const ValueKey('toggle-sidebar')));
        await tester.pumpAndSettle();
        if (fraction == 1) {
          expect(scroll.offset, closeTo(scroll.position.maxScrollExtent, 1));
        }
        await tester.tap(find.byKey(const ValueKey('toggle-sidebar')));
        await tester.pumpAndSettle();
        expect(
          scroll.offset,
          closeTo(original, 1),
          reason: 'board anchor $fraction',
        );
        expect(tester.takeException(), isNull);
      }
    },
  );
}
