import 'package:flutter/foundation.dart';

import '../../tasks/domain/task_models.dart';
import '../data/reminder_platform.dart';

class ReminderController {
  ReminderController(this._platform, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final ReminderPlatform _platform;
  final DateTime Function() _now;
  Future<void> _tail = Future.value();
  String? _accountId;
  List<DateTime> _reminders = [];
  String? _lastAccountId;
  List<DateTime>? _lastReminders;
  var _status = ReminderStatus.ready;
  ReminderStatus get status => _status;
  bool get canRetry => _status == ReminderStatus.failed;
  bool get hasPermissionIssue =>
      _status == ReminderStatus.notificationsDenied ||
      _status == ReminderStatus.exactTimingUnavailable;

  Future<String?> retry() async {
    await _enqueueReplace(force: true);
    return _deviceWarning;
  }

  Future<String?> openDeviceSettings() async {
    try {
      await _platform.requestPermission();
      await _enqueueReplace(force: true);
    } catch (_) {
      _status = ReminderStatus.failed;
    }
    return _deviceWarning;
  }

  Future<void> flush() => _tail;

  Future<void> reconcile(
    String? accountId,
    Iterable<PlanivroTask> tasks, {
    bool force = false,
  }) {
    _accountId = accountId;
    _reminders =
        accountId == null
              ? []
              : {
                  for (final task in tasks)
                    if (task.reminderAt case final DateTime time
                        when !task.completed &&
                            !task.repeats &&
                            task.schedule == TaskSchedule.day)
                      time.toUtc(),
                }.toList()
          ..sort();
    return _enqueueReplace(force: force);
  }

  Future<void> _enqueueReplace({bool force = false}) {
    final account = _accountId;
    final reminders = _reminders;
    _tail = _tail.then((_) async {
      try {
        if (!force &&
            _status != ReminderStatus.failed &&
            _lastAccountId == account &&
            listEquals(_lastReminders, reminders)) {
          return;
        }
        _status = await _platform.replace(account, reminders);
        _lastAccountId = account;
        _lastReminders = reminders;
      } catch (_) {
        _status = ReminderStatus.failed;
      }
    });
    return _tail;
  }

  Future<String?> enableOnDevice({bool requestPermission = true}) async {
    await _tail;
    if (!requestPermission || !_reminders.any((time) => time.isAfter(_now()))) {
      return _status == ReminderStatus.failed
          ? 'Задача сохранена. Не удалось обновить системные напоминания.'
          : null;
    }
    final warning = hasPermissionIssue
        ? await openDeviceSettings()
        : _deviceWarning;
    return warning == null ? null : 'Задача сохранена. $warning';
  }

  String? get _deviceWarning => switch (_status) {
    ReminderStatus.ready => null,
    ReminderStatus.notificationsDenied =>
      'Разрешите уведомления Planivro в настройках устройства.',
    ReminderStatus.exactTimingUnavailable =>
      'Уведомление может прийти позже выбранного времени.',
    ReminderStatus.failed => 'Не удалось обновить системные напоминания.',
  };
}
