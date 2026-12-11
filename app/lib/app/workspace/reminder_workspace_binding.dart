import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/widgets.dart';

import '../../features/reminders/application/reminder_controller.dart';
import 'account_workspace_controller.dart';
import 'workspace_controller.dart';

/// Publishes the active workspace's committed reminders to the device.
class ReminderWorkspaceBinding {
  ReminderWorkspaceBinding(this._workspaces, this._reminders) {
    _workspaces.addListener(_workspaceChanged);
    _lifecycle = AppLifecycleListener(
      onResume: () => _reconcile(force: true),
      onExitRequested: () async {
        try {
          if (!await _workspaces.flushForSync()) return AppExitResponse.cancel;
        } catch (_) {
          return AppExitResponse.cancel;
        }
        await _reminders.flush();
        return AppExitResponse.exit;
      },
    );
  }

  final AccountWorkspaceController _workspaces;
  final ReminderController _reminders;
  late final AppLifecycleListener _lifecycle;
  WorkspaceController? _workspace;

  void _workspaceChanged() {
    final next = _workspaces.switching || _workspaces.error != null
        ? null
        : _workspaces.workspace;
    if (!identical(_workspace, next)) {
      _workspace?.removeListener(_reconcile);
      _workspace = next;
      _workspace?.addListener(_reconcile);
    }
    _reconcile();
  }

  void _reconcile({bool force = false}) {
    final active = _workspace;
    if (active != null) {
      unawaited(
        _reminders.reconcile(active.accountId, active.tasks, force: force),
      );
      return;
    }
    final accounts = _workspaces.account;
    final previous = _workspaces.workspace;
    final switchedAway =
        previous != null &&
        previous.accountId != accounts.workspaceId &&
        !(previous.accountId == 'local' && _workspaces.allowLocalWorkspace);
    if ((switchedAway ||
            !_workspaces.switching && accounts.workspaceId == null) &&
        !accounts.protectedSessionReadFailed) {
      unawaited(_reminders.reconcile(null, [], force: force));
    }
  }

  void dispose() {
    _lifecycle.dispose();
    _workspace?.removeListener(_reconcile);
    _workspaces.removeListener(_workspaceChanged);
  }
}
