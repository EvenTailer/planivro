import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/app/workspace/account_workspace_controller.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/app/workspace/workspace_sync_controller.dart';
import 'package:planivro/core/database/planivro_database.dart';

import 'support/auth_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('background and retry exchanges stay serialized and empty pulls do not refresh content', () async {
    Completer<void>? response;
    var started = Completer<void>();
    final account = authController(
      FakeAuthTransport((call) async {
        if (call.path == 'auth/login') return authLoginResponse();
        if (call.path.startsWith('sync/changes')) {
          if (!started.isCompleted) started.complete();
          await response?.future;
          return {'changes': [], 'nextCursor': 'cursor', 'hasMore': false};
        }
        return {};
      }),
      FakeAccountVault(),
    );
    final workspaces = AccountWorkspaceController(
      account: account,
      openWorkspace: (id) => WorkspaceFactory.withDatabase(
        PlanivroDatabase.memory(),
        accountId: id,
      ),
    );
    await workspaces.initialize();
    await account.login('test@example.com', 'test password');
    await workspaces.retry();
    final sync = WorkspaceSyncController(account, workspaces)..start();
    var refreshes = 0;
    workspaces.workspace!.addListener(() => refreshes++);
    try {
      response = Completer<void>();
      final background = sync.synchronize();
      await started.future;
      expect(sync.busy, isTrue);
      response.complete();
      response = null;
      await background;
      expect(refreshes, 0);
      started = Completer<void>();
      response = Completer<void>();
      final manual = sync.synchronize();
      await started.future;
      expect(sync.busy, isTrue);
      response.complete();
      response = null;
      await manual;
      expect(sync.busy, isFalse);
      expect(sync.error, isNull);
    } finally {
      if (response != null && !response.isCompleted) response.complete();
      sync.dispose();
      await workspaces.close();
      workspaces.dispose();
      account.dispose();
    }
  });
}
