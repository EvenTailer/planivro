import 'dart:convert';

import '../../../core/security/secure_session_store.dart';
import '../domain/account_models.dart';

class SecureAccountVault implements AccountVault {
  SecureAccountVault(this.storage);
  final SecureSessionStore storage;

  @override
  Future<AccountRecord> read() async {
    final value = await storage.read();
    if (value == null) return const AccountRecord();
    final json = jsonDecode(value) as Map<String, dynamic>;
    if (json['session'] != null && json['server'] == null) {
      throw const FormatException('Saved account has no server');
    }
    return AccountRecord(
      server: json['server'] == null
          ? null
          : parseAccountServer(json['server'] as String),
      session: json['session'] == null
          ? null
          : AuthSession.fromJson(json['session'] as Map<String, dynamic>),
    );
  }

  @override
  Future<void> write(AccountRecord record) => storage.write(
    jsonEncode({
      'server': record.server?.toString(),
      'session': record.session?.toJson(),
    }),
  );
}
