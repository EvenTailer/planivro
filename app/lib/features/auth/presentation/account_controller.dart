import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/json_api.dart';
import '../data/auth_api.dart';
import '../domain/account_models.dart';

class AccountController extends ChangeNotifier {
  AccountController({
    required this.api,
    required this.vault,
    this.initialServerUrl = '',
    this.mailActionsEnabled = false,
    this.passwordRecoveryEnabled = false,
  });
  final AuthApi api;
  final AccountVault vault;
  final String initialServerUrl;
  final bool mailActionsEnabled;
  final bool passwordRecoveryEnabled;
  AccountRecord _record = const AccountRecord();
  Future<void> _vaultTail = Future.value();
  Future<AuthSession>? _refreshFuture;
  int _refreshEpoch = -1;
  int _epoch = 0;
  bool _disposed = false;
  int _busyOperations = 0;
  bool get busy => _busyOperations > 0;
  bool isOffline = false;
  bool requiresSignIn = false;
  bool protectedSessionReadFailed = false;
  String? notice;

  Uri? get server => _record.server;
  AuthSession? get session => _record.session;
  AuthUser? get user => session?.user;
  bool get isAuthenticated =>
      session != null && !requiresSignIn && !requiresMfaEnrollment;
  bool get hasWorkspaceAccess =>
      session != null &&
      !requiresMfaEnrollment &&
      (!requiresSignIn || session!.rotationPending);
  bool get requiresMfaEnrollment => session?.requiresMfaEnrollment ?? false;
  String? get workspaceId => !hasWorkspaceAccess || server == null
      ? null
      : const Uuid().v5(
          Namespace.url.value,
          '${server.toString()}|${user!.id}',
        );

  Future<void> initialize() async {
    try {
      _record = await vault.read();
      protectedSessionReadFailed = false;
    } catch (_) {
      protectedSessionReadFailed = true;
      _record = AccountRecord(
        server: initialServerUrl.isEmpty
            ? null
            : _parseServer(initialServerUrl),
      );
      requiresSignIn = true;
      notice = 'Не удалось прочитать защищённый сеанс. Войдите снова. Данные аккаунтов сохранены отдельно.';
      _notify();
      return;
    }
    if (server == null && initialServerUrl.isNotEmpty) {
      _record = AccountRecord(server: _parseServer(initialServerUrl));
    }
    if (session == null) return;
    if (server == null) throw const ApiFailure('invalid_saved_account');
    if (session!.rotationPending) {
      requiresSignIn = true;
      isOffline = true;
      notice = 'Локальные данные доступны. Подтвердите вход при подключении к интернету, чтобы возобновить синхронизацию.';
      _notify();
      return;
    }
    try {
      await refreshProfile();
    } on ApiFailure catch (error) {
      if (!isOffline &&
          error.status != 401 &&
          !(error.status == 403 && session == null)) {
        rethrow;
      }
    }
  }

  Future<void> configureServer(String value) async {
    if (session != null) throw const ApiFailure('sign_out_first');
    final next = _parseServer(value);
    final epoch = ++_epoch;
    await _persist(AccountRecord(server: next), epoch);
    requiresSignIn = false;
    notice = null;
    _notify();
  }

  Future<void> login(
    String email,
    String password, {
    String? totp,
    String deviceName = 'Planivro',
  }) => _perform(() async {
    final endpoint = _endpoint();
    final previous = session;
    final epoch = ++_epoch;
    final next = await api.login(
      endpoint,
      email,
      password,
      totp: totp,
      deviceName: deviceName,
    );
    _check(epoch);
    await _persist(AccountRecord(server: endpoint, session: next), epoch);
    isOffline = false;
    requiresSignIn = false;
    notice = null;
    _notify();
    if (previous != null && previous.sessionId != next.sessionId) {
      try {
        await api.call(endpoint, 'logout', token: previous.accessToken);
      } catch (_) {
        // New credentials are durable; old device sessions remain revocable.
      }
    }
  });

  Future<void> register(String email, String password, {String? displayName}) =>
      _perform(() async {
        await api.call(
          _endpoint(),
          'register',
          body: {
            'email': email.trim(),
            'password': password,
            if (displayName != null) 'displayName': displayName.trim(),
          },
        );
      });

