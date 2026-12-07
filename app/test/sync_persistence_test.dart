import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/network/json_api.dart';
import 'package:planivro/core/sync/sync_record.dart';

import 'support/sync_harness.dart';

void main() {
  test('a rejected record stays editable and does not block unrelated queued content', () async {
    final dir = await Directory.systemTemp.createTemp(
      'planivro-sync-rejected-',
    );
    addTearDown(() => dir.delete(recursive: true));
    var rejectList = true;
    final device = await SyncDevice.open(
      path: '${dir.path}/device.sqlite',
      accountId: 'one',
      request: (path, method, body) async {
        if (method == 'GET') {
          return {'changes': [], 'nextCursor': 'cursor', 'hasMore': false};
        }
        final op = (body['operations'] as List).single as Map<String, dynamic>;
        if (op['entity'] == 'list' && rejectList) {
          throw const ApiFailure('invalid_content', status: 422);
        }
        return {
          'results': [
            {
              'operationId': op['operationId'],
              'status': 'accepted',
              'record': {...op, 'revision': 1},
            },
          ],
        };
      },
    );
    addTearDown(device.close);
    await device.workspace.saveList(name: 'Needs correction');
    await device.workspace.saveTask(PlanivroTask(title: 'Independent task'));
    await device.engine.run();
    expect(device.workspace.pendingChangesCount, 1);
    final conflict = (await device.sync.conflicts()).single;
    expect(conflict.reason, 'invalid_content');
    final list = device.workspace.lists.single;
    await device.workspace.saveList(id: list.id, name: 'Corrected');
    await device.sync.resolve('list', list.id, keepLocal: true);
    rejectList = false;
    await device.engine.run();
    expect(device.workspace.pendingChangesCount, 0);
    expect(device.workspace.lists.single.name, 'Corrected');
    expect(await device.sync.conflicts(), isEmpty);
  });

  test('leased retry stays immutable across edits and restart; server versions are independent of local revisions', () async {
    final dir = await Directory.systemTemp.createTemp('planivro-sync-');
    addTearDown(() => dir.delete(recursive: true));
    Future<Map<String, dynamic>> offline(
      String path,
      String method,
      Map<String, Object?> body,
    ) async =>
        throw const ApiFailure('network_unavailable', networkUnavailable: true);
    var device = await SyncDevice.open(
      path: '${dir.path}/device.sqlite',
      accountId: 'one',
      request: offline,
    );
    final note = PlanivroNote(
      id: 'n',
      title: 'First',
      deltaJson: '[{"insert":"First\\n"}]',
    );
    await device.workspace.saveNote(note);
    final first = await device.sync.lease();
    expect(first!['baseRevision'], 0);
    await device.workspace.saveNote(note.copyWith(title: 'Second'));
    await expectLater(device.engine.run(), throwsA(isA<ApiFailure>()));
    expect(device.workspace.pendingChangesCount, 2);
    await device.close();
    device = await SyncDevice.open(
      path: '${dir.path}/device.sqlite',
      accountId: 'one',
      request: offline,
    );
    expect(await device.sync.lease(), first);
    final accepted = SyncRecord(
      'note',
      'n',
      9,
      false,
      note.toJson().cast<String, dynamic>(),
    );
    await device.sync.acknowledge(first, {
      'operationId': first['operationId'],
      'status': 'accepted',
      'record': accepted.toJson(),
    });
    await device.workspace.refresh();
    expect(device.workspace.notes.single.title, 'Second');
    final next = await device.sync.lease();
    expect(next!['baseRevision'], 9);
    expect(next['operationId'], isNot(first['operationId']));
    expect((next['data'] as Map)['title'], 'Second');
    await device.close();
  });

  test('page application and cursor roll back together and incoming records do not requeue writes', () async {
    final dir = await Directory.systemTemp.createTemp('planivro-sync-page-');
    addTearDown(() => dir.delete(recursive: true));
    final device = await SyncDevice.open(
      path: '${dir.path}/device.sqlite',
      accountId: 'one',
      request: (_, _, _) async => {},
    );
    addTearDown(device.close);
    final list = SyncRecord('list', 'l', 2, false, {
      'id': 'l',
      'name': 'Remote',
      'color': 0xff123456,
    });
    final page = {
      'changes': [list.toJson()],
      'nextCursor': 'cursor-one',
      'hasMore': false,
    };
    await device.database.customStatement(
      "CREATE TRIGGER fail_cursor BEFORE INSERT ON sync_state BEGIN SELECT RAISE(ABORT, 'simulated failure'); END",
    );
    await expectLater(device.sync.applyPage(page), throwsA(anything));
    expect(await device.sync.cursor(), isNull);
    expect(await device.database.readEntities('list', 'one'), isEmpty);
    await device.database.customStatement('DROP TRIGGER fail_cursor');
    await device.sync.applyPage(page);
    await device.workspace.refresh();
    expect(device.workspace.lists.single.name, 'Remote');
    expect(await device.sync.cursor(), 'cursor-one');
    expect(device.workspace.pendingChangesCount, 0);
    await device.sync.applyPage(page);
    expect(await device.database.pendingCount('one'), 0);
    expect(await device.database.readEntities('list', 'other'), isEmpty);
    final broken = {
      ...page,
      'nextCursor': 'cursor-bad',
      'changes': [
        list.toJson(),
        {'invalid': true},
      ],
    };
    await expectLater(
      device.sync.applyPage(broken),
      throwsA(isA<ApiFailure>()),
    );
    expect(await device.sync.cursor(), 'cursor-one');
  });

  test('pull never silently rebases a pending edit; choosing a side consumes only that entity queue', () async {
    final dir = await Directory.systemTemp.createTemp(
      'planivro-sync-conflict-',
    );
    addTearDown(() => dir.delete(recursive: true));
    final device = await SyncDevice.open(
      path: '${dir.path}/device.sqlite',
      accountId: 'one',
      request: (_, _, _) async => {},
    );
    addTearDown(device.close);
    final original = PlanivroNote(id: 'n', title: 'Original');
    Map<String, dynamic> page(SyncRecord record, String cursor) => {
      'changes': [record.toJson()],
      'nextCursor': cursor,
      'hasMore': false,
    };
    await device.sync.applyPage(
      page(
        SyncRecord(
          'note',
          'n',
          5,
          false,
          original.toJson().cast<String, dynamic>(),
        ),
        'five',
      ),
    );
    await device.workspace.refresh();
    await device.workspace.saveNote(
      original.copyWith(title: 'My offline version'),
    );
    final remote = SyncRecord(
      'note',
      'n',
      6,
      false,
      original.copyWith(title: 'Other device').toJson().cast<String, dynamic>(),
    );
    await device.sync.applyPage(page(remote, 'six'));
    final op = (await device.sync.lease())!;
    expect(op['baseRevision'], 5);
    await device.sync.acknowledge(op, {
      'operationId': op['operationId'],
      'status': 'conflict',
      'incoming': op,
      'current': remote.toJson(),
    });
    await device.workspace.saveNote(original.copyWith(title: 'My latest text'));
    expect(await device.sync.lease(), isNull);
    final conflict = (await device.sync.conflicts()).single;
    expect(conflict.local['title'], 'My latest text');
    expect(conflict.remote!.data['title'], 'Other device');
    await device.sync.resolve('note', 'n', keepLocal: true);
    final resolution = (await device.sync.lease())!;
    expect(resolution['baseRevision'], 6);
    expect((resolution['data'] as Map)['title'], 'My latest text');
    expect(resolution['operationId'], isNot(op['operationId']));
    expect(jsonEncode(resolution), isNot(contains('userId')));
  });
}
