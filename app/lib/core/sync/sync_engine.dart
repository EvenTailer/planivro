import '../network/api_failure.dart';
import 'sqlite_sync_store.dart';

typedef SyncRequest = Future<Map<String, dynamic>> Function(
  String path,
  String method,
  Map<String, Object?> body,
);

class SyncCancelled implements Exception {}

class SyncEngine {
  SyncEngine({
    required this.store,
    required this.request,
    required this.beforeApply,
    required this.onApplied,
  });
  final SqliteSyncStore store;
  final SyncRequest request;
  final Future<bool> Function() beforeApply;
  final Future<void> Function() onApplied;
  bool _stopped = false;
  Future<void>? _running;
  bool _waitingForOccurrenceSupport = false;
  bool get waitingForOccurrenceSupport => _waitingForOccurrenceSupport;

  Future<void> run() => _running ??= _run().whenComplete(() => _running = null);
  Future<void> stop() async {
    _stopped = true;
    try {
      await _running;
    } catch (_) {
      /* Caller already owns the sync failure. */
    }
  }

  void _check() {
    if (_stopped) throw SyncCancelled();
  }

  Future<void> _prepareApply() async {
    _check();
    if (!await beforeApply()) throw StateError('Uncommitted local draft');
    _check();
  }

  Future<bool> _pull() async {
    var more = true;
    var supportsOccurrenceCancellation = false;
    while (more) {
      _check();
      final cursor = await store.cursor();
      final path =
          'sync/changes?limit=100${cursor == null ? '' : '&cursor=${Uri.encodeQueryComponent(cursor)}'}';
      final page = await request(path, 'GET', const {});
      await _prepareApply();
      await store.applyPage(page);
      more = page['hasMore'] as bool;
      supportsOccurrenceCancellation =
          page['supportsOccurrenceCancellation'] == true;
      if ((page['changes'] as List).isNotEmpty) await onApplied();
    }
    return supportsOccurrenceCancellation;
  }

  Future<void> _run() async {
    await _prepareApply();
    final supportsOccurrenceCancellation = await _pull();
    // Bound a pass so continuous editing cannot monopolize the connection.
    for (var count = 0; count < 100; count++) {
      _check();
      final operation = await store.lease(
        supportsOccurrenceCancellation: supportsOccurrenceCancellation,
      );
      if (operation == null) break;
      Map<String, dynamic> result;
      try {
        result = await request('sync/push', 'POST', {
          'operations': [operation],
        });
      } on ApiFailure catch (error) {
        if (error.status != 422 && error.status != 404) rethrow;
        await _prepareApply();
        await store.reject(operation, error.code);
        continue;
      }
      await _prepareApply();
      final results = result['results'];
      if (results is! List || results.length != 1) {
        throw const ApiFailure('invalid_server_response');
      }
      await store.acknowledge(operation, results.single);
      await onApplied();
    }
    await _pull();
    _waitingForOccurrenceSupport =
        !supportsOccurrenceCancellation &&
        await store.hasPendingOccurrenceCancellation();
  }
}
