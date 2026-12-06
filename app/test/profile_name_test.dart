import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_theme.dart';
import 'package:planivro/core/network/api_failure.dart';
import 'package:planivro/features/auth/domain/account_models.dart';
import 'package:planivro/features/auth/presentation/account_dialog.dart';
import 'package:planivro/features/auth/presentation/account_form.dart';

import 'support/auth_fakes.dart';

void main() {
  test('legacy identities keep their email and use its local part as display fallback', () {
    final old = AuthUser.fromJson({
      'id': 'old',
      'email': 'alex@example.com',
      'role': 'owner',
    });
    expect(old.name, 'alex');
    expect(old.email, 'alex@example.com');
    for (final value in ['', '   ', 'a\nb', 'я' * 61]) {
      expect(
        () => AuthUser.fromJson({...old.toJson(), 'displayName': value}),
        throwsFormatException,
      );
    }
    expect(
      AuthUser.fromJson({...old.toJson(), 'displayName': 'Алекс'}).name,
      'Алекс',
    );
  });

  testWidgets('registration requires a name and sends the trimmed nickname', (
    tester,
  ) async {
    final transport = FakeAuthTransport((_) => {});
    final account = authController(transport, FakeAccountVault());
    addTearDown(account.dispose);
    await account.initialize();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: planivroTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: AccountForm(
              account: account,
              mode: AccountFormMode.register,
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
      'alex@example.com',
    );
    await tester.enterText(find.byType(TextFormField).last, 'password8');
    final submit = find.widgetWithText(FilledButton, 'Зарегистрироваться');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(transport.calls, isEmpty);
    await tester.enterText(
      find.byKey(const ValueKey('registration-display-name')),
      '  Alex Studio  ',
    );
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(transport.calls.single.body['displayName'], 'Alex Studio');
    expect(transport.calls.single.body['email'], 'alex@example.com');
  });

  testWidgets(
    'profile keeps its name draft on network and secure-storage failure, retries and reopens',
    (tester) async {
      var serverName = 'Алекс';
      var failNetwork = true;
      final vault = FakeAccountVault();
      final transport = FakeAuthTransport((call) {
        final login = authLoginResponse();
        if (call.path == 'auth/login') {
          return {
            ...login,
            'user': {
              ...(login['user'] as Map<String, dynamic>),
              'displayName': serverName,
            },
          };
        }
        if (call.path == 'auth/me') {
          return {
            'user': {
              ...(login['user'] as Map<String, dynamic>),
              'displayName': serverName,
            },
          };
        }
        if (call.path == 'auth/sessions') return {'sessions': []};
        if (call.path == 'auth/profile') {
          if (failNetwork) throw const ApiFailure('network_unavailable');
          expect(call.method, 'PATCH');
          serverName = call.body['displayName'] as String;
          return {'displayName': serverName};
        }
        throw StateError('Unexpected route ${call.path}');
      });
      final account = authController(transport, vault);
      addTearDown(account.dispose);
      await account.initialize();
      await account.login('alex@example.com', 'password8');
      final output = Platform.environment['PLANIVRO_PROFILE_RENDER_DIR'];
      final boundary = GlobalKey();
      if (output != null) {
        await tester.runAsync(() async {
          final font = FontLoader('Manrope')
            ..addFont(
              Future.value(
                ByteData.sublistView(
                  await File('assets/fonts/Manrope.ttf').readAsBytes(),
                ),
              ),
            );
          await font.load();
          final icons = FontLoader('MaterialIcons')
            ..addFont(
              Future.value(
                ByteData.sublistView(
                  await File(
                    'D:/program/progrmming/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
                  ).readAsBytes(),
                ),
              ),
            );
          await icons.load();
          await Directory(output).create(recursive: true);
        });
      }
      tester.view.physicalSize = const Size(900, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: planivroTheme(appearanceId: 'glass_tide'),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed: () => showAccountDialog(
                      context,
                      account,
                      beforeIdentityChange: () async => true,
                    ),
                    child: const Text('Профиль'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      Future<void> capture(String name) async {
        if (output == null) return;
        await tester.pumpAndSettle();
        final render =
            boundary.currentContext!.findRenderObject()
                as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final picture = await render.toImage();
          final bytes = await picture.toByteData(
            format: ui.ImageByteFormat.png,
          );
          await File('$output/$name.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
          picture.dispose();
        });
      }

      await tester.tap(find.text('Профиль'));
      await tester.pumpAndSettle();
      expect(find.text('Алекс'), findsOneWidget);
      await capture('profile-desktop');
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      await capture('profile-mobile');
      await tester.tap(find.byTooltip('Изменить имя'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('profile-name-input')),
        'Alex Studio',
      );
      final save = find.widgetWithText(FilledButton, 'Сохранить имя');
      await tester.ensureVisible(save);
      await capture('profile-edit-mobile');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('profile-name-input')),
            )
            .controller!
            .text,
        'Alex Studio',
      );
      expect(account.user!.name, 'Алекс');
      failNetwork = false;
      vault.failWriteNumber = vault.writes.length + 1;
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(account.user!.name, 'Алекс');
      expect(find.byKey(const ValueKey('profile-name-input')), findsOneWidget);
      vault.failWriteNumber = null;
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(account.user!.name, 'Alex Studio');
      expect(find.byKey(const ValueKey('profile-name-input')), findsNothing);
      final reopened = authController(transport, vault);
      addTearDown(reopened.dispose);
      await reopened.initialize();
      expect(reopened.user!.name, 'Alex Studio');
      expect(tester.takeException(), isNull);
    },
  );
}
