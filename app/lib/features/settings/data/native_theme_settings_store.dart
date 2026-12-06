import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../domain/theme_settings_store.dart';

class NativeThemeSettingsStore implements ThemeSettingsStore {
  Future<File> _file() async =>
      File('${(await getApplicationSupportDirectory()).path}/theme.txt');

  @override
  Future<String?> read() async {
    final file = await _file();
    return await file.exists() ? (await file.readAsString()).trim() : null;
  }

  @override
  Future<void> write(String mode) async {
    final file = await _file();
    await file.parent.create(recursive: true);
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(mode, flush: true);
    await temporary.rename(file.path);
  }
}
