import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/app/workspace/sqlite_workspace_store.dart';
import 'package:planivro/app/workspace/workspace_controller.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/lists/data/list_repository.dart';
import 'package:planivro/features/notes/data/note_repository.dart';
import 'package:planivro/features/statistics/domain/task_summary.dart';
import 'package:planivro/features/tasks/data/task_draft_repository.dart';
import 'package:planivro/features/tasks/data/task_repository.dart';

Future<WorkspaceController> _open(
  PlanivroDatabase database,
  DateTime Function() now,
) async {
  const account = 'qa';
  final workspace = WorkspaceController(
    SqliteWorkspaceStore(
      database: database,
      accountId: account,
      tasks: TaskRepository(database, account),
      lists: ListRepository(database, account),
      notes: NoteRepository(database, account),
      drafts: TaskDraftRepository(database, account),
    ),
    now: now,
  );
  await workspace.initialize();
  return workspace;
}

Future<void> _close(WorkspaceController workspace) async {
  await workspace.close();
  workspace.dispose();
}

void main() {
  test(
    'completion and outbox roll back together and survive a disk reopen',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'planivro-completion-store-',
      );
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/work.sqlite';
      final datePlanned = DateTime(2026, 12, 11);
      var now = DateTime(2026, 12, 14, 0, 5);
      final database = await PlanivroDatabase.openFile(path);
      final writer = await _open(database, () => now);
      try {
        await writer.saveTask(
          PlanivroTask(
            title: 'Postponed appointment',
            schedule: TaskSchedule.day,
            plannedDate: datePlanned,
          ),
        );
        final occurrence = writer.occurrences(datePlanned, datePlanned).single;
        final baselineCount = writer.pendingChangesCount;
        await database.customStatement('''
        CREATE TEMP TRIGGER reject_outbox BEFORE INSERT ON outbox
        BEGIN SELECT RAISE(ABORT, 'qa-completion-rollback'); END
      ''');

        await expectLater(
          writer.toggleOccurrence(occurrence),
          throwsA(
            predicate(
              (Object error) =>
                  error.toString().contains('qa-completion-rollback'),
            ),
          ),
        );
        await writer.refresh();
        expect(writer.tasks.single.completed, isFalse);
        expect(writer.tasks.single.completedOn, isNull);
        expect(writer.pendingChangesCount, baselineCount);

        await database.customStatement('DROP TRIGGER reject_outbox');
        await writer.toggleOccurrence(occurrence);
        expect(writer.tasks.single.completedOn, DateTime(2026, 12, 14));
        expect(writer.pendingChangesCount, baselineCount + 1);
      } finally {
        await _close(writer);
      }

      final reader = await _open(
        await PlanivroDatabase.openFile(path),
        () => now,
      );
      try {
        expect(reader.tasks.single.completedOn, DateTime(2026, 12, 14));
        now = DateTime(2026, 12, 15, 23, 30);
        await reader.saveTask(
          reader.tasks.single.copyWith(title: 'Edited next day'),
        );
        expect(reader.tasks.single.completedOn, DateTime(2026, 12, 14));
        final occurrence = reader.occurrences(datePlanned, datePlanned).single;
        await reader.toggleOccurrence(occurrence);
        expect(reader.tasks.single.completedOn, isNull);
        expect(reader.tasks.single.completed, isFalse);
        await reader.toggleOccurrence(occurrence);
        expect(reader.tasks.single.completedOn, DateTime(2026, 12, 15));
      } finally {
        await _close(reader);
      }
    },
  );

  test(
    'moving or cancelling a completed repeat changes only that occurrence',
    () async {
      final friday = DateTime(2026, 12, 11);
      final saturday = DateTime(2026, 12, 12);
      final monday = DateTime(2026, 12, 14);
      final tuesday = DateTime(2026, 12, 15);
      final workspace = await _open(
        PlanivroDatabase.memory(),
        () => DateTime(2026, 12, 14, 0, 5),
      );
      addTearDown(() => _close(workspace));
      await workspace.saveTask(
        PlanivroTask(
          title: 'Daily task',
          schedule: TaskSchedule.day,
          plannedDate: friday,
          recurrence: RecurrenceRule(
            frequency: RepeatFrequency.daily,
            until: saturday,
          ),
        ),
      );
      final first = workspace.occurrences(friday, friday).single;
      final second = workspace.occurrences(saturday, saturday).single;
      await workspace.toggleOccurrence(first);
      await workspace.moveOccurrence(first, tuesday);
      await workspace.toggleOccurrence(second);
      final before = await workspace.store.load();
      expect(before.overrides[first.key]?.completedOn, monday);
      expect(before.overrides[first.key]?.movedDate, tuesday);
      expect(before.overrides[second.key]?.completedOn, monday);

      await workspace.deleteOccurrence(
        workspace.occurrences(tuesday, tuesday).single,
      );
      final after = await workspace.store.load();
      final summary = summarizeTasks(
        SummaryPeriod(SummaryKind.week, monday),
        tasks: after.tasks,
        overrides: after.overrides,
        lists: after.lists,
      );
      expect(summary.completedCount, 1);
      expect(summary.buckets.first.count, 1);
      expect(after.overrides[second.key]?.completedOn, monday);
      expect(workspace.occurrences(tuesday, tuesday), isEmpty);
    },
  );
}
