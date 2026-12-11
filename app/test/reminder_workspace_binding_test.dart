import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/app/workspace/account_workspace_controller.dart';
import 'package:planivro/app/workspace/reminder_workspace_binding.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/reminders/application/reminder_controller.dart';
import 'package:planivro/features/reminders/data/reminder_platform.dart';

import 'support/auth_fakes.dart';

class _DeviceSchedule implements ReminderPlatform {
  final writes = <(String?, List<DateTime>)>[];

  @override
  Future<ReminderStatus> replace(
    String? accountId,
    List<DateTime> reminders,
  ) async {
    writes.add((accountId, reminders));
    return ReminderStatus.ready;
  }

  @override
  Future<void> requestPermission() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('an unreadable vault keeps the schedule, then a recovered login and logout clear it', () async {
    final now = DateTime.utc(2030, 4, 5, 8);
    final device = _DeviceSchedule();
    final vault = FakeAccountVault()..failRead = true;
    final account = authController(
      FakeAuthTransport((_) => authLoginResponse()),
      vault,
    );
    final workspaces = AccountWorkspaceController(
      account: account,
      openWorkspace: (id) => WorkspaceFactory.withDatabase(
        PlanivroDatabase.memory(),
        accountId: id,
      ),
    );
    final reminders = ReminderController(device, now: () => now);
    final binding = ReminderWorkspaceBinding(workspaces, reminders);
    addTearDown(() async {
      binding.dispose();
      await workspaces.close();
      workspaces.dispose();
      account.dispose();
    });

    await workspaces.initialize();
    await reminders.flush();
    expect(device.writes, isEmpty);

    final opened = expectLater(
      Stream<void>.multi((controller) {
        void observe() {
          if (workspaces.workspace != null && !workspaces.switching) {
            controller.close();
          }
        }

        workspaces.addListener(observe);
        controller.onCancel = () => workspaces.removeListener(observe);
        observe();
      }),
      emitsDone,
    );
    await account.login('person@example.com', 'a long test password');
    await opened;
    final due = now.add(const Duration(hours: 1));
    await workspaces.workspace!.saveTask(
      PlanivroTask(
        title: 'Scheduled task',
        schedule: TaskSchedule.day,
        plannedDate: now,
        reminderAt: due,
      ),
    );
    await reminders.flush();
    expect(device.writes.last.$1, account.workspaceId);
    expect(device.writes.last.$2, [due]);

    await account.logout(revokeRemote: false);
    await reminders.flush();
    expect(device.writes.last.$1, isNull);
    expect(device.writes.last.$2, isEmpty);
  });
}
