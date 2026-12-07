import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;

import '../domain/android_release.dart';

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
    String directory,
    void Function(double) onProgress,
  ) async {
    _cancelled = false;
    final client = HttpClient();
    _download = client;
    final folder = Directory(directory);
    final target = File(path.join(directory, 'update-${release.build}.apk'));
    final partial = File('${target.path}.part');
    IOSink? sink;
    try {
      await folder.create(recursive: true);
      final response = await _get(client, feed.resolve(release.fileName));
      if (response.statusCode != 200 ||
          (response.contentLength >= 0 &&
              response.contentLength != release.bytes)) {
        throw const UpdateFailure('download_failed');
      }
      sink = partial.openWrite();
      var received = 0;
      await for (final chunk in response.timeout(const Duration(seconds: 30))) {
        if (_cancelled) throw const UpdateFailure('cancelled');
        received += chunk.length;
        if (received > release.bytes) throw const UpdateFailure('integrity');
        sink.add(chunk);
        onProgress(received / release.bytes);
      }
      await sink.flush();
      await sink.close();
      sink = null;
      if (_cancelled) throw const UpdateFailure('cancelled');
      if (received != release.bytes) throw const UpdateFailure('integrity');
      await partial.rename(target.path);
      return target.path;
    } on UpdateFailure {
      rethrow;
    } catch (_) {
      throw UpdateFailure(_cancelled ? 'cancelled' : 'download_failed');
    } finally {
      client.close(force: true);
      if (identical(_download, client)) _download = null;
      try {
        await sink?.close();
      } catch (_) {
        /* Preserve the original failure. */
      }
      try {
        if (await partial.exists()) await partial.delete();
      } catch (_) {
        /* Cache cleanup must not replace the download failure. */
      }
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
