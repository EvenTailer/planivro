import 'dart:convert';

import '../../../core/security/secure_session_store.dart';
import '../domain/account_models.dart';

class SecureAccountVault implements AccountVault {
  SecureAccountVault(this.storage, {this.requiredServer});
  final SecureSessionStore storage;
  final Uri? requiredServer;

  @override
  Future<AccountRecord> read() async {
    final value = await storage.read();
    if (value == null) return const AccountRecord();
    final json = jsonDecode(value) as Map<String, dynamic>;
    if (json['session'] != null && json['server'] == null) {
      throw const FormatException('Saved account has no server');
    }
    final record = AccountRecord(
      server: json['server'] == null
          ? null
          : parseAccountServer(json['server'] as String),
      session: json['session'] == null
          ? null
          : AuthSession.fromJson(json['session'] as Map<String, dynamic>),
    );
    // Never reuse credentials or workspace identity across different servers.
    // Leave the saved record untouched until a new sign-in is committed.
    return requiredServer != null && record.server != requiredServer
        ? AccountRecord(server: requiredServer)
        : record;
  }

  @override
  Future<void> write(AccountRecord record) async {
    if (requiredServer != null && record.server != requiredServer) {
      throw const FormatException('Account server cannot be changed');
    }
    await storage.write(
      jsonEncode({
        'server': record.server?.toString(),
        'session': record.session?.toJson(),
      }),
    );
  }
}
