import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/app/workspace/account_workspace_controller.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/network/json_api.dart';
import 'package:planivro/features/auth/data/auth_api.dart';
import 'package:planivro/features/auth/presentation/account_controller.dart';

import 'support/auth_fakes.dart';

class _RealHttpOverrides extends HttpOverrides {}

void main() {
  final privateFile = Platform.environment['PLANIVRO_LIVE_ACCOUNTS_FILE'];
  test(
    'native HTTP accounts isolate local work and revoke real server sessions',
    () async {
      final credentials = jsonDecode(
        await File(privateFile!).readAsString(),
      ) as Map<String, dynamic>;
      final users = (credentials['users'] as List).cast<Map<String, dynamic>>();
      final transport = NativeJsonApi(
        client: _RealHttpOverrides().createHttpClient(null),
      );
      final account = AccountController(
        api: AuthApi(transport),
        vault: FakeAccountVault(),
        initialServerUrl: 'http://127.0.0.1:18765/v1',
      );
      final directory = await Directory.systemTemp.createTemp(
        'planivro-live-accounts-',
      );
      final workspaces = AccountWorkspaceController(
        account: account,
        openWorkspace: (id) => WorkspaceFactory.open(
          accountId: id,
          databasePath: '${directory.path}/$id.sqlite',
        ),
      );
      addTearDown(() async {
        await account.logout();
        await workspaces.close();
        workspaces.dispose();
        account.dispose();
        transport.close();
        final root = await Directory.systemTemp.resolveSymbolicLinks();
        final target = await directory.resolveSymbolicLinks();
        expect(target.startsWith('$root${Platform.pathSeparator}'), isTrue);
        await directory.delete(recursive: true);
      });
      Future<void> ready(String id) async {
        final deadline = DateTime.now().add(const Duration(seconds: 10));
        while (workspaces.switching || workspaces.workspace?.accountId != id) {
          if (workspaces.error != null) throw workspaces.error!;
          if (DateTime.now().isAfter(deadline)) {
            throw StateError('Local account did not open');
          }
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
      }

      await workspaces.initialize();
      await workspaces.workspace!.saveNote(
        PlanivroNote(title: 'Guest local only'),
      );
      await account.login(
        users[0]['email'] as String,
        users[0]['password'] as String,
        deviceName: 'Native Flutter local integration',
      );
      final firstId = account.workspaceId!;
      await ready(firstId);
      expect(account.user!.role, 'user');
      expect(workspaces.workspace!.notes, isEmpty);
      await workspaces.workspace!.saveNote(
        PlanivroNote(title: 'Личная заметка первого аккаунта'),
      );
      await workspaces.workspace!.saveTaskDraft(
        const TaskDraft(title: 'Черновик первого аккаунта'),
      );
      expect(await account.listSessions(), isNotEmpty);
      final firstToken = account.session!.accessToken;
      await account.logout();
      await ready('local');
      expect(workspaces.workspace!.notes.single.title, 'Guest local only');
      await expectLater(
        transport.send(
          Uri.parse('http://127.0.0.1:18765/v1'),
          'auth/me',
          method: 'GET',
          token: firstToken,
        ),
        throwsA(
          isA<ApiFailure>().having((error) => error.status, 'status', 401),
        ),
      );
      await account.login(
        users[1]['email'] as String,
        users[1]['password'] as String,
      );
      await ready(account.workspaceId!);
      expect(workspaces.workspace!.notes, isEmpty);
      expect(workspaces.workspace!.taskDraft?.title ?? '', isEmpty);
      await account.logout();
      await account.login(
        users[0]['email'] as String,
        users[0]['password'] as String,
      );
      await ready(firstId);
      expect(
        workspaces.workspace!.notes.single.title,
        'Личная заметка первого аккаунта',
      );
      expect(
        workspaces.workspace!.taskDraft!.title,
        'Черновик первого аккаунта',
      );
    },
    skip: privateFile == null
        ? 'Requires the explicitly started local development stack'
        : false,
  );
}