  Future<void> updateDisplayName(String name) => _perform(() async {
    final epoch = _epoch;
    final result = await authenticated(
      'profile',
      method: 'PATCH',
      body: {'displayName': name.trim()},
    );
    _check(epoch);
    if (result['displayName'] is! String) {
      throw const ApiFailure('invalid_server_response');
    }
    final user = AuthUser.fromJson({
      ...session!.user.toJson(),
      'displayName': result['displayName'],
    });
    await _persist(
      AccountRecord(
        server: server,
        session: session!.copyWith(user: user),
      ),
      epoch,
    );
  });

  Future<void> verifyEmail(String value) => _perform(() async {
    await api.call(
      _endpoint(),
      'verify',
      body: {'token': _actionToken(value, 'verify')},
    );
  });

  Future<void> forgotPassword(String email) => _perform(() async {
    await api.call(
      _endpoint(),
      'forgot-password',
      body: {'email': email.trim()},
    );
  });

  Future<void> resetPassword(String token, String password) =>
      _perform(() async {
        await api.call(
          _endpoint(),
          'reset-password',
          body: {'token': _actionToken(token, 'reset'), 'password': password},
        );
      });

  Future<void> refreshProfile() async {
    final epoch = _epoch;
    try {
      final response = await authenticated('me', method: 'GET');
      _check(epoch);
      final nextUser = api.userFromResponse(response);
      if (nextUser.id != user?.id) {
        throw const ApiFailure('invalid_server_response');
      }
      await _persist(
        AccountRecord(
          server: server,
          session: session!.copyWith(
            user: nextUser,
            requiresMfaEnrollment:
                (response['user'] as Map)['requiresMfaEnrollment'] == true,
          ),
        ),
        epoch,
      );
      isOffline = false;
      notice = null;
      _notify();
    } on ApiFailure catch (error) {
      if (error.networkUnavailable ||
          (error.status ?? 0) >= 500 ||
          error.code == 'invalid_server_response' ||
          error.code == 'tls_error') {
        isOffline = true;
        notice = error.code == 'tls_error'
            ? 'Не удалось проверить сертификат сервера. Соединение отклонено; доступны только локальные данные.'
            : 'Нет связи с сервером. Данные этого аккаунта доступны на устройстве.';
        _notify();
      }
      rethrow;
    }
  }

  Future<void> logout({bool revokeRemote = true}) => _performResult(() async {
    final previous = session;
    final endpoint = server;
    final epoch = ++_epoch;
    await _persist(AccountRecord(server: endpoint), epoch);
    requiresSignIn = false;
    isOffline = false;
    notice = null;
    _notify();
    if (!revokeRemote || previous == null || endpoint == null) return;
    try {
      await api.call(endpoint, 'logout', token: previous.accessToken);
    } catch (_) {
      if (epoch == _epoch) {
        notice = 'Вы вышли на этом устройстве. Серверный сеанс можно отозвать с другого устройства.';
        _notify();
      }
    }
  }, allowConcurrent: true);

  Future<List<Map<String, dynamic>>> listSessions() async {
    final response = await authenticated('sessions', method: 'GET');
    return (response['sessions'] as List).cast<Map<String, dynamic>>();
  }

