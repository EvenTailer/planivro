import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/features/reminders/application/reminder_controller.dart';
import 'package:planivro/features/reminders/data/reminder_platform.dart';

typedef ScheduleRequest = ({String? accountId, List<DateTime> reminders});

class TestReminderPlatform implements ReminderPlatform {
  final requests = <ScheduleRequest>[];
  ScheduleRequest? applied;
  int permissionRequests = 0;
  ReminderStatus defaultStatus = ReminderStatus.ready;
  Future<ReminderStatus> Function(ScheduleRequest request)? beforeReplace;

  @override
  Future<ReminderStatus> replace(
    String? accountId,
    List<DateTime> reminders,
  ) async {
    final request = (accountId: accountId, reminders: List.of(reminders));
    requests.add(request);
    final hook = beforeReplace;
    final status = hook == null ? defaultStatus : await hook(request);
    if (status == ReminderStatus.ready) applied = request;
    return status;
  }

  @override
  Future<void> requestPermission() async => permissionRequests++;
}

PlanivroTask taskWithReminder({
  DateTime? reminderAt,
  TaskSchedule schedule = TaskSchedule.day,
  bool completed = false,
  RecurrenceRule recurrence = const RecurrenceRule(),
}) => PlanivroTask(
  title: 'Private title',
  plannedDate: DateTime(2027, 1, 2),
  schedule: schedule,
  completed: completed,
  recurrence: recurrence,
  reminderAt: reminderAt,
);

