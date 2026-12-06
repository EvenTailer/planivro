abstract interface class SecureSessionStore {
  Future<String?> read();
  Future<void> write(String value);
}
