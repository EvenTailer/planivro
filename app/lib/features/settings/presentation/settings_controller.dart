import 'package:material_ui/material_ui.dart';

import '../domain/theme_settings_store.dart';

class SettingsController extends ChangeNotifier {
  SettingsController({this.store});
  final ThemeSettingsStore? store;
  ThemeMode mode = ThemeMode.system;
  bool saving = false;
  String? notice;
  bool _disposed = false;

  Future<void> load() async {
    try {
      final value = await store?.read();
      if (_disposed) return;
      mode =
          ThemeMode.values.where((item) => item.name == value).firstOrNull ??
          ThemeMode.system;
    } catch (_) {
      notice = 'Настройки не удалось прочитать. Используется системная тема.';
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> setTheme(ThemeMode next) async {
    if (_disposed || saving || next == mode) return;
    saving = true;
    notifyListeners();
    try {
      await store?.write(next.name);
      if (_disposed) return;
      mode = next;
      notice = null;
    } finally {
      saving = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
