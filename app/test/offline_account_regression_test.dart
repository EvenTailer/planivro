import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/workspace/account_workspace_controller.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/network/json_api.dart';
import 'package:planivro/features/auth/domain/account_models.dart';
import 'package:planivro/features/auth/presentation/account_controller.dart';
import 'package:planivro/features/auth/presentation/workspace_access_gate.dart';
import 'package:planivro/features/settings/presentation/settings_controller.dart';

import 'support/auth_fakes.dart';

const offlineFailure = ApiFailure(
  'network_unavailable',
  networkUnavailable: true,
);

void main() {
  test(
    'an invalid profile reply cannot replace or lock the cached identity',
    () async {
      final vault = FakeAccountVault(
        AccountRecord(server: testServer, session: savedAuthSession()),
      );
      final account = authController(
        FakeAuthTransport(
          (_) => {'user': authLoginResponse(id: 'foreign')['user']},
        ),
        vault,
      );
      addTearDown(account.dispose);
      await account.initialize();
      expect(account.isOffline, isTrue);
      expect(account.user!.id, 'account-1');
      expect(account.workspaceId, isNotNull);
      expect(vault.writes, isEmpty);
    },
  );

  test('expired session survives offline sync and disk restart with drafts and outbox', () async {
    final directory = await Directory.systemTemp.createTemp(
      'planivro-offline-',
    );
    final expired = AuthSession.fromJson({
      ...savedAuthSession().toJson(),
      'expiresAt': authNow.subtract(const Duration(days: 1)).toIso8601String(),
    });
    final vault = FakeAccountVault(
      AccountRecord(server: testServer, session: expired),
    );
    final transport = FakeAuthTransport((_) => throw offlineFailure);
    final account = authController(transport, vault);
    AccountWorkspaceController create(AccountController identity) =>
        AccountWorkspaceController(
          account: identity,
          openWorkspace: (id) => WorkspaceFactory.open(
            accountId: id,
            databasePath: '${directory.path}/$id.sqlite',
          ),
        );
    final workspaces = create(account);
    await workspaces.initialize();
    final id = account.workspaceId;
    expect(id, isNotNull);
    await workspaces.workspace!.saveNote(PlanivroNote(title: 'Офлайн заметка'));
    await workspaces.workspace!.saveTaskDraft(
      const TaskDraft(title: 'Неотправленный черновик'),
    );
    await expectLater(
      account.authenticated('sync/pull', method: 'GET'),
      throwsA(isA<ApiFailure>()),
    );
    expect(account.workspaceId, id);
    expect(vault.record.session!.rotationPending, isFalse);
    expect(
      transport.calls.where((call) => call.path == 'auth/refresh'),
      isEmpty,
    );
    await workspaces.close();
    workspaces.dispose();
    account.dispose();
    final restarted = authController(transport, vault);
    final reopened = create(restarted);
    try {
      await reopened.initialize();
      expect(restarted.workspaceId, id);
      expect(reopened.workspace!.notes.single.title, 'Офлайн заметка');
      expect(reopened.workspace!.taskDraft!.title, 'Неотправленный черновик');
      expect(reopened.workspace!.pendingChangesCount, greaterThan(0));
    } finally {
      await reopened.close();
      reopened.dispose();
      restarted.dispose();
      await directory.delete(recursive: true);
    }
  });

  testWidgets(
    'interrupted rotation permits enrolled local workspace without replaying refresh',
    (tester) async {
      final vault = FakeAccountVault(
        AccountRecord(
          server: testServer,
          session: savedAuthSession(pending: true),
        ),
      );
      final transport = FakeAuthTransport(
        (_) => throw StateError('No credentials may be replayed'),
      );
      final account = authController(transport, vault);
      final settings = SettingsController();
      addTearDown(account.dispose);
      addTearDown(settings.dispose);
      await account.initialize();
      expect(account.requiresSignIn, isTrue);
      expect(account.isAuthenticated, isFalse);
      expect(account.workspaceId, isNotNull);
      await tester.pumpWidget(
        WorkspaceAccessGate(
          account: account,
          settings: settings,
          child: const MaterialApp(home: Text('Offline workspace')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Offline workspace'), findsOneWidget);
      await expectLater(
        account.authenticated('sync/pull'),
        throwsA(isA<ApiFailure>()),
      );
      expect(transport.calls, isEmpty);
      await account.logout(revokeRemote: false);
      await tester.pumpAndSettle();
      expect(find.text('Offline workspace'), findsNothing);
      expect(account.workspaceId, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test('lost refresh response keeps local identity; online sign-in resumes requests without replay', () async {
    var mode = 'login';
    final vault = FakeAccountVault();
    final transport = FakeAuthTransport((call) {
      if (call.path == 'auth/login') {
        return authLoginResponse(token: mode == 'login' ? 'a' : 'b');
      }
      if (call.path == 'auth/logout') return <String, dynamic>{};
      if (call.path == 'auth/refresh') throw offlineFailure;
      if (mode == 'reconnected') return <String, dynamic>{};
      throw const ApiFailure('invalid_credentials', status: 401);
    });
    final account = authController(transport, vault);
    addTearDown(account.dispose);
    await account.initialize();
    await account.login('account-1@example.com', 'test password');
    final workspace = account.workspaceId;
    await expectLater(
      account.authenticated('sync/pull', method: 'GET'),
      throwsA(isA<ApiFailure>()),
    );
    expect(account.workspaceId, workspace);
    expect(account.isAuthenticated, isFalse);
    expect(vault.record.session!.rotationPending, isTrue);
    mode = 'reconnected';
    await expectLater(
      account.authenticated('sync/pull'),
      throwsA(isA<ApiFailure>()),
    );
    expect(
      transport.calls.where((call) => call.path == 'auth/refresh'),
      hasLength(1),
    );
    await account.login('account-1@example.com', 'test password');
    expect(account.workspaceId, workspace);
    expect(account.isAuthenticated, isTrue);
    expect(vault.record.session!.rotationPending, isFalse);
    await account.authenticated('sync/pull');
    expect(transport.calls.last.token, 'b' * 43);
  });
}
