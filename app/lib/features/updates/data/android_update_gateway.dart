import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as path;

import '../domain/android_release.dart';
import 'apk_delta.dart';

const productionAndroidUpdateFeed =
    'https://api.gramilya.xyz/updates/android/latest.json';

class HttpAndroidUpdateGateway implements AndroidUpdateGateway {
  HttpAndroidUpdateGateway({Uri? feed, HttpClient? client})
    : feed = feed ?? Uri.parse(productionAndroidUpdateFeed),
      _client = client ?? HttpClient() {
    final local =
        this.feed.scheme == 'http' &&
        (this.feed.host == '127.0.0.1' || this.feed.host == 'localhost');
    if ((!local && this.feed.scheme != 'https') ||
        this.feed.userInfo.isNotEmpty ||
        this.feed.query.isNotEmpty ||
        this.feed.fragment.isNotEmpty ||
        !this.feed.path.endsWith('/latest.json')) {
      throw const UpdateFailure('invalid_source');
    }
  }

  final Uri feed;
  final HttpClient _client;
  HttpClient? _download;
  bool _cancelled = false;

  Future<HttpClientResponse> _get(HttpClient client, Uri uri) async {
    final request = await client
        .getUrl(uri)
        .timeout(const Duration(seconds: 20));
    request.followRedirects = false;
    request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
    return request.close().timeout(const Duration(seconds: 20));
  }

  @override
  Future<AndroidRelease?> latest() async {
    try {
      final response = await _get(_client, feed);
      if (response.statusCode == 404) {
        await response.drain<void>().timeout(const Duration(seconds: 20));
        return null;
      }
      if (response.statusCode != 200) throw const UpdateFailure('check_failed');
      final bytes = <int>[];
      await for (final chunk in response.timeout(const Duration(seconds: 20))) {
        if (bytes.length + chunk.length > 16384) {
          throw const UpdateFailure('invalid_manifest');
        }
        bytes.addAll(chunk);
      }
      final json = jsonDecode(utf8.decode(bytes));
      if (json is! Map<String, dynamic>) {
        throw const UpdateFailure('invalid_manifest');
      }
      return AndroidRelease.fromJson(json);
    } on UpdateFailure {
      rethrow;
    } on FormatException {
      throw const UpdateFailure('invalid_manifest');
    } catch (_) {
      throw const UpdateFailure('check_failed');
    }
  }

  @override
  Future<String> download(
    AndroidRelease release,
    InstalledAndroidApp installed,
    void Function(double) onProgress,
  ) async {
    if (_download != null) throw const UpdateFailure('download_failed');
    _cancelled = false;
    final client = HttpClient();
    _download = client;
    final directory = installed.cacheDirectory;
    final folder = Directory(directory);
    final target = File(path.join(directory, 'update-${release.build}.apk'));
    final partial = File('${target.path}.part');
    final patch = File('${target.path}.delta.part');
    try {
      await folder.create(recursive: true);
      final usedDelta = await _tryDelta(
        client,
        release,
        installed,
        patch,
        partial,
        onProgress,
      );
      if (!usedDelta) {
        _checkCancelled();
        onProgress(0);
        await _fetchFile(
          client,
          release.fileName,
          release.bytes,
          partial,
          onProgress,
        );
        if (await sha256File(partial) != release.sha256) {
          throw const UpdateFailure('integrity');
        }
      }
      _checkCancelled();
      await partial.rename(target.path);
      return target.path;
    } on UpdateFailure {
      rethrow;
    } catch (_) {
      throw UpdateFailure(_cancelled ? 'cancelled' : 'download_failed');
    } finally {
      client.close(force: true);
      await _deletePartial(patch);
      await _deletePartial(partial);
      _download = null;
    }
  }

  Future<bool> _tryDelta(
    HttpClient client,
    AndroidRelease release,
    InstalledAndroidApp installed,
    File patch,
    File reconstructed,
    void Function(double) onProgress,
  ) async {
    final delta = release.delta;
    final sourceApk = installed.sourceApk;
    if (delta == null ||
        delta.fromBuild != installed.build ||
        sourceApk == null) {
      return false;
    }
    try {
      final base = File(sourceApk);
      if (await sha256File(base) != delta.baseSha256) return false;
      _checkCancelled();
      await _fetchFile(
        client,
        delta.fileName(release.build),
        delta.bytes,
        patch,
        onProgress,
      );
      if (await sha256File(patch) != delta.sha256) return false;
      _checkCancelled();
      return await _rebuildApk(base, patch, reconstructed, release);
    } catch (_) {
      _checkCancelled();
      return false;
    } finally {
      await _deletePartial(patch);
    }
  }

  Future<void> _fetchFile(
    HttpClient client,
    String fileName,
    int expectedBytes,
    File file,
    void Function(double) onProgress,
  ) async {
    final response = await _get(client, feed.resolve(fileName));
    if (response.statusCode != 200 ||
        (response.contentLength >= 0 &&
            response.contentLength != expectedBytes)) {
      // Release this response without waiting on an untrusted body.
      await response.listen(null).cancel();
      throw const UpdateFailure('download_failed');
    }
    final output = await file.open(mode: FileMode.write);
    try {
      var received = 0;
      await for (final chunk in response.timeout(const Duration(seconds: 30))) {
        _checkCancelled();
        received += chunk.length;
        if (received > expectedBytes) throw const UpdateFailure('integrity');
        await output.writeFrom(chunk);
        onProgress(received / expectedBytes);
      }
      _checkCancelled();
      if (received != expectedBytes) throw const UpdateFailure('integrity');
    } finally {
      await output.close();
    }
  }

  void _checkCancelled() {
    if (_cancelled) throw const UpdateFailure('cancelled');
  }

  Future<void> _deletePartial(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // A cleanup failure must not obscure the download result.
    }
  }

  @override
  void cancelDownload() {
    _cancelled = true;
    _download?.close(force: true);
  }

  @override
  void close() {
    cancelDownload();
    _client.close(force: true);
  }
}

Future<bool> _rebuildApk(
  File base,
  File patch,
  File output,
  AndroidRelease release,
) => Isolate.run(() async {
  applyApkDelta(base, patch, output, release.bytes);
  return await sha256File(output) == release.sha256;
});
