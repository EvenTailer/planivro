import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_theme.dart';
import 'package:planivro/features/auth/presentation/account_form.dart';

import 'support/auth_fakes.dart';

void main() {
  for (final mode in [AccountFormMode.register, AccountFormMode.reset]) {
    testWidgets('$mode accepts eight characters and rejects seven', (
      tester,
    ) async {
      final account = authController(
        FakeAuthTransport((_) => {}),
        FakeAccountVault(),
      );
      addTearDown(account.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: planivroTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: AccountForm(
                account: account,
                mode: mode,
                beforeSignIn: () async => true,
                beforeAction: () async => true,
                onSignedIn: () {},
                onWorkingChanged: (_) {},
                onModeChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.enterText(
        find.byType(TextFormField).first,
        mode == AccountFormMode.register
            ? 'person@example.com'
            : 'verification-token',
      );
      if (mode == AccountFormMode.register) {
        await tester.enterText(
          find.byKey(const ValueKey('registration-display-name')),
          'Алекс',
        );
      }
      final password = find.byType(TextFormField).last;
      await tester.enterText(password, '1234567');
      expect(tester.state<FormState>(find.byType(Form)).validate(), isFalse);
      await tester.pump();
      expect(find.text('Нужно от 8 до 128 символов'), findsOneWidget);
      for (final value in ['Abc123!?', 'пароль12']) {
        await tester.enterText(password, value);
        expect(tester.state<FormState>(find.byType(Form)).validate(), isTrue);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
