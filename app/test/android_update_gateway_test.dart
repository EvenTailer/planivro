import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/features/updates/data/android_update_gateway.dart';
import 'package:planivro/features/updates/data/apk_delta.dart';
import 'package:planivro/features/updates/domain/android_release.dart';

Map<String, Object?> updateManifest() => {
  'format': 1,
  'packageName': 'com.eventailer.planivro',
  'version': '0.1.6',
  'versionCode': 7,
  'minimumSdk': 24,
  'file': 'planivro-7.apk',
  'sizeBytes': 4,
  'sha256': sha256.convert([1, 2, 3, 4]).toString(),
  'notes': 'Исправления',
};

void main() {
  test('release contract rejects foreign packages, path traversal and malformed integrity fields', () {
    for (final change in [
      {'packageName': 'foreign.app'},
      {'file': '../planivro-7.apk'},
      {'sha256': 'bad'},
      {'sizeBytes': 400 * 1024 * 1024},
      {'versionCode': -1},
      {'minimumSdk': '24'},
    ]) {
      expect(
        () => AndroidRelease.fromJson({...updateManifest(), ...change}),
        throwsA(isA<UpdateFailure>()),
      );
    }
    expect(
      () => HttpAndroidUpdateGateway(
        feed: Uri.parse('http://example.com/latest.json'),
      ),
      throwsA(isA<UpdateFailure>()),
    );
  });

  test('real HTTP exchange downloads bounded bytes and rejects redirects and interrupted content', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final directory = await Directory.systemTemp.createTemp(
      'planivro-update-test-',
    );
    var mode = 'valid';
    var redirectedRequests = 0;
    final gateway = HttpAndroidUpdateGateway(
      feed: Uri.parse(
        'http://127.0.0.1:${server.port}/updates/android/latest.json',
      ),
    );
    addTearDown(() async {
      gateway.close();
      await server.close(force: true);
      await directory.delete(recursive: true);
    });
    server.listen((request) async {
      try {
        if (request.uri.path.endsWith('latest.json')) {
          if (mode == 'unpublished') {
            request.response.statusCode = 404;
          } else {
            request.response.headers.contentType = ContentType.json;
            request.response.write(jsonEncode(updateManifest()));
          }
        } else if (request.uri.path == '/redirected') {
          redirectedRequests++;
        } else if (mode == 'redirect') {
          request.response.statusCode = 302;
          request.response.headers.set(
            HttpHeaders.locationHeader,
            '/redirected',
          );
        } else {
          request.response.headers.chunkedTransferEncoding = true;
          request.response.add(mode == 'truncated' ? [1, 2] : [1, 2, 3, 4]);
        }
        await request.response.close();
      } catch (_) {
        /* A rejected/cancelled client may have closed its socket. */
      }
    });
    final release = (await gateway.latest())!;
    final installed = InstalledAndroidApp('0.1.5', 6, 36, directory.path);
    final progress = <double>[];
    final downloaded = await gateway.download(release, installed, progress.add);
    expect(await File(downloaded).readAsBytes(), [1, 2, 3, 4]);
    expect(progress.last, 1);
    for (final failure in ['redirect', 'truncated']) {
      mode = failure;
      await expectLater(
        gateway.download(release, installed, (_) {}),
        throwsA(isA<UpdateFailure>()),
      );
      expect(await File(downloaded).readAsBytes(), [1, 2, 3, 4]);
      expect(await File('$downloaded.part').exists(), isFalse);
    }
    expect(redirectedRequests, 0);
    mode = 'unpublished';
    expect(await gateway.latest(), isNull);
  });

  test('uses only a compatible patch, verifies reconstruction and falls back safely', () async {
    final directory = await Directory.systemTemp.createTemp(
      'planivro-delta-test-',
    );
    final base = File('${directory.path}/base.apk');
    final unchanged = List.generate(256, (index) => index);
    final baseBytes = [99, ...unchanged];
    final target = [...unchanged, 42];
    await base.writeAsBytes(baseBytes);
    List<int> u32(int value) =>
        (ByteData(4)..setUint32(0, value, Endian.little)).buffer.asUint8List();
    final patch = [
      ...u32(apkDeltaMagic),
      1,
      ...u32(unchanged.length),
      ...u32(1),
      0,
      ...u32(1),
      42,
    ];
    final patchName = 'planivro-6-to-7.delta';
    final hit = <String>[];
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final gateway = HttpAndroidUpdateGateway(
      feed: Uri.parse(
        'http://127.0.0.1:${server.port}/updates/android/latest.json',
      ),
    );
    final installed = InstalledAndroidApp(
      '0.1.5',
      6,
      36,
      '${directory.path}/updates',
      sourceApk: base.path,
    );
    addTearDown(() async {
      gateway.close();
      await server.close(force: true);
      await directory.delete(recursive: true);
    });
    final databasePath = '${directory.path}/workspace_personal.sqlite';
    final workspace = await WorkspaceFactory.open(
      databasePath: databasePath,
      accountId: 'personal',
    );
    final task = PlanivroTask(id: 'task', title: 'Offline task');
    final note = PlanivroNote(
      id: 'note',
      title: 'Offline note',
      deltaJson: '[{"insert":"Text typed offline\\n"}]',
    );
    const draft = TaskDraft(title: 'Unsent task draft');
    int queued;
    try {
      await workspace.saveTask(task);
      await workspace.saveNote(note);
      await workspace.saveTaskDraft(draft);
      await workspace.flushPendingWrites();
      queued = workspace.pendingChangesCount;
      expect(queued, 2);
    } finally {
      await workspace.close();
      workspace.dispose();
    }
    var mode = 'valid';
    server.listen((request) async {
      final name = request.uri.pathSegments.last;
      hit.add(name);
      try {
        if (name == patchName && mode == 'missing') {
          request.response.statusCode = HttpStatus.notFound;
        } else {
          request.response.add(switch ((name == patchName, mode)) {
            (false, _) => target,
            (true, 'truncated') => patch.take(9).toList(),
            (true, 'corrupt') ||
            (true, 'different target') => [...patch.take(patch.length - 1), 41],
            (true, 'out of bounds') => [
              ...patch.take(9),
              ...u32(256),
              ...patch.skip(13),
            ],
            _ => patch,
          });
        }
        await request.response.close();
      } on IOException {
        // Cancellation can close the connection while the server is writing.
      }
    });
    for (final scenario in [
      'valid',
      'missing',
      'truncated',
      'corrupt',
      'different target',
      'out of bounds',
      'wrong base',
      'invalid manifest',
      'cancelled',
    ]) {
      mode = scenario;
      hit.clear();
      final expectedPatch = switch (mode) {
        'different target' => [...patch.take(patch.length - 1), 41],
        'out of bounds' => [...patch.take(9), ...u32(256), ...patch.skip(13)],
        _ => patch,
      };
      final release = AndroidRelease.fromJson({
        ...updateManifest(),
        'sizeBytes': target.length,
        'sha256': sha256.convert(target).toString(),
        'delta': {
          'fromVersionCode': 6,
          'file': mode == 'invalid manifest' ? '../$patchName' : patchName,
          'sizeBytes': patch.length,
          'baseSha256': mode == 'wrong base'
              ? 'a' * 64
              : sha256.convert(baseBytes).toString(),
          'sha256': sha256.convert(expectedPatch).toString(),
        },
      });
      final transfer = gateway.download(release, installed, (progress) {
        if (mode == 'cancelled' && progress > 0) gateway.cancelDownload();
      });
      if (mode == 'cancelled') {
        await expectLater(
          transfer,
          throwsA(
            isA<UpdateFailure>().having(
              (error) => error.code,
              'code',
              'cancelled',
            ),
          ),
        );
      } else {
        expect(await File(await transfer).readAsBytes(), target, reason: mode);
      }
      expect(hit, switch (mode) {
        'valid' || 'cancelled' => [patchName],
        'wrong base' || 'invalid manifest' => ['planivro-7.apk'],
        _ => [patchName, 'planivro-7.apk'],
      }, reason: mode);
      expect(
        await Directory(installed.cacheDirectory)
            .list()
            .where((file) => file.path.endsWith('.part'))
            .isEmpty,
        isTrue,
      );
      expect(await base.readAsBytes(), baseBytes);
    }
    final reopened = await WorkspaceFactory.open(
      databasePath: databasePath,
      accountId: 'personal',
    );
    try {
      expect(reopened.tasks.single.title, task.title);
      expect(reopened.notes.single.title, note.title);
      expect(reopened.notes.single.deltaJson, note.deltaJson);
      expect(reopened.taskDraft!.toJson(), draft.toJson());
      expect(reopened.pendingChangesCount, queued);
    } finally {
      await reopened.close();
      reopened.dispose();
    }
  });
}
