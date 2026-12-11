import 'package:flutter/services.dart';

enum ReminderStatus {
  ready,
  notificationsDenied,
  exactTimingUnavailable,
  failed,
}

abstract interface class ReminderPlatform {
  /// Past times are included to keep an already pending delayed notification.
  /// A date in the past must never create a new reminder.
  Future<ReminderStatus> replace(String? accountId, List<DateTime> reminders);
  Future<void> requestPermission();
}

class NativeReminderPlatform implements ReminderPlatform {
  static const _channel = MethodChannel('planivro/reminders');

  @override
  Future<ReminderStatus> replace(
    String? accountId,
    List<DateTime> reminders,
  ) async {
    final status = await _channel.invokeMethod<String>('replace', {
      'accountId': accountId,
      'times': reminders.map((time) => time.millisecondsSinceEpoch).toList(),
    });
    return ReminderStatus.values.byName(status!);
  }

  @override
  Future<void> requestPermission() => _channel.invokeMethod<void>('permission');
}
