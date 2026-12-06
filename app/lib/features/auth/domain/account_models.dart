Uri parseAccountServer(String value) {
  final uri = Uri.tryParse(value.trim());
  final loopback =
      uri != null &&
      const {'localhost', '127.0.0.1', '::1', '[::1]'}.contains(uri.host);
  if (uri == null ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      (uri.scheme != 'https' && !(uri.scheme == 'http' && loopback))) {
    throw const FormatException('Invalid account server address');
  }
  return uri.replace(path: uri.path.replaceFirst(RegExp(r'/+$'), ''));
}

bool validDisplayName(String value) =>
    value.trim().isNotEmpty &&
    value.trim().runes.length <= 60 &&
    !RegExp(r'[\p{C}]', unicode: true).hasMatch(value);

class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.role,
    this.displayName,
  });
  final String id;
  final String email;
  final String role;
  final String? displayName;
  String get name => displayName?.trim().isNotEmpty == true
      ? displayName!.trim()
      : email.split('@').first;

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final email = json['email'];
    final role = json['role'];
    final displayName = json['displayName'];
    if (id is! String ||
        !RegExp(r'^[A-Za-z0-9_-]{1,80}$').hasMatch(id) ||
        email is! String ||
        email.length > 254 ||
        (role != 'user' && role != 'owner') ||
        (displayName != null &&
            (displayName is! String || !validDisplayName(displayName)))) {
      throw const FormatException('Invalid account identity');
    }
    return AuthUser(
      id: id,
      email: email,
      role: role as String,
      displayName: displayName as String?,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'email': email,
    'role': role,
    'displayName': displayName,
  };
}

class AuthSession {
  const AuthSession({
    required this.user,
    required this.accessToken,
    required this.refreshToken,
    required this.sessionId,
    required this.expiresAt,
    this.requiresMfaEnrollment = false,
    this.rotationPending = false,
  });
  final AuthUser user;
  final String accessToken;
  final String refreshToken;
  final String sessionId;
  final DateTime expiresAt;
  final bool requiresMfaEnrollment;
  final bool rotationPending;

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    final access = json['accessToken'];
    final refresh = json['refreshToken'];
    final session = json['sessionId'];
    if (access is! String ||
        refresh is! String ||
        session is! String ||
        !RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(access) ||
        !RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(refresh)) {
      throw const FormatException('Invalid account session');
    }
    return AuthSession(
      user: AuthUser.fromJson(json['user'] as Map<String, dynamic>),
      accessToken: access,
      refreshToken: refresh,
      sessionId: session,
      expiresAt: DateTime.parse(json['expiresAt'] as String),
      requiresMfaEnrollment: json['requiresMfaEnrollment'] == true,
      rotationPending: json['rotationPending'] == true,
    );
  }

  AuthSession copyWith({
    AuthUser? user,
    bool? requiresMfaEnrollment,
    bool? rotationPending,
  }) => AuthSession(
    user: user ?? this.user,
    accessToken: accessToken,
    refreshToken: refreshToken,
    sessionId: sessionId,
    expiresAt: expiresAt,
    requiresMfaEnrollment: requiresMfaEnrollment ?? this.requiresMfaEnrollment,
    rotationPending: rotationPending ?? this.rotationPending,
  );

  Map<String, Object?> toJson() => {
    'user': user.toJson(),
    'accessToken': accessToken,
    'refreshToken': refreshToken,
    'sessionId': sessionId,
    'expiresAt': expiresAt.toUtc().toIso8601String(),
    'requiresMfaEnrollment': requiresMfaEnrollment,
    'rotationPending': rotationPending,
  };
}

class AccountRecord {
  const AccountRecord({this.server, this.session});
  final Uri? server;
  final AuthSession? session;
}

abstract interface class AccountVault {
  Future<AccountRecord> read();
  Future<void> write(AccountRecord record);
}
