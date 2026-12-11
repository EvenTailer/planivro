import 'package:flutter/services.dart';

import '../domain/android_release.dart';

class NativeAndroidUpdates implements AndroidUpdatePlatform {
  static const _channel = MethodChannel('planivro/updates');

  @override
  Future<InstalledAndroidApp> installed() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'installed',
      );
      if (result == null) throw const UpdateFailure('platform');
      return InstalledAndroidApp(
        result['version'] as String,
        result['build'] as int,
        result['sdk'] as int,
        result['cacheDirectory'] as String,
        sourceApk: result['sourceApk'] as String?,
      );
    } catch (_) {
      throw const UpdateFailure('platform');
    }
  }

  @override
  Future<bool> install(String path, AndroidRelease release) async {
    try {
      final result = await _channel.invokeMethod<String>('install', {
        'path': path,
        'sha256': release.sha256,
        'build': release.build,
        'bytes': release.bytes,
      });
      if (result == 'opened') return true;
      if (result == 'permission_required') return false;
      throw const UpdateFailure('platform');
    } on PlatformException catch (failure) {
      throw UpdateFailure(failure.code);
    }
  }
}
