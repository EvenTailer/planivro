import 'dart:async';

import 'package:flutter/widgets.dart';

import 'android_updates_controller.dart';

/// Polls only while the app is visible; checking never starts a download.
class AndroidUpdateMonitor with WidgetsBindingObserver {
  AndroidUpdateMonitor(this.controller, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final AndroidUpdatesController controller;
  final DateTime Function() _now;
  Timer? _timer;
  DateTime? _lastAttempt;
  DateTime? _nextCheck;
  bool _foreground = true;
  bool _disposed = false;

  void start() {
    if (_disposed || _timer != null) return;
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => unawaited(check()),
    );
    unawaited(check());
  }

  Future<void> check({bool resumed = false}) async {
    final now = _now();
    if (_disposed || !_foreground || controller.busy || controller.available) {
      return;
    }
    final due = resumed
        ? _lastAttempt?.add(const Duration(minutes: 1))
        : _nextCheck;
    if (due != null && now.isBefore(due)) return;
    _lastAttempt = now;
    _nextCheck = now.add(const Duration(minutes: 1));
    await controller.check();
    if (!_disposed && controller.stage != UpdateStage.failed) {
      _nextCheck = _now().add(const Duration(minutes: 15));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) unawaited(check(resumed: true));
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
  }
}