  Future<void> revokeSession(String id) async {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,80}$').hasMatch(id)) {
      throw const ApiFailure('invalid_session');
    }
    await authenticated('sessions/$id', method: 'DELETE');
    if (id == session?.sessionId) await logout(revokeRemote: false);
  }

  Future<Map<String, dynamic>> setupMfa(String password) => _performResult(
    () => authenticated('mfa/setup', body: {'password': password}),
  );

  Future<void> confirmMfa(String code) => _perform(() async {
    final epoch = _epoch;
    final result = await authenticated(
      'mfa/confirm',
      body: {'code': code.trim()},
    );
    _check(epoch);
    if (result['enabled'] != true || session == null) {
      throw const ApiFailure('invalid_server_response');
    }
    await _persist(
      AccountRecord(
        server: server,
        session: session!.copyWith(requiresMfaEnrollment: false),
      ),
      epoch,
    );
    _notify();
  });

  Future<void> reauthenticate(String password, {String? totp}) =>
      _perform(() async {
        await authenticated(
          'reauthenticate',
          body: {
            'password': password,
            if (totp != null && totp.isNotEmpty) 'totp': totp,
          },
        );
      });

  Future<Map<String, dynamic>> authenticated(
    String action, {
    String method = 'POST',
    Map<String, Object?> body = const {},
    bool owner = false,
  }) async {
    var current = session;
    final endpoint = _endpoint();
    final epoch = _epoch;
    if (current?.rotationPending == true &&
        _refreshFuture != null &&
        _refreshEpoch == epoch) {
      current = await _refreshFuture!;
      _check(epoch);
    }
    if (current == null || current.rotationPending || requiresSignIn) {
      throw const ApiFailure('sign_in_required');
    }
    // Probe first: an expired local clock/token must not rotate while offline.
    // Only an actual unauthorized reply starts single-use credential rotation.
    try {
      final result = await api.call(
        endpoint,
        action,
        method: method,
        body: body,
        token: current.accessToken,
        owner: owner,
      );
      _check(epoch);
      return result;
    } on ApiFailure catch (error) {
      _check(epoch);
      if (action == 'me' && error.status == 403) {
        await _accessDenied(epoch);
        rethrow;
      }
      if (error.status != 401 ||
          const {
            'mfa/setup',
            'mfa/confirm',
            'reauthenticate',
          }.contains(action)) {
        rethrow;
      }
      final latest = session;
      final refreshed =
          latest != null &&
              !latest.rotationPending &&
              latest.accessToken != current.accessToken
          ? latest
          : await _rotate(epoch);
      _check(epoch);
      try {
        final result = await api.call(
          endpoint,
          action,
          method: method,
          body: body,
          token: refreshed.accessToken,
          owner: owner,
        );
        _check(epoch);
        return result;
      } on ApiFailure catch (retryError) {
        if (retryError.status == 401) await _accessDenied(epoch);
        rethrow;
      }
    }
  }

  Future<AuthSession> _rotate(int epoch) {
    if (_refreshFuture != null && _refreshEpoch == epoch) {
      return _refreshFuture!;
    }
    _refreshEpoch = epoch;
    late final Future<AuthSession> operation;
    operation =
        () async {
          final previous = session!;
          await _persist(
            AccountRecord(
              server: server,
              session: previous.copyWith(rotationPending: true),
            ),
            epoch,
          );
          try {
            final next = await api.refresh(_endpoint(), previous.refreshToken);
            _check(epoch);
            if (next.user.id != previous.user.id) {
              throw const ApiFailure('invalid_server_response');
            }
            await _persist(AccountRecord(server: server, session: next), epoch);
            requiresSignIn = false;
            isOffline = false;
            _notify();
            return next;
          } catch (error) {
            _check(epoch);
            if (error is ApiFailure &&
                (error.status == 401 || error.status == 403)) {
              await _accessDenied(epoch);
            } else {
              requiresSignIn = true;
              isOffline = true;
              notice = 'Локальные данные доступны. Подтвердите вход при подключении к интернету, чтобы возобновить синхронизацию.';
              _notify();
            }
            rethrow;
          }
        }().whenComplete(() {
          if (identical(_refreshFuture, operation)) _refreshFuture = null;
        });
    _refreshFuture = operation;
    return operation;
  }

  Future<void> _accessDenied(int epoch) async {
    await _persist(AccountRecord(server: server), epoch);
    requiresSignIn = true;
    notice = 'Войдите снова. Локальные данные аккаунта сохранены отдельно.';
    _notify();
  }

  Future<void> _persist(AccountRecord next, int epoch) {
    final operation = _vaultTail.then((_) async {
      _check(epoch);
      await vault.write(next);
      _check(epoch);
      protectedSessionReadFailed = false;
      _record = next;
    });
    _vaultTail = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }

  Future<void> _perform(Future<void> Function() action) =>
      _performResult(action);

  Future<T> _performResult<T>(
    Future<T> Function() action, {
    bool allowConcurrent = false,
  }) async {
    if (busy && !allowConcurrent) throw const ApiFailure('account_busy');
    _busyOperations++;
    _notify();
    try {
      return await action();
    } finally {
      _busyOperations--;
      _notify();
    }
  }

  Uri _endpoint() =>
      server ?? (throw const ApiFailure('server_not_configured'));

  Uri _parseServer(String value) {
    try {
      return parseAccountServer(value);
    } on FormatException {
      throw const ApiFailure('invalid_server_url');
    }
  }

  void _check(int epoch) {
    if (_disposed || epoch != _epoch) throw const ApiFailure('account_changed');
  }

  String _actionToken(String value, String purpose) {
    final trimmed = value.trim();
    if (RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(trimmed)) return trimmed;
    final uri = Uri.tryParse(trimmed);
    final fragment = uri == null
        ? const <String, String>{}
        : Uri.splitQueryString(uri.fragment);
    final token = fragment[purpose] ?? uri?.queryParameters['token'];
    if (token == null || !RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(token)) {
      throw const ApiFailure('invalid_action_link');
    }
    return token;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _epoch++;
    super.dispose();
  }
}
