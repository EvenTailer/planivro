import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_theme.dart';
import 'package:planivro/core/network/json_api.dart';
import 'package:planivro/features/auth/presentation/account_controller.dart';
import 'package:planivro/features/auth/presentation/account_dialog.dart';

import 'support/auth_fakes.dart';

Future<void> openAccount(
  WidgetTester tester,
  AccountController account,
  Future<bool> Function() beforeChange,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: planivroTheme(),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: FilledButton(
              onPressed: () => showAccountDialog(
                context,
                account,
                beforeIdentityChange: beforeChange,
              ),
              child: const Text('Профиль'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Профиль'));
  await tester.pumpAndSettle();
}

Future<void> submitLogin(WidgetTester tester) async {
  await tester.enterText(
    find.byType(TextFormField).at(0),
    'person@example.com',
  );
  await tester.enterText(
    find.byType(TextFormField).at(1),
    'a long test password',
  );
  final button = find.widgetWithText(FilledButton, 'Войти');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'login waits for workspace flush and modal stays locked until the request completes',
    (tester) async {
      final response = Completer<Map<String, dynamic>>();
      final transport = FakeAuthTransport((call) => response.future);
      final controller = authController(transport, FakeAccountVault());
      await controller.initialize();
      var flushes = 0;
      await openAccount(tester, controller, () async {
        flushes++;
        return true;
      });
      await submitLogin(tester);
      expect(flushes, 1);
      expect(controller.busy, isTrue);
      expect(
        tester
            .widget<IconButton>(
              find.byWidgetPredicate(
                (widget) => widget is IconButton && widget.tooltip == 'Закрыть',
              ),
            )
            .onPressed,
        isNull,
      );
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      response.completeError(
        const ApiFailure('invalid_credentials', status: 401),
      );
      await tester.pumpAndSettle();
      expect(controller.user, isNull);
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).at(1))
            .controller!
            .text,
        'a long test password',
      );
      expect(find.textContaining('Проверьте почту, пароль'), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(
              find.byWidgetPredicate(
                (widget) => widget is IconButton && widget.tooltip == 'Закрыть',
              ),
            )
            .onPressed,
        isNotNull,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    },
  );

  testWidgets('a failed pre-switch flush prevents login and keeps form input', (
    tester,
  ) async {
    final transport = FakeAuthTransport((call) => authLoginResponse());
    final controller = authController(transport, FakeAccountVault());
    await controller.initialize();
    await openAccount(tester, controller, () async => false);
    await submitLogin(tester);
    expect(transport.calls, isEmpty);
    expect(controller.user, isNull);
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).at(0))
          .controller!
          .text,
      'person@example.com',
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
}
