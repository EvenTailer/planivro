import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/core/network/client_configuration.dart';
import 'package:planivro/core/network/json_api.dart';
import 'package:planivro/core/security/secure_session_store.dart';
import 'package:planivro/features/auth/data/auth_api.dart';
import 'package:planivro/features/auth/data/secure_account_vault.dart';
import 'package:planivro/features/auth/domain/account_models.dart';
import 'package:planivro/features/auth/presentation/account_controller.dart';
import 'package:planivro/features/auth/presentation/workspace_access_gate.dart';
import 'package:planivro/features/settings/presentation/settings_controller.dart';

import 'support/auth_fakes.dart';

class _MemoryStorage implements SecureSessionStore {
  String? value;
  bool failWrite = false;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String next) async {
    if (failWrite) throw StateError('Storage unavailable');
    value = next;
  }
}

void main() {
  final production = Uri.parse(productionApiUrl);
  AccountController create(
    _MemoryStorage storage,
    FakeAuthTransport transport,
  ) => AccountController(
    api: AuthApi(transport),
    vault: SecureAccountVault(storage, requiredServer: production),
    initialServerUrl: clientApiUrl,
    now: () => authNow,
  );

  test('fresh install signs in without configuring a server; restart retains identity', () async {
    final storage = _MemoryStorage();
    final transport = FakeAuthTransport(
      (call) => call.path.endsWith('/me')
          ? {'user': authLoginResponse()['user']}
          : authLoginResponse(),
    );
    final account = create(storage, transport);
    addTearDown(account.dispose);
    await account.initialize();
    expect(account.server, production);
    expect(account.isAuthenticated, isFalse);
    await account.login('account-1@example.com', 'test password');
    final workspace = account.workspaceId;
    final reopened = create(storage, transport);
    addTearDown(reopened.dispose);
    await reopened.initialize();
    expect(reopened.isAuthenticated, isTrue);
    expect(reopened.workspaceId, workspace);
    expect(transport.calls.every((call) => call.server == production), isTrue);
    await reopened.logout(revokeRemote: false);
    expect(reopened.workspaceId, isNull);
  });

  test(
    'legacy local session is not sent to production or opened as its workspace',
    () async {
      final storage = _MemoryStorage();
      final old = SecureAccountVault(storage);
      await old.write(
        AccountRecord(
          server: testServer,
          session: await AuthApi(FakeAuthTransport((_) => authLoginResponse()))
              .login(testServer, 'account-1@example.com', 'test password'),
        ),
      );
      final saved = storage.value;
      final transport = FakeAuthTransport(
        (_) => throw StateError('Unexpected request'),
      );
      final account = create(storage, transport);
      addTearDown(account.dispose);
      await account.initialize();
      expect(account.server, production);
      expect(account.user, isNull);
      expect(account.workspaceId, isNull);
      expect(transport.calls, isEmpty);
      expect(storage.value, saved);
      await expectLater(
        account.configureServer(testServer.toString()),
        throwsFormatException,
      );
      expect(account.server, production);
      expect(storage.value, saved);
    },
  );

  test(
    'failed network or secure save does not grant access; retry succeeds',
    () async {
      final storage = _MemoryStorage();
      var offline = true;
      final transport = FakeAuthTransport((_) {
        if (offline) throw const ApiFailure('network_unavailable');
        return authLoginResponse();
      });
      final account = create(storage, transport);
      addTearDown(account.dispose);
      await account.initialize();
      await expectLater(
        account.login('test@example.com', 'test password'),
        throwsA(isA<ApiFailure>()),
      );
      expect(account.workspaceId, isNull);
      offline = false;
      storage.failWrite = true;
      await expectLater(
        account.login('test@example.com', 'test password'),
        throwsStateError,
      );
      expect(account.isAuthenticated, isFalse);
      storage.failWrite = false;
      await account.login('test@example.com', 'test password');
      expect(account.isAuthenticated, isTrue);
      expect(jsonDecode(storage.value!)['server'], productionApiUrl);
    },
  );

  testWidgets(
    'production sign-in has no server controls or anonymous escape on desktop and mobile',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final account = create(
        _MemoryStorage(),
        FakeAuthTransport((_) => authLoginResponse()),
      );
      final settings = SettingsController();
      addTearDown(account.dispose);
      addTearDown(settings.dispose);
      await account.initialize();
      final boundary = GlobalKey();
      const output = String.fromEnvironment('AUTH_RENDER_DIR');
      if (output.isNotEmpty) {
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
        });
      }
      for (final size in [const Size(1200, 900), const Size(390, 844)]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: WorkspaceAccessGate(
              account: account,
              settings: settings,
              child: const MaterialApp(home: Text('Private workspace')),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Настройки подключения'), findsNothing);
        expect(find.text('Адрес API'), findsNothing);
        expect(find.text('Private workspace'), findsNothing);
        expect(find.byTooltip('Закрыть'), findsNothing);
        expect(find.text('Войти в аккаунт'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Private workspace'), findsNothing);
        if (output.isNotEmpty) {
          await tester.runAsync(() async {
            await Directory(output).create(recursive: true);
            final render =
                boundary.currentContext!.findRenderObject()
                    as RenderRepaintBoundary;
            final picture = await render.toImage();
            final bytes = await picture.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await File('$output/sign-in-${size.width.toInt()}.png')
                .writeAsBytes(bytes!.buffer.asUint8List());
            picture.dispose();
          });
        }
        expect(tester.takeException(), isNull);
      }
    },
  );
}
