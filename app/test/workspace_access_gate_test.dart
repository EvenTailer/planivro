import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/workspace/account_workspace_controller.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/auth/presentation/workspace_access_gate.dart';
import 'package:planivro/features/settings/presentation/settings_controller.dart';

import 'support/auth_fakes.dart';
import 'support/workspace_harness.dart';

void main() {
  test(
    'an incomplete MFA session cannot open a production workspace',
    () async {
      final account = authController(
        FakeAuthTransport((_) => authLoginResponse(owner: true, mfa: true)),
        FakeAccountVault(),
      );
      var opens = 0;
      final workspaces = AccountWorkspaceController(
        account: account,
        openWorkspace: (id) {
          opens++;
          return WorkspaceFactory.withDatabase(
            PlanivroDatabase.memory(),
            accountId: id,
          );
        },
      );
      addTearDown(() async {
        await workspaces.close();
        workspaces.dispose();
        account.dispose();
      });
      await workspaces.initialize();
      await account.login('owner@example.com', 'test password');
      await workspaces.retry();
      expect(account.requiresMfaEnrollment, isTrue);
      expect(account.isAuthenticated, isFalse);
      expect(workspaces.workspace, isNull);
      expect(opens, 0);
    },
  );

  test(
    'production does not open local data before sign-in or after logout',
    () async {
      final account = authController(
        FakeAuthTransport((_) => authLoginResponse()),
        FakeAccountVault(),
      );
      final opened = <String>[];
      final workspaces = AccountWorkspaceController(
        account: account,
        openWorkspace: (id) {
          opened.add(id);
          return WorkspaceFactory.withDatabase(
            PlanivroDatabase.memory(),
            accountId: id,
          );
        },
      );
      addTearDown(() async {
        await workspaces.close();
        workspaces.dispose();
        account.dispose();
      });
      await workspaces.initialize();
      expect(workspaces.workspace, isNull);
      expect(opened, isEmpty);
      await account.login('test@example.com', 'test password');
      await workspaces.retry();
      expect(workspaces.workspace!.accountId, account.workspaceId);
      expect(opened, isNot(contains('local')));
      await account.logout(revokeRemote: false);
      await workspaces.retry();
      expect(workspaces.workspace, isNull);
      expect(opened, isNot(contains('local')));
    },
  );

  testWidgets(
    'auth screen cannot be closed; successful login and logout change access',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final account = authController(
        FakeAuthTransport((_) => authLoginResponse()),
        FakeAccountVault(),
      );
      final settings = SettingsController();
      await account.initialize();
      addTearDown(() {
        account.dispose();
        settings.dispose();
      });
      await tester.pumpWidget(
        WorkspaceAccessGate(
          account: account,
          settings: settings,
          child: const MaterialApp(home: Text('Private workspace')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Private workspace'), findsNothing);
      expect(find.byTooltip('Закрыть'), findsNothing);
      expect(find.text('Создать аккаунт'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Войти'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Private workspace'), findsNothing);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Электронная почта'),
        'test@example.com',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Пароль'),
        'test password',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Войти'));
      await waitForWorkspaceUI(
        tester,
        () => find.text('Private workspace').evaluate().isNotEmpty,
      );
      await tester.runAsync(() => account.logout(revokeRemote: false));
      await tester.pumpAndSettle();
      expect(find.text('Private workspace'), findsNothing);
      expect(find.text('Создать аккаунт'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Войти'), findsOneWidget);
    },
  );

  testWidgets(
    'only explicit local review permits an unauthenticated workspace',
    (tester) async {
      final account = authController(
        FakeAuthTransport((_) => authLoginResponse()),
        FakeAccountVault(),
      );
      final settings = SettingsController();
      await account.initialize();
      addTearDown(() {
        account.dispose();
        settings.dispose();
      });
      await tester.pumpWidget(
        WorkspaceAccessGate(
          account: account,
          settings: settings,
          allowLocalReview: true,
          child: const MaterialApp(home: Text('Review workspace')),
        ),
      );
      expect(find.text('Review workspace'), findsOneWidget);
    },
  );
}
