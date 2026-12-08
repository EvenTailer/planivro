import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/notes/presentation/notes_view.dart';

import 'support/workspace_harness.dart';

void main() {
  testWidgets('landscape tablet keeps the note and caret above the keyboard', (
    tester,
  ) async {
    const screen = Size(1100, 680);
    const keyboardHeight = 390.0;
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final workspace = (await tester.runAsync(
      () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
    ))!;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(workspace.close);
    });
    final note = PlanivroNote(title: 'Заметка на планшете');
    await tester.runAsync(() => workspace.saveNote(note));
    await tester.pumpWidget(PlanivroApp(controller: workspace));
    await settleWorkspace(tester, workspace);
    await tester.tap(find.widgetWithText(ListTile, 'Заметки'));
    await settleWorkspace(tester, workspace);
    final editor = find.byType(quill.QuillEditor);
    await tester.tapAt(tester.getTopLeft(editor) + const Offset(12, 18));
    await tester.pump();
    final rawEditor = tester.state<quill.QuillRawEditorState>(
      find.byType(quill.QuillRawEditor),
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: keyboardHeight);
    await tester.pump(const Duration(milliseconds: 350));
    final viewport = tester.getRect(editor);
    expect(viewport.bottom, lessThanOrEqualTo(screen.height - keyboardHeight));
    expect(viewport.height, greaterThanOrEqualTo(120));
    expect(tester.widget<quill.QuillEditor>(editor).focusNode.hasFocus, isTrue);

    final text = List.generate(
      18,
      (index) => 'Строка заметки ${index + 1}\n',
    ).join();
    final selection = TextSelection.collapsed(offset: text.length - 1);
    tester.testTextInput.updateEditingValue(
      TextEditingValue(text: text, selection: selection),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 150));
    final controller = tester.widget<quill.QuillEditor>(editor).controller;
    expect(controller.selection, selection);
    final renderEditor = rawEditor.renderEditor;
    final caret = renderEditor.getLocalRectForCaret(selection.extent);
    final globalCaret = caret.shift(renderEditor.localToGlobal(Offset.zero));
    expect(globalCaret.top, greaterThanOrEqualTo(viewport.top));
    expect(globalCaret.bottom, lessThanOrEqualTo(viewport.bottom));
    final state = tester.state<NotesViewState>(find.byType(NotesView));
    expect(await pumpWorkspaceOperation(tester, state.flush), isTrue);
    await tester.tap(find.byTooltip('Скрыть клавиатуру'));
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(find.text(note.title), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('phone note stays editable above keyboard at scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final workspace = (await tester.runAsync(
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(workspace.close);
      });
      final note = PlanivroNote(
        title: 'Маленькие привычки: начало большого сценария',
      );
      await tester.runAsync(() => workspace.saveNote(note));
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await settleWorkspace(tester, workspace);
      await tester.tap(find.byKey(const ValueKey('toggle-sidebar')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Заметки'));
      await settleWorkspace(tester, workspace);
      await tester.tap(find.text(note.title));
      await settleWorkspace(tester, workspace);
      final editor = find.byType(quill.QuillEditor);
      await tester.tapAt(tester.getTopLeft(editor) + const Offset(12, 12));
      await tester.pump();
      expect(
        tester.widget<quill.QuillEditor>(editor).focusNode.hasFocus,
        isTrue,
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pump(const Duration(milliseconds: 350));
      expect(tester.takeException(), isNull);
      final area = tester.getRect(editor);
      expect(area.bottom, lessThanOrEqualTo(524));
      expect(area.height, greaterThanOrEqualTo(120));
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'Сохранить мысль\n',
          selection: TextSelection.collapsed(offset: 15),
        ),
      );
      await tester.pump();
      final state = tester.state<NotesViewState>(find.byType(NotesView));
      expect(await pumpWorkspaceOperation(tester, state.flush), isTrue);
      expect(
        tester
            .widget<quill.QuillEditor>(editor)
            .controller
            .document
            .toPlainText(),
        'Сохранить мысль\n',
      );
      await tester.tap(find.byTooltip('Все заметки'));
      await waitForWorkspaceUI(
        tester,
        () => editor.evaluate().isEmpty,
        description: 'saved note returns to list above keyboard',
      );
      expect(workspace.notes.single.plainText, 'Сохранить мысль\n');
      expect(tester.takeException(), isNull);
    });
  }
}
