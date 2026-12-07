import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/core/network/json_api.dart';
import 'package:planivro/features/auth/domain/account_models.dart';

import 'support/auth_fakes.dart';

void main() {
  test(
    'server configuration rejects credential leakage and remote plaintext',
    () {
      for (final value in [
        'http://example.com/v1',
        'https://user:secret@example.com/v1',
        'https://example.com/v1?secret=x',
        'https://example.com/v1#token=x',
        'file:///data',
      ]) {
        expect(() => parseAccountServer(value), throwsFormatException);
      }
      expect(
        parseAccountServer(' https://example.com/api/v1/ ').toString(),
        'https://example.com/api/v1',
      );
      expect(parseAccountServer('http://127.0.0.1:18765/v1'), testServer);
    },
  );

  test(
    'login publishes an account only after secure storage commits',
    () async {
      final vault = FakeAccountVault()..writeGate = Completer<void>();
      final transport = FakeAuthTransport((call) => authLoginResponse());
      final controller = authController(transport, vault);
      await controller.initialize();
      final operation = controller.login(
        'person@example.com',
        'a long test password',
      );
      await Future<void>.delayed(Duration.zero);
      expect(controller.user, isNull);
      vault.writeGate!.complete();
      await operation;
      expect(controller.user!.id, 'account-1');
      expect(controller.workspaceId, matches(RegExp(r'^[a-f0-9-]{36}$')));
      expect(vault.record.session!.accessToken, 'a' * 43);
      controller.dispose();
    },
  );

  test('failed vault writes never report a successful sign in', () async {
    final vault = FakeAccountVault()..failWriteNumber = 1;
    final controller = authController(
      FakeAuthTransport((call) => authLoginResponse()),
      vault,
    );
    await controller.initialize();
    await expectLater(
      controller.login('person@example.com', 'a long test password'),
      throwsStateError,
    );
    expect(controller.user, isNull);
    expect(controller.workspaceId, isNull);
    expect(vault.record.session, isNull);
    controller.dispose();
  });

  test(
    'a delayed login cannot restore credentials after local logout',
    () async {
      final reply = Completer<Map<String, dynamic>>();
      final vault = FakeAccountVault();
      final controller = authController(
        FakeAuthTransport((call) => reply.future),
        vault,
      );
      await controller.initialize();
      final operation = controller.login(
        'person@example.com',
        'a long test password',
      );
      final expected = expectLater(
        operation,
        throwsA(
          isA<ApiFailure>().having((e) => e.code, 'code', 'account_changed'),
        ),
      );
      await controller.logout(revokeRemote: false);
      reply.complete(authLoginResponse());
      await expected;
      expect(controller.user, isNull);
      expect(vault.record.session, isNull);
      controller.dispose();
    },
  );

  test(
    'concurrent unauthorized requests share one persisted token rotation',
    () async {
      final rotation = Completer<Map<String, dynamic>>();
      final started = Completer<void>();
      final transport = FakeAuthTransport((call) {
        if (call.path == 'auth/login') return authLoginResponse();
        if (call.path == 'auth/refresh') {
          if (!started.isCompleted) started.complete();
          return rotation.future;
        }
        if (call.token == 'a' * 43) {
          throw const ApiFailure('invalid_credentials', status: 401);
        }
        return {'sessions': <Map<String, dynamic>>[]};
      });
      final vault = FakeAccountVault();
      final controller = authController(transport, vault);
      await controller.initialize();
      await controller.login('person@example.com', 'a long test password');
      final first = controller.listSessions();
      final second = controller.listSessions();
      await started.future;
      expect(vault.record.session!.rotationPending, isTrue);
      rotation.complete(authLoginResponse(token: 'b'));
      await Future.wait([first, second]);
      expect(
        transport.calls.where((call) => call.path == 'auth/refresh'),
        hasLength(1),
      );
      expect(vault.record.session!.accessToken, 'b' * 43);
      expect(vault.record.session!.rotationPending, isFalse);
      controller.dispose();
    },
  );

  test(
    'an ambiguous refresh response is never retried with a consumed credential',
    () async {
      final vault = FakeAccountVault();
      final transport = FakeAuthTransport((call) {
        if (call.path == 'auth/login') return authLoginResponse();
        if (call.path == 'auth/refresh') {
          throw const ApiFailure(
            'network_unavailable',
            networkUnavailable: true,
          );
        }
        throw const ApiFailure('invalid_credentials', status: 401);
      });
      final controller = authController(transport, vault);
      await controller.initialize();
      await controller.login('person@example.com', 'a long test password');
      await expectLater(controller.listSessions(), throwsA(isA<ApiFailure>()));
      expect(vault.record.session!.rotationPending, isTrue);
      expect(controller.requiresSignIn, isTrue);
      expect(controller.workspaceId, isNotNull);
      await expectLater(controller.listSessions(), throwsA(isA<ApiFailure>()));
      expect(
        transport.calls.where((call) => call.path == 'auth/refresh'),
        hasLength(1),
      );
      final restarted = authController(transport, vault);
      final count = transport.calls.length;
      await restarted.initialize();
      expect(restarted.requiresSignIn, isTrue);
      expect(transport.calls.length, count);
      controller.dispose();
      restarted.dispose();
    },
  );

  test('a late unauthorized response reuses the token already rotated by another request', () async {
    final lateReply = Completer<Map<String, dynamic>>();
    var oldRequests = 0;
    final transport = FakeAuthTransport((call) {
      if (call.path == 'auth/login') return authLoginResponse();
      if (call.path == 'auth/refresh') return authLoginResponse(token: 'b');
      if (call.token == 'a' * 43) {
        oldRequests++;
        if (oldRequests == 1) return lateReply.future;
        throw const ApiFailure('invalid_credentials', status: 401);
      }
      return {'sessions': <Map<String, dynamic>>[]};
    });
    final controller = authController(transport, FakeAccountVault());
    await controller.initialize();
    await controller.login('person@example.com', 'a long test password');
    final first = controller.listSessions();
    await controller.listSessions();
    lateReply.completeError(
      const ApiFailure('invalid_credentials', status: 401),
    );
    await first;
    expect(
      transport.calls.where((call) => call.path == 'auth/refresh'),
      hasLength(1),
    );
    expect(controller.session!.accessToken, 'b' * 43);
    expect(controller.requiresSignIn, isFalse);
    controller.dispose();
  });

  test('confirmed revocation clears active credentials while offline enrollment stays available', () async {
    final vault = FakeAccountVault(
      AccountRecord(server: testServer, session: savedAuthSession()),
    );
    final offline = authController(
      FakeAuthTransport(
        (call) => throw const ApiFailure(
          'network_unavailable',
          networkUnavailable: true,
        ),
      ),
      vault,
    );
    await offline.initialize();
    expect(offline.isOffline, isTrue);
    expect(offline.user!.id, 'account-1');
    expect(offline.workspaceId, isNotNull);
    offline.dispose();
    final revoked = authController(
      FakeAuthTransport(
        (call) => throw const ApiFailure('invalid_credentials', status: 401),
      ),
      vault,
    );
    await revoked.initialize();
    expect(revoked.user, isNull);
    expect(vault.record.session, isNull);
    expect(revoked.requiresSignIn, isTrue);
    revoked.dispose();
  });

  test('expired access credentials still permit enrolled offline data without attempting rotation', () async {
    final cached = AuthSession.fromJson({
      ...savedAuthSession().toJson(),
      'expiresAt': authNow.subtract(const Duration(days: 1)).toIso8601String(),
    });
    final transport = FakeAuthTransport(
      (call) => throw const ApiFailure(
        'network_unavailable',
        networkUnavailable: true,
      ),
    );
    final controller = authController(
      transport,
      FakeAccountVault(AccountRecord(server: testServer, session: cached)),
    );
    await controller.initialize();
    expect(controller.isOffline, isTrue);
    expect(controller.workspaceId, isNotNull);
    expect(transport.calls.map((call) => call.path), ['auth/me']);
    controller.dispose();
  });

  test(
    'logout cannot claim success while protected credential removal fails',
    () async {
      final vault = FakeAccountVault();
      final transport = FakeAuthTransport((call) => authLoginResponse());
      final controller = authController(transport, vault);
      await controller.initialize();
      await controller.login('person@example.com', 'a long test password');
      vault.failWriteNumber = 2;
      await expectLater(controller.logout(), throwsStateError);
      expect(controller.user!.id, 'account-1');
      expect(vault.record.session, isNotNull);
      expect(
        transport.calls.where((call) => call.path == 'auth/logout'),
        isEmpty,
      );
      controller.dispose();
    },
  );

  test('unreadable protected storage permits only local space without erasing account credentials', () async {
    final vault = FakeAccountVault(
      AccountRecord(server: testServer, session: savedAuthSession()),
    )..failRead = true;
    final transport = FakeAuthTransport(
      (call) => throw StateError('Unexpected network access'),
    );
    final controller = authController(transport, vault);
    await controller.initialize();
    expect(controller.user, isNull);
    expect(controller.workspaceId, isNull);
    expect(controller.requiresSignIn, isTrue);
    expect(controller.notice, contains('защищённый сеанс'));
    expect(vault.record.session, isNotNull);
    expect(vault.writes, isEmpty);
    expect(transport.calls, isEmpty);
    controller.dispose();
  });

  test('a restored account denied by me returns to local space instead of blocking startup', () async {
    final vault = FakeAccountVault(
      AccountRecord(server: testServer, session: savedAuthSession()),
    );
    final controller = authController(
      FakeAuthTransport(
        (call) => throw const ApiFailure('account_blocked', status: 403),
      ),
      vault,
    );
    await controller.initialize();
    expect(controller.user, isNull);
    expect(controller.workspaceId, isNull);
    expect(controller.requiresSignIn, isTrue);
    expect(vault.record.session, isNull);
    controller.dispose();
  });

  test('owner enrollment does not open an account workspace and wrong OTP does not rotate tokens', () async {
    var confirmed = false;
    final transport = FakeAuthTransport((call) {
      if (call.path == 'auth/login') {
        return authLoginResponse(owner: true, mfa: true);
      }
      if (call.path == 'auth/mfa/confirm') {
        if (call.body['code'] != '123456') {
          throw const ApiFailure('invalid_credentials', status: 401);
        }
        confirmed = true;
        return {'enabled': true};
      }
      if (call.path == 'auth/me') {
        return {
          'user': {
            'id': 'account-1',
            'email': 'account-1@example.com',
            'role': 'owner',
            'requiresMfaEnrollment': !confirmed,
          },
        };
      }
      throw StateError('Unexpected endpoint');
    });
    final controller = authController(transport, FakeAccountVault());
    await controller.initialize();
    await controller.login('owner@example.com', 'a long test password');
    expect(controller.workspaceId, isNull);
    await expectLater(
      controller.confirmMfa('654321'),
      throwsA(isA<ApiFailure>()),
    );
    expect(controller.session, isNotNull);
    expect(
      transport.calls.where((call) => call.path == 'auth/refresh'),
      isEmpty,
    );
    await controller.confirmMfa('123456');
    expect(controller.requiresMfaEnrollment, isFalse);
    expect(controller.workspaceId, isNotNull);
    controller.dispose();
  });

  test('successful MFA confirmation is not reported as failed because of a later profile read', () async {
    final transport = FakeAuthTransport((call) {
      if (call.path == 'auth/login') {
        return authLoginResponse(owner: true, mfa: true);
      }
      if (call.path == 'auth/mfa/confirm') return {'enabled': true};
      throw const ApiFailure('network_unavailable', networkUnavailable: true);
    });
    final vault = FakeAccountVault();
    final controller = authController(transport, vault);
    await controller.initialize();
    await controller.login('owner@example.com', 'a long test password');
    await controller.confirmMfa('123456');
    expect(controller.isAuthenticated, isTrue);
    expect(controller.workspaceId, isNotNull);
    expect(vault.record.session!.requiresMfaEnrollment, isFalse);
    expect(transport.calls.map((call) => call.path), [
      'auth/login',
      'auth/mfa/confirm',
    ]);
    controller.dispose();
  });

  test('verification accepts a complete fragment link and server namespaces do not collide', () async {
    final transport = FakeAuthTransport(
      (call) =>
          call.path == 'auth/login' ? authLoginResponse() : <String, dynamic>{},
    );
    final controller = authController(transport, FakeAccountVault());
    await controller.initialize();
    await controller.verifyEmail(
      'https://planivro.example/#verify=${'t' * 43}',
    );
    expect(transport.calls.last.body, {'token': 't' * 43});
    await controller.login('person@example.com', 'a long test password');
    final first = controller.workspaceId;
    await controller.logout();
    await controller.configureServer('https://another.example/v1');
    await controller.login('person@example.com', 'a long test password');
    expect(controller.workspaceId, isNot(first));
    controller.dispose();
  });
}
