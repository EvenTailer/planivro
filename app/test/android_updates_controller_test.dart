import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/features/updates/domain/android_release.dart';
import 'package:planivro/features/updates/presentation/android_updates_controller.dart';

const newerRelease = AndroidRelease(
  version: '0.1.6',
  build: 7,
  bytes: 4,
  sha256: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
  minimumSdk: 24,
);

class UpdateGatewayFake implements AndroidUpdateGateway {
  AndroidRelease? release = newerRelease;
  int downloads = 0;
  int checks = 0;
  UpdateFailure? checkFailure;
  Completer<String>? pending;
  @override
  Future<AndroidRelease?> latest() async {
    checks++;
    if (checkFailure != null) throw checkFailure!;
    return release;
  }

  @override
  Future<String> download(
    AndroidRelease release,
    InstalledAndroidApp installed,
    void Function(double) onProgress,
  ) async {
    downloads++;
    if (pending != null) return pending!.future;
    final file = File(
      '${installed.cacheDirectory}/update-${release.build}.apk',
    );
    await file.writeAsBytes([1, 2, 3, 4]);
    onProgress(1);
    return file.path;
  }

  @override
  void cancelDownload() {
    if (pending != null && !pending!.isCompleted) {
      pending!.completeError(const UpdateFailure('cancelled'));
    }
  }

  @override
  void close() => cancelDownload();
}

class UpdatePlatformFake implements AndroidUpdatePlatform {
  UpdatePlatformFake(this.directory);
  final String directory;
  int installs = 0;
  bool permission = false;
  String? failure;
  @override
  Future<InstalledAndroidApp> installed() async =>
      InstalledAndroidApp('0.1.5', 6, 36, directory);
  @override
  Future<bool> install(String path, AndroidRelease release) async {
    installs++;
    if (failure != null) throw UpdateFailure(failure!);
    return permission;
  }
}

void main() {
  late Directory directory;
  late UpdateGatewayFake gateway;
  late UpdatePlatformFake platform;
  late AndroidUpdatesController controller;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp(
      'planivro-update-controller-',
    );
    gateway = UpdateGatewayFake();
    platform = UpdatePlatformFake(directory.path);
    controller = AndroidUpdatesController(gateway: gateway, platform: platform);
  });
  tearDown(() async {
    controller.dispose();
    await directory.delete(recursive: true);
  });

  test('unpublished releases are distinct from up-to-date and older releases cannot install', () async {
    gateway.release = null;
    await controller.check();
    expect(controller.stage, UpdateStage.unpublished);
    expect(controller.available, isFalse);
    gateway.release = const AndroidRelease(
      version: '0.1.5',
      build: 6,
      bytes: 4,
      sha256: '',
      minimumSdk: 24,
    );
    await controller.check();
    expect(controller.stage, UpdateStage.current);
    await controller.install(() async => true);
    expect(platform.installs, 0);
  });

  test('blocked draft flush prevents installation; permission retry reuses the verified download', () async {
    await controller.check();
    await controller.install(() async => false);
    expect(platform.installs, 0);
    expect(controller.stage, UpdateStage.available);
    await controller.install(() async => true);
    expect(controller.stage, UpdateStage.permission);
    expect(gateway.downloads, 1);
    platform.permission = true;
    await controller.install(() async => true);
    expect(controller.stage, UpdateStage.opened);
    expect(gateway.downloads, 1);
    expect(platform.installs, 2);
  });

  test(
    'integrity failure never reports installation and requires a new download',
    () async {
      await controller.check();
      platform.failure = 'signature';
      await controller.install(() async => true);
      expect(controller.stage, UpdateStage.failed);
      expect(controller.notice, contains('не прошёл проверку'));
      platform.failure = null;
      platform.permission = true;
      await controller.install(() async => true);
      expect(gateway.downloads, 2);
      expect(controller.stage, UpdateStage.opened);
    },
  );

  test('cancelling a download does not invoke the installer or start duplicate work', () async {
    await controller.check();
    gateway.pending = Completer<String>();
    final downloading = controller.install(() async => true);
    await Future<void>.delayed(Duration.zero);
    await controller.install(() async => true);
    expect(gateway.downloads, 1);
    controller.cancel();
    await downloading;
    expect(controller.stage, UpdateStage.available);
    expect(platform.installs, 0);
  });
}
