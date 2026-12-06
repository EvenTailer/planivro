import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/core/network/json_api.dart';

void main() {
  test('native transport sends UTF8 JSON and authorization to the configured API path', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final api = NativeJsonApi();
    final handled = server.first.then((request) async {
      expect(request.uri.path, '/api/v1/auth/login');
      expect(
        request.headers.value(HttpHeaders.authorizationHeader),
        'Bearer test-token',
      );
      final body = jsonDecode(await utf8.decoder.bind(request).join()) as Map;
      expect(body['password'], 'длинный пароль для теста');
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode({'message': 'Проверено'}));
      await request.response.close();
    });
    try {
      final response = await api.send(
        Uri.parse('http://127.0.0.1:${server.port}/api/v1'),
        'auth/login',
        body: {'password': 'длинный пароль для теста'},
        token: 'test-token',
      );
      expect(response['message'], 'Проверено');
      await handled;
    } finally {
      api.close();
      await server.close(force: true);
    }
  });
}
