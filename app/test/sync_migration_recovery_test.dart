import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/sync/sync_record.dart';

import 'support/sync_harness.dart';

void main() {
  for (final legacyWrite in [false, true]) {
    test(
      'reopening after a schema-2 client preserves sync state; legacy write=$legacyWrite',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'planivro-schema-recovery-',
        );
        addTearDown(() => directory.delete(recursive: true));
        final path = '${directory.path}/account.sqlite';
        Future<SyncDevice> open() => SyncDevice.open(
          path: path,
          accountId: 'one',
          request: (_, _, _) async => {},
        );
        var device = await open();
        var closed = false;
        try {
          final note = PlanivroNote(id: 'note', title: 'Remote version');
          await device.sync.applyPage({
            'changes': [
              SyncRecord('note', 'note', 7, false, note.toJson()).toJson(),
            ],
            'nextCursor': 'must-survive',
            'hasMore': false,
          });
          await device.workspace.refresh();
          await device.workspace.saveNote(note.copyWith(title: 'Offline edit'));
          final leased = (await device.sync.lease())!;
          expect(leased['baseRevision'], 7);
          await device.workspace.saveNote(
            note.copyWith(title: 'Newer offline edit'),
          );
          await device.workspace.saveTaskDraft(
            const TaskDraft(title: 'Unsent task'),
          );
          if (legacyWrite) {
            await device.workspace.saveTask(
              PlanivroTask(id: 'legacy', title: 'Older client input'),
            );
            await device.database.customStatement(
              "UPDATE outbox SET base_revision = NULL WHERE entity_kind = 'task' AND entity_id = 'legacy'",
            );
          }
          final queue = await device.database
              .customSelect('SELECT * FROM outbox ORDER BY rowid')
              .get();
          await device.database.customStatement('PRAGMA user_version = 2');
          await device.close();
          closed = true;
          device = await open();
          closed = false;
          expect(device.workspace.notes.single.title, 'Newer offline edit');
          expect(device.workspace.taskDraft!.title, 'Unsent task');
          expect(await device.sync.cursor(), 'must-survive');
          expect(await device.sync.lease(), leased);
          final recovered = await device.database
              .customSelect('SELECT * FROM outbox ORDER BY rowid')
              .get();
          for (var index = 0; index < queue.length; index++) {
            final expected = Map<String, Object?>.of(queue[index].data);
            if (expected['entity_id'] == 'legacy') {
              expected['base_revision'] = 0;
            }
            expect(recovered[index].data, expected);
          }
          final version = await device.database
              .customSelect('PRAGMA user_version')
              .getSingle();
          expect(version.read<int>('user_version'), 3);
        } finally {
          if (!closed) await device.close();
        }
      },
    );
  }
}
