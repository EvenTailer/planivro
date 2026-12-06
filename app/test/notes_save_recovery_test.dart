import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/features/notes/presentation/notes_view.dart';

import 'support/workspace_harness.dart';

class _InterruptedNoteDatabase extends PlanivroDatabase {
  _InterruptedNoteDatabase() : super(NativeDatabase.memory());

  bool interruptNextWrite = false;
  final interrupted = Completer<void>();
  final release = Completer<void>();

  @override
  Future<void> writeEntities(String accountId, List<EntityWrite> writes) async {
    if (interruptNextWrite && writes.any((write) => write.kind == 'note')) {
      interruptNextWrite = false;
      interrupted.complete();
      await release.future;
      throw StateError('Temporary note write failure');
    }
    await super.writeEntities(accountId, writes);
  }
}

Future<NotesViewState> openNoteEditor(
  WidgetTester tester,
  WorkspaceController workspace,
  String noteId,
) async {
  tester.view.physicalSize = const Size(1440, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(PlanivroApp(controller: workspace));
  await tester.tap(find.widgetWithText(ListTile, 'Заметки'));
  await settleWorkspace(tester, workspace);
  await tester.tap(find.widgetWithText(ListTile, 'Восстановление'));
  await settleWorkspace(tester, workspace);
  expect(tester.widget<NotesView>(find.byType(NotesView)).selectedId, noteId);
  return tester.state<NotesViewState>(find.byType(NotesView));
}

void main() {
  testWidgets('a failed note save can flush again without editing the note', (
    tester,
  ) async {
    final database = PlanivroDatabase.memory();
    final workspace = (await tester.runAsync(
      () => WorkspaceFactory.withDatabase(database),
    ))!;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpWorkspaceOperation(tester, workspace.close);
    });
    final note = PlanivroNote(title: 'Восстановление');
    await tester.runAsync(() => workspace.saveNote(note));
    final state = await openNoteEditor(tester, workspace, note.id);
    await tester.runAsync(
      () => database.customStatement('''
        CREATE TEMP TRIGGER reject_note_write BEFORE INSERT ON notes
        BEGIN SELECT RAISE(ABORT, 'temporary storage failure'); END
      '''),
    );
    tester
        .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
        .controller
        .replaceText(
          0,
          0,
          'Не потерять',
          const TextSelection.collapsed(offset: 11),
        );
    await tester.pump();
    expect(await pumpWorkspaceOperation(tester, state.flush), isFalse);
    expect(workspace.notes.single.plainText, '\n');
    await tester.runAsync(
      () => database.customStatement('DROP TRIGGER reject_note_write'),
    );

    // Retrying navigation must recover the same snapshot without another edit.
    await tester.tap(find.widgetWithText(ListTile, 'Все задачи'));
    await waitForWorkspaceUI(
      tester,
      () => find.byType(NotesView).evaluate().isEmpty,
      description: 'navigation after storage recovered',
    );
    await settleWorkspace(tester, workspace);
    expect(workspace.notes.single.plainText, 'Не потерять\n');
    expect(
      await pumpWorkspaceOperation(
        tester,
        () => database.pendingCount('local'),
      ),
      1,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('an older failed save cannot replace newer note input', (
    tester,
  ) async {
    final database = _InterruptedNoteDatabase();
    final workspace = (await tester.runAsync(
      () => WorkspaceFactory.withDatabase(database),
    ))!;
    addTearDown(() async {
      if (!database.release.isCompleted) database.release.complete();
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpWorkspaceOperation(tester, workspace.close);
    });
    final note = PlanivroNote(title: 'Восстановление');
    await tester.runAsync(() => workspace.saveNote(note));
    final state = await openNoteEditor(tester, workspace, note.id);
    final controller = tester
        .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
        .controller;
    final document = controller.document;
    database.interruptNextWrite = true;
    controller.replaceText(
      0,
      0,
      'Ранний текст',
      const TextSelection.collapsed(offset: 12),
    );
    await tester.pump();
    final flushing = state.flush();
    await waitForWorkspaceUI(
      tester,
      () => database.interrupted.isCompleted,
      description: 'interrupted note save started',
    );
    controller.replaceText(
      'Ранний текст'.length,
      0,
      ' и новая мысль',
      const TextSelection.collapsed(offset: 26),
    );
    await tester.pump();
    database.release.complete();
    expect(await pumpWorkspaceOperation(tester, () => flushing), isTrue);
    expect(workspace.notes.single.plainText, 'Ранний текст и новая мысль\n');
    expect(document.toPlainText(), workspace.notes.single.plainText);
    expect(
      await pumpWorkspaceOperation(
        tester,
        () => database.pendingCount('local'),
      ),
      1,
    );
    expect(tester.takeException(), isNull);
  });
}
