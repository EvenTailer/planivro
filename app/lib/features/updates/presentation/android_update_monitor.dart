import 'dart:async';

import 'package:flutter/widgets.dart';

import 'android_updates_controller.dart';

/// Polls only while the app is visible; checking never starts a download.
class AndroidUpdateMonitor with WidgetsBindingObserver {
  AndroidUpdateMonitor(this.controller, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final AndroidUpdatesController controller;
  final DateTime Function() _now;
  static const _retryDelay = Duration(seconds: 15);
  Timer? _timer;
  DateTime? _nextCheck;
  bool _foreground = true;
  bool _checking = false;
  bool _resumePending = false;
  bool _disposed = false;

  void start() {
    if (_disposed || _timer != null) return;
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(_retryDelay, (_) => unawaited(check()));
    unawaited(check());
  }

  Future<void> check({bool resumed = false}) async {
    final now = _now();
    if (_disposed || !_foreground) return;
    if (controller.available && controller.stage != UpdateStage.opened) return;
    if (controller.busy) {
      if (resumed && _checking) _resumePending = true;
      return;
    }
    final due = resumed ? null : _nextCheck;
    if (due != null && now.isBefore(due)) return;
    _checking = true;
    try {
      await controller.check();
    } finally {
      _checking = false;
    }
    _nextCheck = _now().add(
      controller.stage == UpdateStage.failed
          ? _retryDelay
          : const Duration(minutes: 15),
    );
    if (!_resumePending) return;
    _resumePending = false;
    if (controller.stage == UpdateStage.failed) await check(resumed: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final wasForeground = _foreground;
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground && !wasForeground) unawaited(check(resumed: true));
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
  }
}
