import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/notes/domain/note_document.dart';
import 'package:planivro/features/tasks/domain/task_validation.dart';

void main() {
  test('supported rich text retains formatting and derives search text', () {
    final note = PlanivroNote(
      title: '  Идея ',
      deltaJson: jsonEncode([
        {
          'insert': 'Слова',
          'attributes': {'bold': true, 'size': '24', 'color': '#ff0000'},
        },
        {
          'insert': '\n',
          'attributes': {'header': 2},
        },
      ]),
    );
    final valid = validateNoteDocument(note);
    expect(valid.title, 'Идея');
    expect(valid.plainText, 'Слова\n');
    expect(valid.deltaJson, note.deltaJson);
  });

  test(
    'unrenderable documents cannot replace a saved note or create outbox work',
    () async {
      final database = PlanivroDatabase.memory();
      final workspace = await WorkspaceFactory.withDatabase(database);
      addTearDown(workspace.close);
      final original = PlanivroNote(
        title: 'Сохранённая',
        deltaJson: '[{"insert":"Текст\\n"}]',
      );
      await workspace.saveNote(original);
      final pending = workspace.pendingChangesCount;
      for (final operations in [
        [
          {'insert': {}},
          {'insert': '\n'},
        ],
        [
          {
            'insert': {'image': 'a', 'video': 'b'},
          },
          {'insert': '\n'},
        ],
        [
          {
            'insert': {'image': 'https://example.com/a.png'},
          },
          {'insert': '\n'},
        ],
        [
          {
            'insert': 'ok\n',
            'attributes': {'size': {}},
          },
        ],
        [
          {
            'insert': 'ok\n',
            'attributes': {'color': 'not-a-color'},
          },
        ],
        [
          {
            'insert': 'ok\n',
            'attributes': {'color': 'rgba(999,0,0,1)'},
          },
        ],
        [
          {
            'insert': 'ok\n',
            'attributes': {'size': '1e300'},
          },
        ],
        [
          {'insert': 'ok\n', 'retain': 2},
        ],
        [
          {'insert': 'missing final newline'},
        ],
      ]) {
        await expectLater(
          workspace.saveNote(
            original.copyWith(deltaJson: jsonEncode(operations)),
          ),
          throwsFormatException,
        );
        expect(workspace.notes.single.deltaJson, original.deltaJson);
        expect(
          (await database.readEntities('note', 'local')).single['deltaJson'],
          original.deltaJson,
        );
        expect(await database.pendingCount('local'), pending);
      }
    },
  );

  test(
    'task rules reject invalid links and dates independently of persistence',
    () {
      final task = PlanivroTask(
        title: '  Дело ',
        schedule: TaskSchedule.week,
        plannedDate: DateTime(2030, 6, 12),
      );
      final normalized = validateTask(task, listIds: [], noteIds: []);
      expect(normalized.title, 'Дело');
      expect(normalized.plannedDate!.weekday, DateTime.monday);
      expect(
        () => validateTask(
          task.copyWith(listId: 'missing'),
          listIds: [],
          noteIds: [],
        ),
        throwsArgumentError,
      );
      expect(
        () => validateTask(
          PlanivroTask(title: 'Без дня', schedule: TaskSchedule.day),
          listIds: [],
          noteIds: [],
        ),
        throwsArgumentError,
      );
    },
  );
}
