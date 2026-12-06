import 'package:flutter/foundation.dart';

import '../../../core/network/api_failure.dart';
import '../../auth/presentation/account_controller.dart';
import '../../auth/presentation/account_messages.dart';

class AdministrationController extends ChangeNotifier {
  AdministrationController(this.account);
  final AccountController account;
  List<Map<String, dynamic>> users = [];
  List<Map<String, dynamic>> audit = [];
  bool busy = false;
  bool needsConfirmation = false;
  String? error;
  int offset = 0;
  bool get hasNext => users.length == 25;
  bool _disposed = false;

  Future<void> load([int? page]) => _perform(() async {
    final next = page ?? offset;
    final result = await Future.wait([
      account.authenticated(
        'users?limit=25&offset=$next',
        method: 'GET',
        owner: true,
      ),
      account.authenticated('audit?limit=50', method: 'GET', owner: true),
    ]);
    if (_disposed) return;
    users = (result[0]['users'] as List).cast<Map<String, dynamic>>();
    audit = (result[1]['events'] as List).cast<Map<String, dynamic>>();
    offset = next;
  });

  Future<void> change(Map<String, dynamic> user, String action) async {
    final succeeded = await _perform(() async {
      final id = Uri.encodeComponent(user['id'] as String);
      await account.authenticated(
        'users/$id${action == 'status' ? '' : '/$action'}',
        method: action == 'status'
            ? 'PATCH'
            : action == 'sessions'
            ? 'DELETE'
            : 'POST',
        body: action == 'status'
            ? {'status': user['status'] == 'blocked' ? 'active' : 'blocked'}
            : {},
        owner: true,
      );
    });
    if (succeeded && !_disposed) await load();
  }

  Future<bool> _perform(Future<void> Function() operation) async {
    if (busy || _disposed) return false;
    busy = true;
    error = null;
    needsConfirmation = false;
    notifyListeners();
    try {
      await operation();
      return true;
    } catch (failure) {
      if (!_disposed) {
        error = accountFailureMessage(failure);
        needsConfirmation =
            failure is ApiFailure &&
            failure.code == 'reauthentication_required';
      }
      return false;
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
