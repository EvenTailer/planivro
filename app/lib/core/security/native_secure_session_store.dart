import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'secure_session_store.dart';

class NativeSecureSessionStore implements SecureSessionStore {
  NativeSecureSessionStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _storage;
  static const _key = 'planivro.account.v1';

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);
}
