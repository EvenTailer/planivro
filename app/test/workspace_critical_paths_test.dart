import 'dart:convert';
import 'dart:io';

import 'support/workspace_harness.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as path;
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/features/lists/data/list_repository.dart';
import 'package:planivro/features/notes/data/note_repository.dart';
import 'package:planivro/features/notes/presentation/notes_view.dart';
import 'package:planivro/features/tasks/data/task_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final size in [const Size(1024, 768), const Size(390, 844)]) {
    testWidgets(
      'real shell navigation is usable at ${size.width}x${size.height}',
      (tester) async {
        final renderErrors = <String>[];
        final originalHandler = FlutterError.onError!;
        FlutterError.onError = (details) {
          renderErrors.add(details.toString());
          originalHandler(details);
        };
        addTearDown(() => FlutterError.onError = originalHandler);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final workspace = (await tester.runAsync(
          () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
        ))!;
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox.shrink());
          await pumpWorkspaceOperation(tester, workspace.close);
        });
        final today = dateOnly(DateTime.now());
        await tester.runAsync(
          () => workspace.saveTask(
            PlanivroTask(
              id: 'ui-repeat',
              title: 'Повторяющаяся проверка',
              schedule: TaskSchedule.day,
              plannedDate: today,
              recurrence: RecurrenceRule(
                frequency: RepeatFrequency.daily,
                until: addCalendarDays(today, 7),
              ),
            ),
          ),
        );
        await tester.pumpWidget(PlanivroApp(controller: workspace));
        await settleWorkspace(tester, workspace);
        expect(
          tester.takeException(),
          isNull,
          reason: 'Initial week must render without overflow',
        );
        expect(
          find.widgetWithText(FilledButton, 'Добавить задачу'),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(OutlinedButton, 'Добавить заметку'),
          findsOneWidget,
        );

        for (final label in ['Все задачи', 'Сегодня', 'Заметки', 'Неделя']) {
          debugPrint('QA navigation: $label at $size');
          await tester.tap(find.byTooltip('Открыть меню'));
          await settleWorkspace(tester, workspace);
          await tester.tap(find.widgetWithText(ListTile, label));
          await settleWorkspace(tester, workspace);
          final heading = label == 'Неделя' ? 'Моя неделя' : label;
          await waitForWorkspaceUI(
            tester,
            () =>
                !tester
                    .state<ScaffoldState>(find.byType(Scaffold).first)
                    .isDrawerOpen &&
                find.text(heading).hitTestable().evaluate().isNotEmpty,
            description: 'closed drawer and $heading heading',
          );
          await settleWorkspace(tester, workspace);
          expect(
            tester.takeException(),
            isNull,
            reason:
                '$label must work without range errors or overflow. ${renderErrors.join('\n')}',
          );
          if (label == 'Все задачи') {
            final completion = find.byWidgetPredicate(
              (widget) =>
                  widget is Checkbox &&
                  (widget.semanticLabel ?? '').startsWith('Завершить:'),
            );
            if (completion.evaluate().isNotEmpty) {
              await tester.tap(completion.first);
              await settleWorkspace(tester, workspace);
              expect(
                find.textContaining('Повторение изменено'),
                findsNothing,
                reason:
                    'A recurring card must carry a real occurrence identity',
              );
            }
          }
        }
        await tester.tap(find.widgetWithText(FilledButton, 'Добавить задачу'));
        debugPrint('QA task composer opened at $size');
        await settleWorkspace(tester, workspace);
        await waitForWorkspaceUI(
          tester,
          () => find.byType(AlertDialog).evaluate().isNotEmpty,
          description: 'task dialog after workspace flush',
        );
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('Когда сделать'), findsOneWidget);
        expect(
          tester.takeException(),
          isNull,
          reason: 'Task dialog must fit and localize',
        );
        await tester.tap(find.text('Отмена'));
        await settleWorkspace(tester, workspace);
        await tester.tap(
          find.widgetWithText(OutlinedButton, 'Добавить заметку'),
        );
        debugPrint('QA note creation requested at $size');
        await settleWorkspace(tester, workspace);
        await waitForWorkspaceUI(
          tester,
          () =>
              workspace.notes.length == 1 &&
              find.byType(quill.QuillEditor).evaluate().isNotEmpty,
          description: 'created note and its Quill editor',
        );
        await settleWorkspace(tester, workspace);
        expect(workspace.notes, hasLength(1));
        expect(find.byType(quill.QuillSimpleToolbar), findsOneWidget);
        expect(find.byType(quill.QuillEditor), findsOneWidget);
        expect(
          tester.takeException(),
          isNull,
          reason: 'The real Quill editor and its localization must render',
        );
        final editor = tester
            .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
            .controller;
        final noteView = tester.state<NotesViewState>(find.byType(NotesView));
        debugPrint('QA note editor ready at $size');
        editor.document.insert(0, 'Формат');
        editor.formatText(0, 6, quill.Attribute.bold);
        editor.formatText(0, 6, quill.Attribute.fromKeyValue('size', '22'));
        expect(
          await pumpWorkspaceOperation(tester, noteView.flush),
          isTrue,
          reason: 'Wait for the actual debounced draft to persist',
        );
        await settleWorkspace(tester, workspace);
        expect(workspace.notes.single.deltaJson, contains('"bold":true'));
        expect(workspace.notes.single.deltaJson, contains('"size":"22"'));
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  test(
    'queued duplicate list creation cannot leave duplicate data or outbox',
    () async {
      final workspace = await WorkspaceFactory.withDatabase(
        PlanivroDatabase.memory(),
      );
      addTearDown(workspace.close);

      final first = workspace.saveList(name: 'Мои проекты');
      final duplicate = workspace.saveList(name: '  МОИ ПРОЕКТЫ  ');
      final rejection = expectLater(duplicate, throwsArgumentError);
      await first;
      await rejection;

      expect(workspace.lists, hasLength(1));
      expect(workspace.lists.single.name, 'Мои проекты');
      expect(workspace.pendingChangesCount, 1);
      await workspace.saveList(name: 'Другое');
      expect(workspace.lists, hasLength(2));
    },
  );

  test('rejecting damaged rich text preserves the last valid note', () async {
    final workspace = await WorkspaceFactory.withDatabase(
      PlanivroDatabase.memory(),
    );
    addTearDown(workspace.close);
    final original = PlanivroNote(
      id: 'protected-note',
      title: 'Не потерять',
      deltaJson: jsonEncode([
        {
          'insert': 'Текст',
          'attributes': {'bold': true},
        },
        {'insert': '\n'},
      ]),
    );
    await workspace.saveNote(original);
    final previous = workspace.notes.single;
    final pendingBeforeInvalidSave = workspace.pendingChangesCount;

    await expectLater(
      workspace.saveNote(
        previous.copyWith(deltaJson: '[{"insert":"без завершающей строки"}]'),
      ),
      throwsFormatException,
    );
    await workspace.refresh();

    expect(workspace.notes.single.deltaJson, previous.deltaJson);
    expect(workspace.notes.single.plainText, 'Текст\n');
    expect(workspace.pendingChangesCount, pendingBeforeInvalidSave);
  });

  test('same entity ID stays isolated by account, including outbox', () async {
    final database = PlanivroDatabase.memory();
    addTearDown(database.close);
    final first = TaskRepository(database, 'first');
    final second = TaskRepository(database, 'second');

    await first.save(PlanivroTask(id: 'shared-id', title: 'Первая запись'));
    await second.save(PlanivroTask(id: 'shared-id', title: 'Другая запись'));

    expect((await first.load()).single.title, 'Первая запись');
    expect((await second.load()).single.title, 'Другая запись');
    expect(await database.pendingCount('first'), 1);
    expect(await database.pendingCount('second'), 1);
    await first.delete((await first.load()).single);
    expect(await first.load(), isEmpty);
    expect((await second.load()).single.title, 'Другая запись');
    expect(await database.pendingCount('second'), 1);
  });

  test('failed outbox insert rolls back content and revision', () async {
    final database = PlanivroDatabase.memory();
    addTearDown(database.close);
    final tasks = TaskRepository(database, 'local');
    final original = PlanivroTask(id: 'atomic-task', title: 'До ошибки');
    await tasks.save(original);
    await database.customStatement('''
      CREATE TEMP TRIGGER fail_outbox BEFORE INSERT ON outbox
      BEGIN SELECT RAISE(ABORT, 'qa-outbox-failure'); END
    ''');

    await expectLater(
      tasks.save(original.copyWith(title: 'Нельзя частично сохранить')),
      throwsA(
        predicate((error) => error.toString().contains('qa-outbox-failure')),
      ),
    );

    expect((await tasks.load()).single.title, 'До ошибки');
    expect(await database.pendingCount('local'), 1);
    final revision = await database
        .customSelect(
          "SELECT revision FROM tasks WHERE user_id = 'local' AND id = 'atomic-task'",
        )
        .getSingle();
    expect(revision.read<int>('revision'), 1);
  });

  test('a failed later write rolls back the entire mutation batch', () async {
    final database = PlanivroDatabase.memory();
    addTearDown(database.close);
    await database.pendingCount('local');

    await expectLater(
      database.writeEntities('local', [
        EntityWrite(
          'task',
          'first-write',
          PlanivroTask(id: 'first-write', title: 'Не должна остаться').toJson(),
        ),
        const EntityWrite('unknown-kind', 'second-write', {}),
      ]),
      throwsArgumentError,
    );

    expect(await TaskRepository(database, 'local').load(), isEmpty);
    expect(await database.pendingCount('local'), 0);
  });

  test(
    'deleting a list preserves tasks and queues their reassignment',
    () async {
      final database = PlanivroDatabase.memory();
      addTearDown(database.close);
      final lists = ListRepository(database, 'local');
      final tasks = TaskRepository(database, 'local');
      final list = TaskList(id: 'work', name: 'Работа');
      await lists.save(list);
      await tasks.save(
        PlanivroTask(id: 'linked', title: 'Сохранить задачу', listId: list.id),
      );
      await tasks.save(PlanivroTask(id: 'unlinked', title: 'Другая задача'));
      final pendingBeforeDelete = await database.pendingCount('local');

      final workspace = await WorkspaceFactory.withDatabase(database);
      await workspace.deleteList(list.id);

      expect(await lists.load(), isEmpty);
      final remaining = await tasks.load();
      expect(remaining, hasLength(2));
      expect(
        remaining.singleWhere((task) => task.id == 'linked').listId,
        isNull,
      );
      expect(
        remaining.singleWhere((task) => task.id == 'unlinked').title,
        'Другая задача',
      );
      expect(await database.pendingCount('local'), pendingBeforeDelete + 2);
    },
  );

  test(
    'deleting a note clears its task link without deleting the task',
    () async {
      final database = PlanivroDatabase.memory();
      addTearDown(database.close);
      final notes = NoteRepository(database, 'local');
      final tasks = TaskRepository(database, 'local');
      final note = PlanivroNote(id: 'note', title: 'Свободная запись');
      await notes.save(note);
      await tasks.save(
        PlanivroTask(id: 'task', title: 'Связанное действие', noteId: note.id),
      );
      final pendingBeforeDelete = await database.pendingCount('local');

      final workspace = await WorkspaceFactory.withDatabase(database);
      await workspace.deleteNote(note.id);

      expect(await notes.load(), isEmpty);
      final task = (await tasks.load()).single;
      expect(task.id, 'task');
      expect(task.noteId, isNull);
      expect(await database.pendingCount('local'), pendingBeforeDelete + 2);
    },
  );

  test(
    'rich-text attributes and outbox survive closing the real database file',
    () async {
      final directory = await Directory.systemTemp.createTemp('planivro-qa-');
      final databasePath = path.join(directory.path, 'заметки.sqlite');
      final opened = <PlanivroDatabase>[];
      addTearDown(() async {
        for (final database in opened) {
          await database.close();
        }
        final target = await directory.resolveSymbolicLinks();
        final tempRoot = await Directory.systemTemp.resolveSymbolicLinks();
        expect(path.isWithin(tempRoot, target), isTrue);
        expect(path.basename(target).startsWith('planivro-qa-'), isTrue);
        await Directory(target).delete(recursive: true);
      });
      final delta = [
        {
          'insert': 'Полужирное',
          'attributes': {'bold': true, 'size': '22'},
        },
        {'insert': ' и обычный текст\n'},
      ];
      final first = await PlanivroDatabase.openFile(databasePath);
      opened.add(first);
      await NoteRepository(first, 'local').save(
        PlanivroNote(
          id: 'formatted-note',
          title: 'Моя запись',
          deltaJson: jsonEncode(delta),
          plainText: 'Полужирное и обычный текст\n',
        ),
      );
      await first.close();
      opened.remove(first);

      final reopened = await PlanivroDatabase.openFile(databasePath);
      opened.add(reopened);
      final saved = (await NoteRepository(reopened, 'local').load()).single;
      expect(jsonDecode(saved.deltaJson), delta);
      expect(saved.plainText, 'Полужирное и обычный текст\n');
      expect(await reopened.pendingCount('local'), 1);
    },
  );
}
