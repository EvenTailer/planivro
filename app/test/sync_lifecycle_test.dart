import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/app/workspace/account_workspace_controller.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/app/workspace/workspace_sync_controller.dart';
import 'package:planivro/core/database/planivro_database.dart';

import 'support/auth_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('logout during a pull retires synchronization before closing the database and cannot populate the next account', () async {
    final pullStarted = Completer<void>();
    final pullResponse = Completer<Map<String, dynamic>>();
    var userId = 'first';
    var hold = true;
    final transport = FakeAuthTransport((call) {
      if (call.path == 'auth/login') return authLoginResponse(id: userId);
      if (call.path.startsWith('sync/changes')) {
        if (hold) {
          if (!pullStarted.isCompleted) pullStarted.complete();
          return pullResponse.future;
        }
        return {
          'changes': [],
          'nextCursor': 'new-account-cursor',
          'hasMore': false,
        };
      }
      return <String, dynamic>{};
    });
    final account = authController(transport, FakeAccountVault());
    final workspaces = AccountWorkspaceController(
      account: account,
      openWorkspace: (id) => WorkspaceFactory.withDatabase(
        PlanivroDatabase.memory(),
        accountId: id,
      ),
    );
    final sync = WorkspaceSyncController(account, workspaces);
    await workspaces.initialize();
    sync.start();
    try {
      await account.login('first@example.com', 'test password');
      await workspaces.retry();
      final running = sync.synchronize();
      await pullStarted.future;
      await account.logout(revokeRemote: false);
      userId = 'second';
      await account.login('second@example.com', 'test password');
      hold = false;
      pullResponse.complete({
        'changes': [
          {
            'entity': 'list',
            'id': 'private-old-list',
            'revision': 1,
            'deleted': false,
            'data': {
              'id': 'private-old-list',
              'name': 'First account private data',
              'color': 0xff123456,
            },
          },
        ],
        'nextCursor': 'old-cursor',
        'hasMore': false,
      });
      await running;
      await workspaces.retry();
      await sync.synchronize();
      expect(account.user!.id, 'second');
      expect(workspaces.workspace!.accountId, account.workspaceId);
      expect(workspaces.workspace!.lists, isEmpty);
      expect(sync.error, isNull);
    } finally {
      sync.dispose();
      await workspaces.close();
      workspaces.dispose();
      account.dispose();
    }
  });
}
