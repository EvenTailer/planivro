import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/app/workspace/workspace_controller.dart';

/// Drives a database/flush Future across real and fake clocks with a time bound.
/// Await guarded WidgetTester actions before calling this helper.
Future<T> pumpWorkspaceOperation<T>(
  WidgetTester tester,
  Future<T> Function() operation,
) async {
  var complete = false;
  T? value;
  Object? failure;
  StackTrace? failureStack;
  await tester.runAsync(() async {
    Future<T>.sync(operation).then(
      (result) {
        value = result;
        complete = true;
      },
      onError: (Object error, StackTrace stack) {
        failure = error;
        failureStack = stack;
        complete = true;
      },
    );
  });
  final elapsed = Stopwatch()..start();
  while (!complete && elapsed.elapsed < const Duration(seconds: 5)) {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
  }
  if (!complete) {
    throw TimeoutException('Workspace operation did not finish in 5 seconds');
  }
  if (failure != null) Error.throwWithStackTrace(failure!, failureStack!);
  return value as T;
}

Future<void> flushWorkspace(
  WidgetTester tester,
  WorkspaceController workspace,
) => pumpWorkspaceOperation(tester, workspace.flushPendingWrites);

Future<void> settleWorkspace(
  WidgetTester tester,
  WorkspaceController workspace,
) async {
  await tester.pump();
  await flushWorkspace(tester, workspace);
  await tester.pumpAndSettle();
  await flushWorkspace(tester, workspace);
  await tester.pump();
}

Future<void> waitForWorkspaceUI(
  WidgetTester tester,
  bool Function() ready, {
  String description = 'workspace UI',
}) async {
  final elapsed = Stopwatch()..start();
  do {
    await tester.pump(const Duration(milliseconds: 16));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    if (ready()) return;
  } while (elapsed.elapsed < const Duration(seconds: 5));
  throw TimeoutException('Timed out waiting for $description');
}
