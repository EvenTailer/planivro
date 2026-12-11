import 'dart:io';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/network/json_api.dart';
import 'package:planivro/features/auth/data/auth_api.dart';
import 'package:planivro/features/auth/presentation/account_controller.dart';
import 'package:planivro/features/statistics/domain/task_summary.dart';

import 'support/auth_fakes.dart';
import 'support/sync_harness.dart';

class _RealNetwork extends HttpOverrides {}

void main() {
  final endpoint = Platform.environment['PLANIVRO_SYNC_TEST_API'];
  test(
    'two persistent devices exchange content through the real PHP API, recover lost replies and resolve conflicts',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'planivro-two-devices-',
      );
      final native = NativeJsonApi(
        client: _RealNetwork().createHttpClient(null),
      );
      final account = AccountController(
        api: AuthApi(native),
        vault: FakeAccountVault(),
        initialServerUrl: endpoint!,
      );
      final other = AccountController(
        api: AuthApi(native),
        vault: FakeAccountVault(),
        initialServerUrl: endpoint,
      );
      SyncDevice? first;
      SyncDevice? second;
      SyncDevice? foreign;
      var offline = false;
      var loseReply = false;
      var legacyFeed = false;
      final pushed = <Map<String, dynamic>>[];
      Future<Map<String, dynamic>> request(
        String path,
        String method,
        Map<String, Object?> body,
      ) async {
        if (offline) {
          throw const ApiFailure(
            'network_unavailable',
            networkUnavailable: true,
          );
        }
        if (path == 'sync/push') {
          pushed.add(
            Map<String, dynamic>.from(
              (body['operations'] as List).single as Map,
            ),
          );
        }
        final result = await account.authenticated(
          path,
          method: method,
          body: body,
        );
        if (legacyFeed && path.startsWith('sync/changes')) {
          result.remove('supportsOccurrenceCancellation');
          result.remove('supportsBoardOrder');
        }
        if (path == 'sync/push' && loseReply) {
          loseReply = false;
          throw const ApiFailure(
            'network_unavailable',
            networkUnavailable: true,
          );
        }
        return result;
      }

      try {
        await account.initialize();
        await other.initialize();
        await account.login(
          Platform.environment['PLANIVRO_SYNC_TEST_EMAIL']!,
          Platform.environment['PLANIVRO_SYNC_TEST_PASSWORD']!,
        );
        await other.login(
          Platform.environment['PLANIVRO_SYNC_OTHER_EMAIL']!,
          Platform.environment['PLANIVRO_SYNC_TEST_PASSWORD']!,
        );
        final id = account.workspaceId!;
        first = await SyncDevice.open(
          path: '${dir.path}/windows.sqlite',
          accountId: id,
          request: request,
        );
        second = await SyncDevice.open(
          path: '${dir.path}/tablet.sqlite',
          accountId: id,
          request: request,
        );
        final a = first.workspace;
        await a.saveList(name: 'Work', color: 0xff654321);
        final list = a.lists.single;
        final note = PlanivroNote(
          title: 'Script',
          deltaJson: jsonEncode([
            {
              'insert': 'Opening',
              'attributes': {'bold': true},
            },
            {'insert': '\n${'я' * 70000}\n'},
          ]),
        );
        await a.saveNote(note);
        final task = PlanivroTask(
          title: 'Film',
          listId: list.id,
          noteId: note.id,
          schedule: TaskSchedule.day,
          plannedDate: DateTime(2026, 12, 7),
          recurrence: const RecurrenceRule(frequency: RepeatFrequency.daily),
          priority: TaskPriority.high,
          subtasks: [TaskSubtask(id: 'step-one', title: 'Prepare camera')],
        );
        await a.saveTask(task);
        await a.toggleSubtask(
          a.occurrences(DateTime(2026, 12, 7), DateTime(2026, 12, 8)).first,
          'step-one',
        );
        await first.engine.run();
        expect(a.pendingChangesCount, 0);
        await second.engine.run();
        expect(second.workspace.lists.single.color, list.color);
        expect(
          second.workspace.notes.single.deltaJson,
          a.notes.single.deltaJson,
        );
        expect(second.workspace.tasks.single.priority, TaskPriority.high);
        expect(second.workspace.tasks.single.noteId, note.id);
        expect(
          second.workspace
              .occurrences(DateTime(2026, 12, 7), DateTime(2026, 12, 8))
              .first
              .subtasks
              .single
              .completed,
          isTrue,
        );

        final start = DateTime(2026, 12, 7);
        final nextDay = DateTime(2026, 12, 8);
        await a.moveOccurrence(a.occurrences(start, start).single, nextDay);
        await first.engine.run();
        await a.deleteOccurrence(
          a
              .occurrences(nextDay, nextDay)
              .singleWhere((item) => item.originalDate == start),
        );
        legacyFeed = true;
        final pushesBeforeCancel = pushed.length;
        await first.engine.run();
        expect(pushed, hasLength(pushesBeforeCancel));
        expect(a.pendingChangesCount, 1);
        expect(await first.sync.conflicts(), isEmpty);
        legacyFeed = false;
        await first.engine.run();
        await second.engine.run();
        expect(
          second.workspace.occurrences(start, nextDay).single.originalDate,
          nextDay,
        );
        expect(a.pendingChangesCount, 0);

        offline = true;
        await a.saveNote(
          a.notes.single.copyWith(
            title: 'Offline draft',
            deltaJson: '[{"insert":"My offline text\\n"}]',
          ),
        );
        await a.saveTask(a.tasks.single.copyWith(title: 'My task'));
        await expectLater(first.engine.run(), throwsA(isA<ApiFailure>()));
        await second.workspace.saveNote(
          second.workspace.notes.single.copyWith(
            title: 'Tablet draft',
            deltaJson: '[{"insert":"Tablet text\\n"}]',
          ),
        );
        await second.workspace.saveTask(
          second.workspace.tasks.single.copyWith(title: 'Tablet task'),
        );
        offline = false;
        await second.engine.run();
        await first.engine.run();
        expect(a.notes.single.title, 'Offline draft');
        expect(a.tasks.single.title, 'My task');
        expect(await first.sync.conflicts(), hasLength(2));
        await first.sync.resolve('note', note.id, keepLocal: true);
        await first.sync.resolve('task', task.id, keepLocal: false);
        await first.engine.run();
        await second.engine.run();
        expect(a.tasks.single.title, 'Tablet task');
        expect(second.workspace.notes.single.plainText, 'My offline text\n');
        expect(await first.sync.conflicts(), isEmpty);

        final retryTask = PlanivroTask(title: 'Lost response');
        await a.saveTask(retryTask);
        loseReply = true;
        await expectLater(first.engine.run(), throwsA(isA<ApiFailure>()));
        final leased = pushed.last;
        await a.saveTask(
          retryTask.copyWith(title: 'Edited while reply was lost'),
        );
        await first.close();
        first = await SyncDevice.open(
          path: '${dir.path}/windows.sqlite',
          accountId: id,
          request: request,
        );
        await first.engine.run();
        final retries = pushed
            .where((op) => op['operationId'] == leased['operationId'])
            .toList();
        expect(retries, hasLength(2));
        expect(retries.first, retries.last);
        await second.engine.run();
        expect(
          second.workspace.tasks.where((t) => t.id == retryTask.id),
          hasLength(1),
        );
        expect(
          second.workspace.tasks.firstWhere((t) => t.id == retryTask.id).title,
          'Edited while reply was lost',
        );

        await first.workspace.deleteNote(note.id);
        await first.workspace.deleteList(list.id);
        await first.engine.run();
        await second.engine.run();
        expect(second.workspace.notes, isEmpty);
        expect(second.workspace.lists, isEmpty);
        expect(
          second.workspace.tasks.firstWhere((t) => t.id == task.id).listId,
          isNull,
        );
        expect(
          second.workspace.tasks.firstWhere((t) => t.id == task.id).noteId,
          isNull,
        );
        await first.workspace.deleteTask(task.id);
        await first.engine.run();
        await second.engine.run();
        expect(second.workspace.tasks.any((t) => t.id == task.id), isFalse);
        expect(
          second.workspace
              .occurrences(DateTime(2026, 12, 7), DateTime(2026, 12, 8))
              .any((t) => t.task.id == task.id),
          isFalse,
        );

        final early = PlanivroTask(
          id: 'early-task',
          title: 'Собрать материалы',
          schedule: TaskSchedule.day,
          plannedDate: nextDay,
        );
        final late = PlanivroTask(
          id: 'late-task',
          title: 'Уточнить план',
          schedule: TaskSchedule.day,
          plannedDate: nextDay,
        );
        await first.workspace.saveTask(early);
        await first.workspace.saveTask(late);
        Iterable<TaskOccurrence> dayTasks(SyncDevice device) => device.workspace
            .occurrences(nextDay, nextDay)
            .where((item) => item.date == nextDay && !item.isWeekTask);
        Iterable<String> dayOrder(SyncDevice device) => device.workspace
            .orderedBoardDay(nextDay, dayTasks(device))
            .map((item) => item.key);
        Future<void> saveV4Order(SyncDevice device, List<String> keys) =>
            device.database.customStatement(
              'INSERT INTO board_day_order VALUES (?, ?, ?)',
              [id, dateKey(nextDay), jsonEncode(keys)],
            );
        await saveV4Order(first, [late.id, early.id]);
        await saveV4Order(second, [early.id, late.id]);
        legacyFeed = true;
        await first.engine.run();
        expect(first.engine.waitingForBoardOrderSupport, isTrue);
        expect(
          pushed.any((operation) => operation['entity'] == 'board_order'),
          isFalse,
        );
        expect(dayOrder(first), [late.id, early.id]);
        legacyFeed = false;
        await first.engine.run();
        await second.engine.run();
        expect(dayOrder(second), [late.id, early.id]);
        expect(await second.sync.conflicts(), isEmpty);

        final tabletTasks = dayTasks(second);
        await second.workspace.reorderBoardDay(
          tabletTasks.first,
          tabletTasks.last,
          after: false,
        );
        offline = true;
        await expectLater(second.engine.run(), throwsA(isA<ApiFailure>()));
        expect(second.workspace.pendingChangesCount, 1);
        offline = false;
        await second.engine.run();
        await first.engine.run();
        expect(dayOrder(first), [early.id, late.id]);
        expect(dayOrder(second), [early.id, late.id]);
        final windowsTasks = dayTasks(first);
        await first.workspace.reorderBoardDay(
          windowsTasks.last,
          windowsTasks.first,
          after: false,
        );
        await first.engine.run();
        await second.engine.run();
        expect(dayOrder(second), [late.id, early.id]);

        final oldFeed = await account.authenticated(
          'sync/changes',
          method: 'GET',
        );
        expect(
          (oldFeed['changes'] as List).every(
            (record) => record['entity'] != 'board_order',
          ),
          isTrue,
        );

        final scheduledDay = addCalendarDays(dateOnly(DateTime.now()), -10);
        final pastTask = PlanivroTask(
          id: 'completed-after-plan',
          title: 'Completed after moving to the next week',
          schedule: TaskSchedule.day,
          plannedDate: scheduledDay,
        );
        await first.workspace.saveTask(pastTask);
        final beforeCompletion = dateOnly(DateTime.now());
        await first.workspace.toggleOccurrence(
          first.workspace
              .occurrences(scheduledDay, scheduledDay)
              .singleWhere((item) => item.key == pastTask.id),
        );
        final completedOn = first.workspace.tasks
            .singleWhere((item) => item.id == pastTask.id)
            .completedOn;
        expect(completedOn, anyOf(beforeCompletion, dateOnly(DateTime.now())));
        await first.engine.run();
        await second.engine.run();
        expect(
          second.workspace.tasks
              .singleWhere((item) => item.id == pastTask.id)
              .completedOn,
          completedOn,
        );
        final completedWeek = SummaryPeriod(SummaryKind.week, completedOn!);
        TaskSummary totals(SyncDevice device) => summarizeTasks(
          completedWeek,
          tasks: device.workspace.tasks,
          overrides: const {},
          lists: device.workspace.lists,
        );
        expect(completedWeek.contains(scheduledDay), isFalse);
        expect(totals(first).completedCount, 1);
        expect(totals(second).completedCount, 1);
        expect(
          totals(second).buckets.map((bucket) => bucket.count),
          totals(first).buckets.map((bucket) => bucket.count),
        );

        foreign = await SyncDevice.open(
          path: '${dir.path}/foreign.sqlite',
          accountId: other.workspaceId!,
          request: (path, method, body) =>
              other.authenticated(path, method: method, body: body),
        );
        await foreign.engine.run();
        expect(foreign.workspace.tasks, isEmpty);
        final cursor = (await first.sync.cursor())!;
        await expectLater(
          other.authenticated(
            'sync/changes?cursor=${Uri.encodeQueryComponent(cursor)}',
            method: 'GET',
          ),
          throwsA(isA<ApiFailure>()),
        );
        expect(first.workspace.pendingChangesCount, 0);
        expect(second.workspace.pendingChangesCount, 0);
      } finally {
        await first?.close();
        await second?.close();
        await foreign?.close();
        await account.logout();
        await other.logout();
        account.dispose();
        other.dispose();
        native.close();
        await dir.delete(recursive: true);
      }
    },
    skip: endpoint == null
        ? 'Requires isolated PHP/MySQL sync test server'
        : false,
  );
}
