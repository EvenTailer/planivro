abstract interface class ThemeSettingsStore {
  Future<String?> read();
  Future<void> write(String mode);
}
