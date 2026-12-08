import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/app/workspace/account_workspace_controller.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/app/workspace/workspace_sync_controller.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/core/network/api_failure.dart';

import 'support/auth_fakes.dart';

Future<void> waitForAccountWorkspace(
  AccountWorkspaceController controller,
  String id,
) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (controller.switching || controller.workspace?.accountId != id) {
    if (controller.error != null) throw controller.error!;
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('Account workspace did not become ready');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'resume retries sync after a request from before suspension fails',
    () async {
      final offlineRequest = Completer<Map<String, dynamic>>();
      final requestStarted = Completer<void>();
      var pulls = 0;
      final account = authController(
        FakeAuthTransport((call) {
          if (call.path == 'auth/login') return authLoginResponse();
          expect(call.path, startsWith('sync/changes?'));
          if (++pulls == 1) {
            requestStarted.complete();
            return offlineRequest.future;
          }
          return {'changes': [], 'nextCursor': '1', 'hasMore': false};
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
      final sync = WorkspaceSyncController(account, workspaces);
      addTearDown(() async {
        if (!offlineRequest.isCompleted) {
          offlineRequest.completeError(StateError('Test ended'));
        }
        sync.dispose();
        await workspaces.close();
        workspaces.dispose();
        account.dispose();
      });
      await workspaces.initialize();
      await account.login('person@example.com', 'a long test password');
      await waitForAccountWorkspace(workspaces, account.workspaceId!);
      sync.start();
      sync.start();
      await requestStarted.future.timeout(const Duration(seconds: 5));
      sync.didChangeAppLifecycleState(AppLifecycleState.paused);
      sync.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(sync.busy, isTrue);
      expect(pulls, 1);

      final recovered = Completer<void>();
      var reportedOffline = false;
      sync.addListener(() {
        reportedOffline |= sync.connectionProblem != null;
        if (sync.lastSynced != null && !sync.busy && !recovered.isCompleted) {
          recovered.complete();
        }
      });
      offlineRequest.completeError(
        const ApiFailure('network_unavailable', networkUnavailable: true),
      );
      await recovered.future.timeout(const Duration(seconds: 5));
      expect(reportedOffline, isTrue);
      expect(pulls, 3);
      expect(sync.connectionProblem, isNull);
    },
  );

  test('local work and each authenticated account retain separate notes and unsent drafts', () async {
    final directory = await Directory.systemTemp.createTemp(
      'planivro-accounts-',
    );
    final transport = FakeAuthTransport(
      (call) => authLoginResponse(
        id: call.body['email'] == 'second@example.com' ? 'second' : 'first',
      ),
    );
    final account = authController(transport, FakeAccountVault());
    final workspaces = AccountWorkspaceController(
      allowLocalWorkspace: true,
      account: account,
      openWorkspace: (id) => WorkspaceFactory.open(
        accountId: id,
        databasePath: '${directory.path}/$id.sqlite',
      ),
    );
    addTearDown(() async {
      await workspaces.close();
      workspaces.dispose();
      account.dispose();
      final root = await Directory.systemTemp.resolveSymbolicLinks();
      final target = await directory.resolveSymbolicLinks();
      expect(target.startsWith('$root${Platform.pathSeparator}'), isTrue);
      await directory.delete(recursive: true);
    });
    await workspaces.initialize();
    await workspaces.workspace!.saveNote(
      PlanivroNote(title: 'Локальная заметка'),
    );
    await account.login('first@example.com', 'a long test password');
    final firstId = account.workspaceId!;
    await waitForAccountWorkspace(workspaces, firstId);
    expect(workspaces.workspace!.notes, isEmpty);
    await workspaces.workspace!.saveNote(
      PlanivroNote(title: 'Только первый аккаунт'),
    );
    await workspaces.workspace!.saveTaskDraft(
      const TaskDraft(title: 'Неотправленный черновик'),
    );
    await account.logout(revokeRemote: false);
    await waitForAccountWorkspace(workspaces, 'local');
    expect(workspaces.workspace!.notes.single.title, 'Локальная заметка');
    await account.login('second@example.com', 'a long test password');
    await waitForAccountWorkspace(workspaces, account.workspaceId!);
    expect(workspaces.workspace!.notes, isEmpty);
    expect(workspaces.workspace!.taskDraft?.title ?? '', isEmpty);
    await account.logout(revokeRemote: false);
    await account.login('first@example.com', 'a long test password');
    await waitForAccountWorkspace(workspaces, firstId);
    expect(workspaces.workspace!.notes.single.title, 'Только первый аккаунт');
    expect(workspaces.workspace!.taskDraft!.title, 'Неотправленный черновик');
  });

  test(
    'a delayed previous account open cannot replace the current account',
    () async {
      final transport = FakeAuthTransport(
        (call) => authLoginResponse(
          id: call.body['email'] == 'second@example.com' ? 'second' : 'first',
        ),
      );
      final account = authController(transport, FakeAccountVault());
      final firstStarted = Completer<void>();
      final releaseFirst = Completer<void>();
      String? firstId;
      final workspaces = AccountWorkspaceController(
        allowLocalWorkspace: true,
        account: account,
        openWorkspace: (id) async {
          if (id != 'local' && !firstStarted.isCompleted) {
            firstId = id;
            firstStarted.complete();
            await releaseFirst.future;
          }
          return WorkspaceFactory.withDatabase(
            PlanivroDatabase.memory(),
            accountId: id,
          );
        },
      );
      addTearDown(() async {
        if (!releaseFirst.isCompleted) releaseFirst.complete();
        await workspaces.close();
        workspaces.dispose();
        account.dispose();
      });
      await workspaces.initialize();
      await account.login('first@example.com', 'a long test password');
      await firstStarted.future.timeout(const Duration(seconds: 5));
      expect(workspaces.workspace, isNull);
      await account.login('second@example.com', 'a long test password');
      final secondId = account.workspaceId!;
      releaseFirst.complete();
      await waitForAccountWorkspace(workspaces, secondId);
      expect(workspaces.workspace!.accountId, isNot(firstId));
    },
  );
}
