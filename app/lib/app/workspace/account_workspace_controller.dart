import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../features/auth/presentation/account_controller.dart';
import 'workspace_controller.dart';

/// Detaches the previous account before opening another account's local store.
class AccountWorkspaceController extends ChangeNotifier {
  AccountWorkspaceController({
    required this.account,
    required this.openWorkspace,
    this.allowLocalWorkspace = false,
  });

  final bool allowLocalWorkspace;
  final AccountController account;
  String? get _workspaceId =>
      account.workspaceId ?? (allowLocalWorkspace ? 'local' : null);
  final Future<WorkspaceController> Function(String accountId) openWorkspace;
  final _retired = <WorkspaceController>{};
  WorkspaceController? _workspace;
  WorkspaceController? get workspace => _workspace;
  bool switching = true;
  Object? error;
  String? _requestedId;
  int _generation = 0;
  bool _disposed = false;
  Future<void> _switchTail = Future.value();
  Future<void>? _closeFuture;
  WorkspaceController? _flushOwner;
  Future<bool> Function()? _flushBeforeDetach;
  Future<void> Function()? stopSync;

  Future<bool> flushForSync() async {
    final flush = _flushBeforeDetach;
    if (flush != null && !await flush()) return false;
    await _workspace?.flushPendingWrites();
    return true;
  }

  void setFlushHandler(
    WorkspaceController owner,
    Future<bool> Function()? handler,
  ) {
    if (handler == null && !identical(owner, _flushOwner)) return;
    _flushOwner = handler == null ? null : owner;
    _flushBeforeDetach = handler;
  }

  Future<void> initialize() async {
    await account.initialize();
    if (_disposed) return;
    // Startup may be retried after loading settings or the local store fails.
    account.removeListener(_accountChanged);
    account.addListener(_accountChanged);
    await _activate(_workspaceId);
  }

  void _accountChanged() {
    final id = _workspaceId;
    if (id != _requestedId) {
      unawaited(_activate(id));
    } else if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> retry() => _activate(_workspaceId);

  Future<void> _activate(String? id) {
    _requestedId = id;
    final generation = ++_generation;
    switching = true;
    error = null;
    if (!_disposed) notifyListeners();
    final result = _switchTail.then((_) async {
      if (_disposed || generation != _generation) return;
      final previous = _workspace;
      if (previous != null) {
        await stopSync?.call();
        final flush = identical(_flushOwner, previous)
            ? _flushBeforeDetach
            : null;
        if (flush != null && !await flush()) {
          throw StateError('The previous workspace has unsaved changes');
        }
        await previous.flushPendingWrites();
        if (_disposed || generation != _generation) return;
        _retired.add(previous);
      }
      await _closeRetired();
      _workspace = null;
      if (!_disposed) notifyListeners();
      if (_disposed || generation != _generation) return;
      if (id == null) {
        switching = false;
        notifyListeners();
        return;
      }
      final next = await openWorkspace(id);
      if (_disposed || generation != _generation) {
        await next.close();
        next.dispose();
        return;
      }
      _workspace = next;
      switching = false;
      notifyListeners();
    });
    _switchTail = result.catchError((Object failure, StackTrace stack) {
      if (!_disposed && generation == _generation) {
        error = failure;
        switching = false;
        notifyListeners();
      }
    });
    return _switchTail;
  }

  Future<void> _closeRetired() async {
    for (final previous in _retired.toList()) {
      // Keep failed writes reachable for retry instead of disposing their draft.
      await previous.flushPendingWrites();
      await previous.close();
      previous.dispose();
      _retired.remove(previous);
    }
  }

  Future<void> close() => _closeFuture ??= _close();

  Future<void> _close() async {
    account.removeListener(_accountChanged);
    _disposed = true;
    _generation++;
    await _switchTail;
    await stopSync?.call();
    if (_workspace != null) {
      _retired.add(_workspace!);
    }
    _workspace = null;
    await _closeRetired();
  }

  @override
  void dispose() {
    unawaited(close());
    super.dispose();
  }
}
