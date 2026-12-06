import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/core/network/api_failure.dart';
import 'package:planivro/features/administration/presentation/administration_controller.dart';

import 'support/auth_fakes.dart';

void main() {
  test('owner controls use authenticated owner routes and keep server denial visible', () async {
    var deny = false;
    final transport = FakeAuthTransport((call) {
      if (call.path == 'auth/login') return authLoginResponse(owner: true);
      if (deny) throw const ApiFailure('owner_required', status: 403);
      if (call.path.startsWith('owner/users?')) {
        return {
          'users': [
            {
              'id': 'target',
              'email': 'user@example.com',
              'role': 'user',
              'status': 'active',
            },
          ],
        };
      }
      if (call.path.startsWith('owner/audit?')) {
        return {'events': <Map<String, dynamic>>[]};
      }
      throw StateError('Unexpected route ${call.path}');
    });
    final account = authController(transport, FakeAccountVault());
    await account.initialize();
    await account.login('owner@example.com', 'test-password');
    final owner = AdministrationController(account);
    await owner.load();
    expect(owner.users.single['id'], 'target');
    expect(
      transport.calls
          .where((call) => call.path.startsWith('owner/'))
          .every((call) => call.token != null),
      isTrue,
    );
    deny = true;
    await owner.load(25);
    expect(owner.offset, 0);
    expect(owner.error, isNotNull);
    expect(owner.busy, isFalse);
    owner.dispose();
    account.dispose();
  });
}
