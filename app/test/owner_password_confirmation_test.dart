import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_theme.dart';
import 'package:planivro/features/administration/presentation/owner_confirmation.dart';

import 'support/auth_fakes.dart';

void main() {
  test(
    'refresh clears a previously cached mandatory enrollment state',
    () async {
      final vault = FakeAccountVault();
      final account = authController(
        FakeAuthTransport((call) {
          if (call.path == 'auth/login') {
            return authLoginResponse(owner: true, mfa: true);
          }
          if (call.path == 'auth/me') {
            return {
              'user': {
                ...(authLoginResponse(owner: true)['user']
                    as Map<String, dynamic>),
                'requiresMfaEnrollment': false,
              },
            };
          }
          throw StateError('Unexpected route ${call.path}');
        }),
        vault,
      );
      addTearDown(account.dispose);
      await account.initialize();
      await account.login('owner@example.com', 'password8');
      expect(account.workspaceId, isNull);
      await account.refreshProfile();
      expect(account.requiresMfaEnrollment, isFalse);
      expect(account.workspaceId, isNotNull);
      expect(vault.record.session!.requiresMfaEnrollment, isFalse);
    },
  );

  testWidgets('owner confirms password without an authenticator code', (
    tester,
  ) async {
    final transport = FakeAuthTransport((call) {
      if (call.path == 'auth/login') return authLoginResponse(owner: true);
      if (call.path == 'auth/reauthenticate') {
        expect(call.body['password'], 'password8');
        expect(call.body['totp'], isNull);
        return {'reauthenticated': true};
      }
      throw StateError('Unexpected route ${call.path}');
    });
    final account = authController(transport, FakeAccountVault());
    addTearDown(account.dispose);
    await account.initialize();
    await account.login('owner@example.com', 'password8');
    bool? accepted;
    await tester.pumpWidget(
      MaterialApp(
        theme: planivroTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async =>
                  accepted = await confirmOwnerAccess(context, account),
              child: const Text('Управление'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Управление'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Подтвердить'));
    await tester.pumpAndSettle();
    expect(find.text('Введите пароль.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'password8');
    await tester.tap(find.widgetWithText(FilledButton, 'Подтвердить'));
    await tester.pumpAndSettle();
    expect(accepted, isTrue);
    expect(find.byType(AlertDialog), findsNothing);
    expect(account.workspaceId, isNotNull);
  });
}
