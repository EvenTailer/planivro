import 'dart:async';

import 'package:planivro/core/network/json_api.dart';
import 'package:planivro/features/auth/data/auth_api.dart';
import 'package:planivro/features/auth/domain/account_models.dart';
import 'package:planivro/features/auth/presentation/account_controller.dart';

class AuthCall {
  const AuthCall(this.server, this.path, this.method, this.body, this.token);
  final Uri server;
  final String path;
  final String method;
  final Map<String, Object?> body;
  final String? token;
}

class FakeAuthTransport implements JsonApi {
  FakeAuthTransport(this.handler);
  final FutureOr<Map<String, dynamic>> Function(AuthCall call) handler;
  final List<AuthCall> calls = [];

  @override
  Future<Map<String, dynamic>> send(
    Uri server,
    String path, {
    String method = 'POST',
    Map<String, Object?> body = const {},
    String? token,
  }) async {
    final call = AuthCall(server, path, method, body, token);
    calls.add(call);
    return handler(call);
  }
}

class FakeAccountVault implements AccountVault {
  FakeAccountVault([this.record = const AccountRecord()]);
  AccountRecord record;
  final List<AccountRecord> writes = [];
  Completer<void>? writeGate;
  int? failWriteNumber;
  bool failRead = false;

  @override
  Future<AccountRecord> read() async {
    if (failRead) throw StateError('fake vault read failed');
    return record;
  }

  @override
  Future<void> write(AccountRecord value) async {
    writes.add(value);
    if (writeGate != null) await writeGate!.future;
    if (failWriteNumber == writes.length) {
      throw StateError('fake vault write failed');
    }
    record = value;
  }
}

final authNow = DateTime.utc(2026, 12, 6, 12);
final testServer = Uri.parse('http://127.0.0.1:18765/v1');

Map<String, dynamic> authLoginResponse({
  String id = 'account-1',
  String token = 'a',
  bool owner = false,
  bool mfa = false,
}) => {
  'user': {
    'id': id,
    'email': '$id@example.com',
    'role': owner ? 'owner' : 'user',
  },
  'accessToken': token * 43,
  'refreshToken': token.toUpperCase() * 43,
  'sessionId': 'device-$id',
  'expiresIn': 900,
  'requiresMfaEnrollment': mfa,
};

AccountController authController(
  FakeAuthTransport transport,
  FakeAccountVault vault, {
  bool mailActionsEnabled = false,
  bool passwordRecoveryEnabled = false,
}) => AccountController(
  api: AuthApi(transport, now: () => authNow),
  vault: vault,
  initialServerUrl: testServer.toString(),
  mailActionsEnabled: mailActionsEnabled,
  passwordRecoveryEnabled: passwordRecoveryEnabled,
);

AuthSession savedAuthSession({bool pending = false}) => AuthSession.fromJson({
  ...authLoginResponse(),
  'expiresAt': authNow.add(const Duration(minutes: 15)).toIso8601String(),
  'rotationPending': pending,
});
