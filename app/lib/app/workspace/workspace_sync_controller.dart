import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../core/network/api_failure.dart';
import '../../core/sync/sqlite_sync_store.dart';
import '../../core/sync/sync_engine.dart';
import '../../core/sync/sync_record.dart';
import '../../features/auth/presentation/account_controller.dart';
import 'account_workspace_controller.dart';
import 'sqlite_workspace_store.dart';
import 'workspace_controller.dart';
import 'workspace_sync_codec.dart';

class WorkspaceSyncController extends ChangeNotifier
    with WidgetsBindingObserver {
  WorkspaceSyncController(this.account, this.workspaces);
  final AccountController account;
  final AccountWorkspaceController workspaces;
  WorkspaceController? _workspace;
  SyncEngine? _engine;
  Timer? _poll;
  Timer? _debounce;
  bool _disposed = false;
  bool _resumePending = false;
  Future<void> _stopping = Future.value();
  int _pending = 0;
  bool busy = false;
  String? error;
  DateTime? lastSynced;
  List<SyncConflict> conflicts = [];
  int get pendingCount => workspaces.workspace?.pendingChangesCount ?? 0;
  String? get connectionProblem =>
      account.hasWorkspaceAccess && account.requiresSignIn
      ? 'Локальные данные доступны. Для синхронизации подтвердите вход через профиль аккаунта при подключении к интернету.'
      : error;

  void start() {
    if (_disposed || _poll != null) return;
    WidgetsBinding.instance.addObserver(this);
    workspaces.stopSync = stop;
    workspaces.addListener(_changed);
    account.addListener(_changed);
    _poll = Timer.periodic(
      const Duration(seconds: 20),
      (_) => unawaited(synchronize()),
    );
    _changed();
  }

  void _changed() {
    if (_disposed) return;
    final next = workspaces.switching || !account.isAuthenticated
        ? null
        : workspaces.workspace;
    if (!identical(next, _workspace)) {
      _workspace?.removeListener(_localChanged);
      _retire();
      _workspace = next;
      _engine = null;
      conflicts = [];
      error = null;
      lastSynced = null;
      if (next != null && next.store is SqliteWorkspaceStore) {
        final sqlite = next.store as SqliteWorkspaceStore;
        final expected = next.accountId;
        final store = SqliteSyncStore(
          sqlite.database,
          expected,
          validate: validateWorkspaceSyncRecord,
        );
        _engine = SyncEngine(
          store: store,
          request: (path, method, body) async {
            if (account.workspaceId != expected || !account.isAuthenticated) {
              throw SyncCancelled();
            }
            final result = await account.authenticated(
              path,
              method: method,
              body: body,
            );
            if (account.workspaceId != expected || !account.isAuthenticated) {
              throw SyncCancelled();
            }
            return result;
          },
          beforeApply: () async =>
              identical(_workspace, next) && await workspaces.flushForSync(),
          onApplied: next.refresh,
        );
        _pending = next.pendingChangesCount;
        next.addListener(_localChanged);
        _schedule();
      }
      notifyListeners();
    }
  }

  void _localChanged() {
    final pending = _workspace?.pendingChangesCount ?? 0;
    if (pending > _pending) _schedule();
    _pending = pending;
  }

  void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 800),
      () => unawaited(synchronize()),
    );
  }

  Future<void> synchronize() async {
    final engine = _engine;
    if (_disposed || engine == null || busy) return;
    busy = true;
    notifyListeners();
    try {
      await engine.run();
      if (!identical(engine, _engine) || _disposed) return;
      conflicts = await engine.store.conflicts();
      error = engine.waitingForBoardOrderSupport
          ? 'Порядок задач сохранён на устройстве и синхронизируется после обновления сервера.'
          : engine.waitingForOccurrenceSupport
          ? 'Удаление повтора сохранено на устройстве и синхронизируется после обновления сервера.'
          : null;
      lastSynced = DateTime.now();
      if (!engine.waitingForOccurrenceSupport &&
          !engine.waitingForBoardOrderSupport &&
          await engine.store.pendingCount() > 0 &&
          conflicts.isEmpty) {
        _schedule();
      }
    } on SyncCancelled {
      // A retiring workspace cannot publish into the next account.
    } on ApiFailure catch (failure) {
      if (identical(engine, _engine)) {
        error = failure.code == 'resync_required'
            ? 'Сервер восстановлен из копии. Нужна сверка данных; изменения сохранены на устройстве.'
            : failure.status == 401 || failure.status == 403
            ? 'Повторите вход для синхронизации'
            : failure.networkUnavailable || failure.code == 'tls_error'
            ? 'Нет защищённого соединения. Изменения сохранены на устройстве.'
            : 'Сервер не принял изменения. Повторите синхронизацию.';
      }
    } catch (_) {
      if (identical(engine, _engine)) {
        error = 'Не удалось синхронизировать. Локальные изменения сохранены.';
      }
    } finally {
      busy = false;
      if ((_resumePending || !identical(engine, _engine)) && _engine != null) {
        _schedule();
      }
      _resumePending = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> resolve(SyncConflict conflict, {required bool keepLocal}) async {
    final engine = _engine;
    if (engine == null || busy) return;
    if (!await workspaces.flushForSync()) throw StateError('Uncommitted draft');
    await engine.store.resolve(
      conflict.entity,
      conflict.id,
      keepLocal: keepLocal,
      expectedRevision: conflict.remote?.revision ?? 0,
    );
    await _workspace?.refresh();
    conflicts = await engine.store.conflicts();
    notifyListeners();
    await synchronize();
  }

  Future<void> stop() async {
    _resumePending = false;
    _retire();
    _debounce?.cancel();
    await _stopping;
  }

  void _retire() {
    final previous = _engine;
    _engine = null;
    if (previous != null) {
      final stopping = previous.stop();
      _stopping = Future.wait([_stopping, stopping]).then((_) {});
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || _engine == null) return;
    if (busy) {
      _resumePending = true;
    } else {
      unawaited(synchronize());
    }
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    account.removeListener(_changed);
    workspaces.removeListener(_changed);
    _workspace?.removeListener(_localChanged);
    _poll?.cancel();
    _debounce?.cancel();
    unawaited(stop());
    super.dispose();
  }
}
