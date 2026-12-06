import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/core/network/api_failure.dart';
import 'package:planivro/features/auth/data/auth_api.dart';

import 'support/auth_fakes.dart';

void main() {
  test(
    'API mapping converts malformed account DTOs into safe response errors',
    () async {
      final invalid = isA<ApiFailure>().having(
        (error) => error.code,
        'code',
        'invalid_server_response',
      );
      final api = AuthApi(
        FakeAuthTransport((call) => {...authLoginResponse(), 'user': 12}),
      );
      await expectLater(
        api.login(testServer, 'person@example.com', 'a long test password'),
        throwsA(invalid),
      );
      expect(() => api.userFromResponse({'user': null}), throwsA(invalid));
      expect(
        () => api.userFromResponse({
          'user': {
            'id': 'user',
            'email': 'user@example.com',
            'role': 'invalid',
          },
        }),
        throwsA(invalid),
      );
    },
  );

  test('controller maps server input validation without leaking a domain exception into UI', () async {
    final controller = authController(
      FakeAuthTransport((call) => authLoginResponse()),
      FakeAccountVault(),
    );
    await controller.initialize();
    await expectLater(
      controller.configureServer('http://remote.example/v1'),
      throwsA(
        isA<ApiFailure>().having(
          (error) => error.code,
          'code',
          'invalid_server_url',
        ),
      ),
    );
    controller.dispose();
  });
}
