import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/features/updates/data/android_update_gateway.dart';
import 'package:planivro/features/updates/domain/android_release.dart';

Map<String, Object?> updateManifest() => {
  'format': 1,
  'packageName': 'com.eventailer.planivro',
  'version': '0.1.6',
  'versionCode': 7,
  'minimumSdk': 24,
  'file': 'planivro-7.apk',
  'sizeBytes': 4,
  'sha256': 'a' * 64,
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
    final progress = <double>[];
    final downloaded = await gateway.download(
      release,
      directory.path,
      progress.add,
    );
    expect(await File(downloaded).readAsBytes(), [1, 2, 3, 4]);
    expect(progress.last, 1);
    for (final failure in ['redirect', 'truncated']) {
      mode = failure;
      await expectLater(
        gateway.download(release, directory.path, (_) {}),
        throwsA(isA<UpdateFailure>()),
      );
      expect(await File(downloaded).readAsBytes(), [1, 2, 3, 4]);
      expect(await File('$downloaded.part').exists(), isFalse);
    }
    expect(redirectedRequests, 0);
    mode = 'unpublished';
    expect(await gateway.latest(), isNull);
  });
}
