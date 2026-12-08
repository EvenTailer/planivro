import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/features/updates/domain/android_release.dart';
import 'package:planivro/features/updates/presentation/android_update_monitor.dart';
import 'package:planivro/features/updates/presentation/android_updates_controller.dart';

import 'android_updates_controller_test.dart'
    show UpdateGatewayFake, UpdatePlatformFake, newerRelease;

void main() {
  testWidgets(
    'startup, foreground polling and resume discover releases without downloading',
    (tester) async {
      var now = DateTime.utc(2026, 12, 7);
      final gateway = UpdateGatewayFake()..release = null;
      final controller = AndroidUpdatesController(
        gateway: gateway,
        platform: UpdatePlatformFake('unused'),
      );
      final monitor = AndroidUpdateMonitor(controller, now: () => now);
      addTearDown(() {
        monitor.dispose();
        controller.dispose();
      });
      monitor.start();
      monitor.start();
      await tester.pump();
      expect(gateway.checks, 1);
      expect(controller.available, isFalse);
      now = now.add(const Duration(minutes: 1));
      await tester.pump(const Duration(minutes: 1));
      expect(gateway.checks, 1);
      monitor.didChangeAppLifecycleState(AppLifecycleState.paused);
      now = now.add(const Duration(minutes: 15));
      await tester.pump(const Duration(minutes: 15));
      expect(gateway.checks, 1);
      gateway.release = newerRelease;
      monitor.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await tester.pump();
      expect(gateway.checks, 2);
      expect(controller.available, isTrue);
      now = now.add(const Duration(hours: 1));
      await tester.pump(const Duration(hours: 1));
      expect(gateway.checks, 2);
      expect(gateway.downloads, 0);
      monitor.dispose();
      now = now.add(const Duration(hours: 1));
      await tester.pump(const Duration(hours: 1));
      expect(gateway.checks, 2);
    },
  );

  testWidgets(
    'offline checks retry within fifteen seconds without duplicate resume events',
    (tester) async {
      var now = DateTime.utc(2026, 12, 7);
      final gateway = UpdateGatewayFake()
        ..checkFailure = const UpdateFailure('check_failed');
      final controller = AndroidUpdatesController(
        gateway: gateway,
        platform: UpdatePlatformFake('unused'),
      );
      final monitor = AndroidUpdateMonitor(controller, now: () => now);
      addTearDown(() {
        monitor.dispose();
        controller.dispose();
      });
      monitor.start();
      await tester.pump();
      expect(controller.available, isFalse);
      expect(gateway.checks, 1);
      monitor.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await tester.pump();
      expect(gateway.checks, 1);
      gateway.checkFailure = null;
      now = now.add(const Duration(seconds: 15));
      await tester.pump(const Duration(seconds: 15));
      expect(gateway.checks, 2);
      expect(controller.available, isTrue);
      expect(gateway.downloads, 0);
    },
  );

  testWidgets(
    'a resumed app retries a feed request started before suspension',
    (tester) async {
      final gateway = _InterruptedFeed();
      final controller = AndroidUpdatesController(
        gateway: gateway,
        platform: UpdatePlatformFake('unused'),
      );
      final monitor = AndroidUpdateMonitor(controller);
      addTearDown(() {
        monitor.dispose();
        controller.dispose();
      });
      monitor.start();
      await tester.pump();
      expect(gateway.checks, 1);
      monitor.didChangeAppLifecycleState(AppLifecycleState.paused);
      monitor.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(gateway.checks, 1);
      gateway.firstCheck.completeError(const UpdateFailure('check_failed'));
      await tester.pump();
      expect(gateway.checks, 2);
      expect(controller.available, isTrue);
    },
  );

  testWidgets(
    'a healthy feed is checked again after fifteen minutes in foreground',
    (tester) async {
      var now = DateTime.utc(2026, 12, 7);
      final gateway = UpdateGatewayFake()..release = null;
      final controller = AndroidUpdatesController(
        gateway: gateway,
        platform: UpdatePlatformFake('unused'),
      );
      final monitor = AndroidUpdateMonitor(controller, now: () => now);
      addTearDown(() {
        monitor.dispose();
        controller.dispose();
      });
      monitor.start();
      await tester.pump();
      now = now.add(const Duration(minutes: 15));
      gateway.release = newerRelease;
      await tester.pump(const Duration(minutes: 15));
      expect(gateway.checks, 2);
      expect(controller.available, isTrue);
      expect(gateway.downloads, 0);
    },
  );
}

class _InterruptedFeed extends UpdateGatewayFake {
  final firstCheck = Completer<AndroidRelease?>();

  @override
  Future<AndroidRelease?> latest() {
    if (checks != 0) return super.latest();
    checks++;
    return firstCheck.future;
  }
}
