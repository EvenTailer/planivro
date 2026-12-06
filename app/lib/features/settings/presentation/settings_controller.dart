import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../domain/theme_settings_store.dart';
import '../../../shared/ui/appearance_catalog.dart';

class SettingsController extends ChangeNotifier {
  SettingsController({this.store});
  final ThemeSettingsStore? store;
  ThemeMode mode = ThemeMode.system;
  String appearanceId = 'creative';
  bool motionEnabled = true;
  bool saving = false;
  String? notice;
  bool _disposed = false;

  Future<void> load() async {
    try {
      final value = await store?.read();
      if (_disposed) return;
      if (value != null && value.startsWith('{')) {
        final saved = jsonDecode(value);
        if (saved is! Map<String, dynamic> ||
            saved['version'] != 1 ||
            saved['appearance'] is! String ||
            !PlanivroAppearance.contains(saved['appearance'] as String) ||
            saved['motion'] is! bool) {
          throw const FormatException('Invalid appearance preferences');
        }
        final savedMode = ThemeMode.values
            .where((item) => item.name == saved['mode'])
            .firstOrNull;
        if (savedMode == null) {
          throw const FormatException('Invalid appearance mode');
        }
        mode = savedMode;
        appearanceId = saved['appearance'] as String;
        motionEnabled = saved['motion'] as bool;
      } else {
        // Existing installations stored only a light/dark/system string.
        mode =
            ThemeMode.values.where((item) => item.name == value).firstOrNull ??
            ThemeMode.system;
      }
    } catch (_) {
      notice = 'Настройки не удалось прочитать. Используется системная тема.';
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> setTheme(ThemeMode next) async {
    if (_disposed || saving || next == mode) return;
    await _save(next, appearanceId, motionEnabled);
  }

  Future<void> setAppearance(String next) async {
    if (!PlanivroAppearance.contains(next)) {
      throw ArgumentError.value(next, 'appearance');
    }
    if (_disposed || saving || next == appearanceId) return;
    await _save(mode, next, motionEnabled);
  }

  Future<void> setMotionEnabled(bool next) async {
    if (_disposed || saving || next == motionEnabled) return;
    await _save(mode, appearanceId, next);
  }

  Future<void> _save(
    ThemeMode nextMode,
    String nextAppearance,
    bool nextMotion,
  ) async {
    saving = true;
    notifyListeners();
    try {
      await store?.write(
        jsonEncode({
          'version': 1,
          'mode': nextMode.name,
          'appearance': nextAppearance,
          'motion': nextMotion,
        }),
      );
      if (_disposed) return;
      mode = nextMode;
      appearanceId = nextAppearance;
      motionEnabled = nextMotion;
      notice = null;
    } catch (_) {
      notice =
          'Настройки не удалось сохранить. Предыдущее оформление сохранено.';
      rethrow;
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
