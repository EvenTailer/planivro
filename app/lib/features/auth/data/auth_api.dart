import '../../../core/network/json_api.dart';
import '../domain/account_models.dart';

class AuthApi {
  AuthApi(this.transport, {DateTime Function()? now})
    : _now = now ?? DateTime.now;
  final JsonApi transport;
  final DateTime Function() _now;

  Future<Map<String, dynamic>> call(
    Uri server,
    String action, {
    Map<String, Object?> body = const {},
    String? token,
    String method = 'POST',
    bool owner = false,
  }) => transport.send(
    server,
    action.startsWith('sync/') ? action : '${owner ? "owner" : "auth"}/$action',
    method: method,
    body: body,
    token: token,
  );

  Future<AuthSession> login(
    Uri server,
    String email,
    String password, {
    String? totp,
    String deviceName = 'Planivro',
  }) async {
    final response = await call(
      server,
      'login',
      body: {
        'email': email.trim(),
        'password': password,
        'deviceName': deviceName,
        if (totp != null && totp.isNotEmpty) 'totp': totp,
      },
    );
    return _session(response);
  }

  Future<AuthSession> refresh(Uri server, String token) async =>
      _session(await call(server, 'refresh', body: {'refreshToken': token}));

  AuthSession _session(Map<String, dynamic> response) {
    final seconds = response['expiresIn'];
    if (seconds is! int || seconds <= 0 || seconds > 86400) {
      throw const ApiFailure('invalid_server_response');
    }
    try {
      return AuthSession.fromJson({
        ...response,
        'expiresAt': _now()
            .add(Duration(seconds: seconds))
            .toUtc()
            .toIso8601String(),
      });
    } on FormatException {
      throw const ApiFailure('invalid_server_response');
    } on TypeError {
      throw const ApiFailure('invalid_server_response');
    }
  }

  AuthUser userFromResponse(Map<String, dynamic> response) {
    try {
      return AuthUser.fromJson(response['user'] as Map<String, dynamic>);
    } on FormatException {
      throw const ApiFailure('invalid_server_response');
    } on TypeError {
      throw const ApiFailure('invalid_server_response');
    }
  }
}
