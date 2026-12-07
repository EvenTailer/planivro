import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'api_failure.dart';
export 'api_failure.dart';

abstract interface class JsonApi {
  Future<Map<String, dynamic>> send(
    Uri server,
    String path, {
    String method = 'POST',
    Map<String, Object?> body = const {},
    String? token,
  });
}

class NativeJsonApi implements JsonApi {
  NativeJsonApi({HttpClient? client}) : _client = client ?? HttpClient();
  final HttpClient _client;

  @override
  Future<Map<String, dynamic>> send(
    Uri server,
    String path, {
    String method = 'POST',
    Map<String, Object?> body = const {},
    String? token,
  }) async {
    try {
      return await _send(
        server,
        path,
        method,
        body,
        token,
      ).timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const ApiFailure('network_unavailable', networkUnavailable: true);
    } on SocketException {
      throw const ApiFailure('network_unavailable', networkUnavailable: true);
    } on HandshakeException {
      throw const ApiFailure('tls_error');
    } on HttpException {
      throw const ApiFailure('network_unavailable', networkUnavailable: true);
    } on FormatException {
      throw const ApiFailure('invalid_server_response');
    }
  }

  Future<Map<String, dynamic>> _send(
    Uri server,
    String path,
    String method,
    Map<String, Object?> body,
    String? token,
  ) async {
    final uri = Uri.parse('${server.toString()}/$path');
    final request = await _client.openUrl(method, uri);
    request.followRedirects = false;
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    if (token != null) {
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    }
    if (method != 'GET') {
      request.headers.contentType = ContentType.json;
      request.add(utf8.encode(jsonEncode(body)));
    }
    final response = await request.close();
    final bytes = <int>[];
    await for (final chunk in response) {
      if (bytes.length + chunk.length > 4 * 1024 * 1024) {
        throw const ApiFailure('invalid_server_response');
      }
      bytes.addAll(chunk);
    }
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, dynamic>) {
      throw const ApiFailure('invalid_server_response');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = decoded['error'];
      throw ApiFailure(
        error is Map && error['code'] is String
            ? error['code'] as String
            : 'server_error',
        status: response.statusCode,
      );
    }
    return decoded;
  }

  void close() => _client.close(force: true);
}
