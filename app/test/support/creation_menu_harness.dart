import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'workspace_harness.dart';

Finder get globalCreateButton =>
    find.byKey(const ValueKey('global-create-button'));

Future<void> chooseCreationAction(WidgetTester tester, String actionKey) async {
  final action = find.byKey(ValueKey(actionKey));
  if (action.hitTestable().evaluate().isEmpty) {
    await tester.ensureVisible(globalCreateButton);
    await tester.tap(globalCreateButton);
    await tester.pumpAndSettle();
  }
  expect(action.hitTestable(), findsOneWidget);
  await tester.tap(action);
  await tester.pump();
}

Future<void> createTaskFromMenu(WidgetTester tester) =>
    chooseCreationAction(tester, 'create-task-action');

Future<void> createNoteFromMenu(WidgetTester tester) async {
  await chooseCreationAction(tester, 'create-note-action');
  await waitForWorkspaceUI(
    tester,
    () => find
        .byKey(const ValueKey('create-note-action'))
        .hitTestable()
        .evaluate()
        .isEmpty,
    description: 'creation menu dismissed after note action',
  );
}
