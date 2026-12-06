import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/workspace/workspace_controller.dart';

import 'workspace_harness.dart';
import 'creation_menu_harness.dart';
import 'board_navigation_harness.dart';

Finder get taskModalTitle => find.byKey(const ValueKey('task-dialog-title'));

Future<void> openTaskModal(WidgetTester tester, {Finder? trigger}) async {
  if (trigger != null) {
    if (trigger.evaluate().isEmpty) await showBoardStart(tester);
    await tester.ensureVisible(trigger);
    await tester.pumpAndSettle();
  }
  if (trigger == null) {
    await createTaskFromMenu(tester);
  } else {
    await tester.tap(trigger);
  }
  await waitForWorkspaceUI(
    tester,
    () => taskModalTitle.evaluate().isNotEmpty,
    description: 'task editor opened',
  );
  await tester.pumpAndSettle();
}

Future<void> enterTaskModalTitle(
  WidgetTester tester,
  WorkspaceController workspace,
  String text,
) async {
  await tester.enterText(taskModalTitle, text);
  await flushWorkspace(tester, workspace);
  await tester.pump();
}

Future<void> closeTaskModal(
  WidgetTester tester,
  WorkspaceController workspace,
) async {
  await tester.tap(find.byTooltip('Закрыть'));
  await waitForWorkspaceUI(
    tester,
    () => taskModalTitle.evaluate().isEmpty,
    description: 'task editor closed after draft flush',
  );
  await settleWorkspace(tester, workspace);
}

Future<void> submitTaskModal(
  WidgetTester tester,
  WorkspaceController workspace,
  int expectedCount,
) async {
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await waitForWorkspaceUI(
    tester,
    () =>
        workspace.tasks.length == expectedCount &&
        taskModalTitle.evaluate().isEmpty,
    description: 'task committed and editor closed',
  );
  await settleWorkspace(tester, workspace);
}
