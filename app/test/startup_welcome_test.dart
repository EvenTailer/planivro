import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/startup_transition.dart';
import 'package:planivro/core/network/api_failure.dart';
import 'package:planivro/features/auth/presentation/workspace_access_gate.dart';
import 'package:planivro/features/settings/presentation/settings_controller.dart';

import 'support/auth_fakes.dart';

void main() {
  testWidgets('welcome hides unavailable mail actions and keeps MFA recovery', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final transport = FakeAuthTransport((call) {
      if (call.body['totp'] == '123456') return authLoginResponse(owner: true);
      throw const ApiFailure('invalid_credentials', status: 401);
    });
    final account = authController(transport, FakeAccountVault());
    final settings = SettingsController();
    addTearDown(account.dispose);
    addTearDown(settings.dispose);
    await account.initialize();
    await tester.pumpWidget(
      WorkspaceAccessGate(
        account: account,
        settings: settings,
        child: const MaterialApp(home: Text('Моё пространство')),
      ),
    );
    await tester.pumpAndSettle();
    for (final label in [
      'Регистрация',
      'Создать аккаунт',
      'Забыли пароль?',
      'Подтвердить почту',
      'Двухэтапный вход',
      'Ввести код из приложения',
    ]) {
      expect(find.text(label), findsNothing);
    }
    final code = find.widgetWithText(TextFormField, 'Код из 6 цифр');
    expect(code, findsNothing);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Электронная почта'),
      'owner@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Пароль'),
      'a valid test password',
    );
    final signIn = find.widgetWithText(FilledButton, 'Войти');
    await tester.ensureVisible(signIn);
    await tester.tap(signIn);
    await tester.pumpAndSettle();
    expect(transport.calls.single.body.containsKey('totp'), isFalse);
    expect(find.text('Проверьте почту и пароль.'), findsOneWidget);
    final showCode = find.text('Ввести код из приложения');
    await tester.ensureVisible(showCode);
    await tester.tap(showCode);
    await tester.pumpAndSettle();
    await tester.enterText(code, '123456');
    await tester.ensureVisible(signIn);
    await tester.tap(signIn);
    await tester.pumpAndSettle();
    expect(transport.calls.last.body['totp'], '123456');
    expect(find.text('Моё пространство'), findsOneWidget);
  });

  testWidgets('password recovery can be enabled without registration', (
    tester,
  ) async {
    final transport = FakeAuthTransport((call) => {'accepted': true});
    final account = authController(
      transport,
      FakeAccountVault(),
      passwordRecoveryEnabled: true,
    );
    final settings = SettingsController();
    addTearDown(account.dispose);
    addTearDown(settings.dispose);
    await account.initialize();
    await tester.pumpWidget(
      WorkspaceAccessGate(
        account: account,
        settings: settings,
        child: const MaterialApp(home: Text('Моё пространство')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Регистрация'), findsNothing);
    expect(find.text('Создать аккаунт'), findsNothing);
    expect(find.text('Подтвердить почту'), findsNothing);
    final recover = find.text('Забыли пароль?');
    await tester.ensureVisible(recover);
    await tester.tap(recover);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Электронная почта'),
      'person@example.com',
    );
    final send = find.text('Отправить инструкции');
    await tester.ensureVisible(send);
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(transport.calls.single.path, 'auth/forgot-password');
    expect(transport.calls.single.body['email'], 'person@example.com');
    final received = find.text('Уже есть письмо');
    await tester.ensureVisible(received);
    await tester.tap(received);
    await tester.pumpAndSettle();
    expect(find.text('Ссылка из письма'), findsOneWidget);
    final reset = find.text('Сохранить новый пароль');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Ссылка из письма'),
      'https://example.com/#reset=${'x' * 43}',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Новый пароль').first,
      'new private password',
    );
    await tester.ensureVisible(reset);
    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(transport.calls.last.path, 'auth/reset-password');
    expect(transport.calls.last.body['token'], 'x' * 43);
    expect(
      find.text('Пароль изменён. Войдите с новым паролем.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'brand appears once before content, and reduced motion skips the entrance',
    (tester) async {
      final settings = SettingsController();
      addTearDown(settings.dispose);
      await tester.pumpWidget(
        StartupTransition(
          settings: settings,
          child: const MaterialApp(home: Text('Ready')),
        ),
      );
      expect(find.byKey(const ValueKey('startup-brand')), findsOneWidget);
      expect(find.text('Ready').hitTestable(), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('Ready'), findsOneWidget);
      await tester.pumpWidget(
        StartupTransition(
          settings: settings,
          child: const MaterialApp(home: Text('Still ready')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('startup-brand')), findsNothing);
      expect(find.text('Still ready'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      settings.motionEnabled = false;
      await tester.pumpWidget(
        StartupTransition(
          settings: settings,
          child: const MaterialApp(home: Text('Reduced')),
        ),
      );
      expect(find.text('Reduced'), findsOneWidget);
      expect(find.byKey(const ValueKey('startup-brand')), findsNothing);
    },
  );

  for (final size in [
    const Size(1200, 900),
    const Size(840, 1260),
    const Size(390, 844),
  ]) {
    testWidgets('welcome supports sign-in and real registration at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final transport = FakeAuthTransport((call) => {'accepted': true});
      final account = authController(
        transport,
        FakeAccountVault(),
        mailActionsEnabled: true,
      );
      final settings = SettingsController();
      await account.initialize();
      addTearDown(account.dispose);
      addTearDown(settings.dispose);
      await tester.pumpWidget(
        WorkspaceAccessGate(
          account: account,
          settings: settings,
          child: const MaterialApp(home: Text('Private')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Private'), findsNothing);
      expect(find.textContaining('владельца'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Войти'), findsOneWidget);
      final email = find.widgetWithText(TextFormField, 'Электронная почта');
      await tester.enterText(email, 'draft@example.com');
      tester.view.viewInsets = const FakeViewPadding(bottom: 400);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextFormField>(email).controller!.text,
        'draft@example.com',
      );
      tester.view.viewInsets = const FakeViewPadding();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Регистрация'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Электронная почта'),
        'new@example.com',
      );
      await tester.enterText(
        find.byKey(const ValueKey('registration-display-name')),
        'Новый пользователь',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Пароль'),
        'test password',
      );
      final submit = find.widgetWithText(FilledButton, 'Зарегистрироваться');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(transport.calls.single.path, 'auth/register');
      expect(transport.calls.single.body['email'], 'new@example.com');
      expect(transport.calls.single.body.containsKey('role'), isFalse);
      expect(find.text('Private'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
