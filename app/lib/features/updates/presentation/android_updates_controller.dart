import 'dart:io';

import 'package:flutter/foundation.dart';

import '../domain/android_release.dart';

enum UpdateStage {
  idle,
  checking,
  unpublished,
  current,
  available,
  downloading,
  installing,
  permission,
  opened,
  failed,
}

class AndroidUpdatesController extends ChangeNotifier {
  AndroidUpdatesController({required this.gateway, required this.platform});
  final AndroidUpdateGateway gateway;
  final AndroidUpdatePlatform platform;
  InstalledAndroidApp? installed;
  AndroidRelease? release;
  UpdateStage stage = UpdateStage.idle;
  String? notice;
  double progress = 0;
  String? _downloaded;
  bool _disposed = false;
  bool get busy =>
      stage == UpdateStage.checking ||
      stage == UpdateStage.downloading ||
      stage == UpdateStage.installing;
  bool get available =>
      release != null &&
      installed != null &&
      release!.build > installed!.build &&
      release!.minimumSdk <= installed!.sdk;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> check() async {
    if (_disposed || busy) return;
    stage = UpdateStage.checking;
    notice = null;
    _notify();
    try {
      final info = await platform.installed();
      final latest = await gateway.latest();
      if (_disposed) return;
      installed = info;
      if (release?.build != latest?.build) _downloaded = null;
      release = latest;
      if (latest == null) {
        stage = UpdateStage.unpublished;
      } else if (latest.build <= info.build) {
        stage = UpdateStage.current;
      } else if (latest.minimumSdk > info.sdk) {
        throw const UpdateFailure('unsupported_android');
      } else {
        stage = UpdateStage.available;
      }
    } catch (error) {
      _failure(error);
    }
    _notify();
  }

  Future<void> install(Future<bool> Function() beforeInstall) async {
    if (_disposed || busy || !available) return;
    final candidate = release!;
    stage = UpdateStage.installing;
    notice = null;
    _notify();
    try {
      if (_downloaded == null || !await File(_downloaded!).exists()) {
        stage = UpdateStage.downloading;
        progress = 0;
        notice = null;
        _notify();
        _downloaded = await gateway.download(
          candidate,
          installed!.cacheDirectory,
          (value) {
            progress = value;
            _notify();
          },
        );
      }
      if (_disposed) return;
      stage = UpdateStage.installing;
      _notify();
      if (!await beforeInstall()) {
        stage = UpdateStage.available;
        notice = 'Сначала сохраните изменения и повторите обновление.';
      } else if (!_disposed) {
        final opened = await platform.install(_downloaded!, candidate);
        if (_disposed) return;
        stage = opened ? UpdateStage.opened : UpdateStage.permission;
      }
    } catch (error) {
      _failure(error);
    }
    _notify();
  }

  void cancel() {
    if (stage == UpdateStage.downloading) gateway.cancelDownload();
  }

  void _failure(Object error) {
    if (_disposed) return;
    final code = error is UpdateFailure ? error.code : 'unknown';
    stage = code == 'cancelled' ? UpdateStage.available : UpdateStage.failed;
    notice = switch (code) {
      'cancelled' => 'Скачивание отменено.',
      'invalid_manifest' || 'invalid_source' =>
        'Не удалось проверить сведения об обновлении. Повторите позже.',
      'integrity' ||
      'signature' ||
      'package' ||
      'version' => 'Пакет не прошёл проверку. Обновление не установлено.',
      'unsupported_android' =>
        'Эта версия обновления не поддерживает вашу версию Android.',
      'check_failed' =>
        'Не удалось проверить обновления. Проверьте соединение и повторите.',
      'download_failed' => 'Не удалось скачать обновление. Проверьте соединение и свободное место.',
      _ => 'Не удалось открыть установку обновления. Повторите попытку.',
    };
    if (const {'integrity', 'signature', 'package', 'version'}.contains(code)) {
      _downloaded = null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    gateway.close();
    super.dispose();
  }
}
