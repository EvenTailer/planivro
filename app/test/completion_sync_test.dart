import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/network/json_api.dart';
import 'package:planivro/features/statistics/domain/task_summary.dart';

import 'support/sync_harness.dart';

class _CompletionServer {
  bool supportsCompletionDates = false;
  bool failNextPush = false;
  final pushes = <Map<String, dynamic>>[];
  final _changes = <Map<String, dynamic>>[];

  Future<Map<String, dynamic>> request(
    String path,
    String method,
    Map<String, Object?> body,
  ) async {
    if (method == 'GET') {
      final query = Uri.parse(path).queryParameters;
      final cursor = int.parse(query['cursor'] ?? '0');
      return {
        'changes': _changes.skip(cursor).toList(),
        'nextCursor': '${_changes.length}',
        'hasMore': false,
        if (supportsCompletionDates) 'supportsCompletionDates': true,
      };
    }
    final push = (body['operations'] as List).single as Map<String, dynamic>;
    pushes.add(push);
    if (failNextPush) {
      failNextPush = false;
      throw const ApiFailure('network_unavailable', networkUnavailable: true);
    }
    final data = {...push['data'] as Map<String, dynamic>};
    if (supportsCompletionDates) {
      data.putIfAbsent('completedOn', () => null);
    } else {
      expect(data.containsKey('completedOn'), isFalse);
    }
    final record = <String, dynamic>{
      'entity': push['entity'],
      'id': push['id'],
      'revision': (push['baseRevision'] as int) + 1,
      'deleted': push['deleted'],
      'data': data,
    };
    _changes.add(record);
    return {
      'results': [
        {
          'operationId': push['operationId'],
          'status': 'accepted',
          'record': record,
        },
      ],
    };
  }
}

void main() {
  final completedOn = DateTime(2026, 12, 14);

  TaskSummary summary(SyncDevice device) => summarizeTasks(
    SummaryPeriod(SummaryKind.week, completedOn),
    tasks: device.workspace.tasks,
    overrides: const {},
    lists: device.workspace.lists,
  );

  test(
    'a server upgrade converges two devices on the original completion day',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'planivro-completion-sync-',
      );
      addTearDown(() => dir.delete(recursive: true));
      final server = _CompletionServer();
      final writer = await SyncDevice.open(
        path: '${dir.path}/writer.sqlite',
        accountId: 'one',
        request: server.request,
      );
      addTearDown(writer.close);
      final reader = await SyncDevice.open(
        path: '${dir.path}/reader.sqlite',
        accountId: 'one',
        request: server.request,
      );
      addTearDown(reader.close);

      await writer.workspace.saveTask(
        PlanivroTask(
          title: 'Offline completion',
          completed: true,
          completedOn: completedOn,
        ),
      );
      await writer.engine.run();
      await reader.engine.run();
      expect(summary(writer).completedCount, 1);
      expect(summary(reader).completedCount, 0);
      expect(summary(reader).hasUndatedCompletions, isTrue);

      server.supportsCompletionDates = true;
      await writer.engine.run();
      await reader.engine.run();
      expect(server.pushes, hasLength(2));
      expect(server.pushes.last['data']['completedOn'], '2026-12-14');
      expect(summary(reader).completedCount, 1);
      expect(summary(reader).hasUndatedCompletions, isFalse);
      expect(
        summary(reader).buckets.map((bucket) => bucket.count),
        summary(writer).buckets.map((bucket) => bucket.count),
      );
    },
  );

  test('an old queued wire preserves its local day when retried after the hosting upgrade', () async {
    final dir = await Directory.systemTemp.createTemp(
      'planivro-completion-retry-',
    );
    addTearDown(() => dir.delete(recursive: true));
    final server = _CompletionServer()..failNextPush = true;
    final device = await SyncDevice.open(
      path: '${dir.path}/device.sqlite',
      accountId: 'one',
      request: server.request,
    );
    addTearDown(device.close);

    await device.workspace.saveTask(
      PlanivroTask(
        title: 'Complete while offline',
        completed: true,
        completedOn: completedOn,
      ),
    );
    await expectLater(device.engine.run(), throwsA(isA<ApiFailure>()));
    expect(server.pushes.single['data'].containsKey('completedOn'), isFalse);
    server.supportsCompletionDates = true;

    await device.engine.run();
    expect(server.pushes[1], server.pushes[0]);
    expect(device.workspace.tasks.single.completedOn, completedOn);

    await device.engine.run();
    expect(server.pushes, hasLength(3));
    expect(server.pushes.last['data']['completedOn'], '2026-12-14');
    expect(device.workspace.pendingChangesCount, 0);
  });
}