void main() {
  final time = DateTime.utc(2027, 1, 2, 8);
  final first = time.add(const Duration(minutes: 15));
  final second = time.add(const Duration(hours: 1));
  late TestReminderPlatform platform;
  late ReminderController controller;

  setUp(() {
    platform = TestReminderPlatform();
    controller = ReminderController(platform, now: () => time);
  });

  test(
    'platform receives sorted times for open one-time day tasks and deduplicates a moment',
    () async {
      final past = time.subtract(const Duration(minutes: 1));
      await controller.reconcile('account', [
        taskWithReminder(reminderAt: second),
        taskWithReminder(reminderAt: first.toLocal()),
        taskWithReminder(reminderAt: first),
        taskWithReminder(reminderAt: time),
        taskWithReminder(reminderAt: past),
        taskWithReminder(
          reminderAt: time.add(const Duration(hours: 2)),
          completed: true,
        ),
        taskWithReminder(
          reminderAt: time.add(const Duration(hours: 3)),
          schedule: TaskSchedule.unscheduled,
        ),
        taskWithReminder(
          reminderAt: time.add(const Duration(hours: 4)),
          schedule: TaskSchedule.week,
        ),
        taskWithReminder(
          reminderAt: time.add(const Duration(hours: 5)),
          recurrence: const RecurrenceRule(frequency: RepeatFrequency.daily),
        ),
        taskWithReminder(),
      ]);

      expect(platform.applied?.accountId, 'account');
      expect(platform.applied?.reminders.map((date) => date.toUtc()), [
        past,
        time,
        first,
        second,
      ]);
      expect(controller.status, ReminderStatus.ready);
    },
  );

  test(
    'edits replace existing delivery and keeping no tasks clears it',
    () async {
      final task = taskWithReminder(reminderAt: first);
      await controller.reconcile('account', [task]);
      await controller.reconcile('account', [
        task.copyWith(reminderAt: second),
      ]);
      expect(platform.applied?.reminders, [second]);

      await controller.reconcile('account', [task.copyWith(completed: true)]);
      expect(platform.applied?.reminders, isEmpty);
      await controller.reconcile('account', [task]);
      await controller.reconcile('account', [
        task.copyWith(clearReminder: true),
      ]);
      expect(platform.applied?.reminders, isEmpty);
      await controller.reconcile('account', [task]);
      await controller.reconcile('account', []);
      expect(platform.applied?.accountId, 'account');
      expect(platform.applied?.reminders, isEmpty);
    },
  );

  test(
    'switching and logout cannot leave an older account scheduled',
    () async {
      final started = Completer<void>();
      final continueFirst = Completer<ReminderStatus>();
      platform.beforeReplace = (request) async {
        if (request.accountId != 'first') return ReminderStatus.ready;
        started.complete();
        return continueFirst.future;
      };
      final earlier = controller.reconcile('first', [
        taskWithReminder(reminderAt: first),
      ]);
      await started.future;
      final later = controller.reconcile('second', [
        taskWithReminder(reminderAt: second),
      ]);
      // If the replacements overlap, the blocked first call would publish last.
      await Future<void>.delayed(Duration.zero);
      continueFirst.complete(ReminderStatus.ready);
      await Future.wait([earlier, later]);

      expect(platform.applied?.accountId, 'second');
      expect(platform.applied?.reminders, [second]);

      await controller.reconcile(null, [taskWithReminder(reminderAt: first)]);
      expect(platform.applied?.accountId, isNull);
      expect(platform.applied?.reminders, isEmpty);
    },
  );

  test(
    'a notification permission denial is retried after explicit opt-in',
    () async {
      platform.defaultStatus = ReminderStatus.notificationsDenied;
      await controller.reconcile('account', [
        taskWithReminder(reminderAt: first),
      ]);
      expect(controller.status, ReminderStatus.notificationsDenied);
      expect(platform.permissionRequests, 0);

      platform.defaultStatus = ReminderStatus.ready;
      await controller.enableOnDevice();
      expect(platform.permissionRequests, 1);
      expect(platform.applied?.reminders, [first]);
      expect(controller.status, ReminderStatus.ready);
    },
  );

  test(
    'unavailable exact timing is distinct from notification denial',
    () async {
      platform.defaultStatus = ReminderStatus.exactTimingUnavailable;
      await controller.reconcile('account', [
        taskWithReminder(reminderAt: first),
      ]);
      expect(controller.status, ReminderStatus.exactTimingUnavailable);
      expect(platform.permissionRequests, 0);
      expect(platform.requests.single.reminders, [first]);
    },
  );

  test('device settings can be opened even without future reminders', () async {
    await controller.reconcile('account', []);
    expect(platform.permissionRequests, 0);

    expect(await controller.openDeviceSettings(), isNull);
    expect(platform.permissionRequests, 1);
    expect(platform.applied?.reminders, isEmpty);
  });

  test(
    'platform failure is visible and the committed schedule remains retryable',
    () async {
      final task = taskWithReminder(reminderAt: first);
      platform.beforeReplace = (_) async =>
          throw StateError('native unavailable');
      await controller.reconcile('account', [task]);
      expect(controller.status, ReminderStatus.failed);
      expect(platform.applied, isNull);

      platform.beforeReplace = null;
      await controller.reconcile('account', [task]);
      expect(platform.applied?.reminders, [first]);
      expect(controller.status, ReminderStatus.ready);
    },
  );

  test('an offline draft keeps its reminder but schedules it only after submission', () async {
    final directory = await Directory.systemTemp.createTemp(
      'planivro-reminder-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final path = '${directory.path}/workspace.sqlite';
    final writer = await WorkspaceFactory.open(
      accountId: 'account',
      databasePath: path,
    );
    try {
      await writer.saveTaskDraft(
        TaskDraft(
          title: 'Offline meeting',
          schedule: TaskSchedule.day,
          plannedDate: DateTime(2027, 1, 2),
          reminderAt: first,
        ),
      );
      expect(writer.pendingChangesCount, 0);
    } finally {
      await writer.close();
      writer.dispose();
    }

    final reader = await WorkspaceFactory.open(
      accountId: 'account',
      databasePath: path,
    );
    try {
      await controller.reconcile(reader.accountId, reader.tasks);
      expect(platform.applied?.reminders, isEmpty);
      final draft = reader.taskDraft!;
      expect(draft.reminderAt, first);
      await reader.submitTaskDraft(draft);
      expect(reader.pendingChangesCount, 1);
      expect(reader.taskDraft?.reminderAt, isNull);
    } finally {
      await reader.close();
      reader.dispose();
    }

    final restored = await WorkspaceFactory.open(
      accountId: 'account',
      databasePath: path,
    );
    try {
      expect(restored.pendingChangesCount, 1);
      await controller.reconcile(restored.accountId, restored.tasks);
      expect(platform.applied?.reminders, [first]);
    } finally {
      await restored.close();
      restored.dispose();
    }
  });
}
