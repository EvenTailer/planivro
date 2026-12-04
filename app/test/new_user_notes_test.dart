import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/core/database/workspace_controller.dart';
import 'package:planivro/features/notes/presentation/notes_view.dart';

import 'support/workspace_harness.dart';

void main() {
  testWidgets('new user discovers and edits a saved note', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final workspace = (await tester.runAsync(
      () => WorkspaceController.withDatabase(PlanivroDatabase.memory()),
    ))!;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpWorkspaceOperation(tester, workspace.close);
    });
    await tester.pumpWidget(PlanivroApp(controller: workspace));
    await tester.pumpAndSettle();
    void inventory(String phase) {
      // Visible widget labels are discovery evidence; no production source used.
      debugPrint(
        '$phase TEXT: ${tester.widgetList<Text>(find.byType(Text)).map((w) => w.data).toList()}',
      );
      debugPrint(
        '$phase TOOLTIP: ${tester.widgetList<Tooltip>(find.byType(Tooltip)).map((w) => w.message).toList()}',
      );
      debugPrint(
        '$phase FIELDS: ${tester.widgetList<TextField>(find.byType(TextField)).map((w) => w.decoration?.hintText).toList()}',
      );
    }

    inventory('START');
    await tester.tap(find.widgetWithText(ListTile, 'Заметки'));
    await waitForWorkspaceUI(
      tester,
      () => find.byType(NotesView).evaluate().isNotEmpty,
      description: 'notes section',
    );
    await settleWorkspace(tester, workspace);
    inventory('NOTES');
    await tester.tap(find.widgetWithText(OutlinedButton, 'Добавить заметку'));
    await waitForWorkspaceUI(
      tester,
      () =>
          workspace.notes.length == 1 &&
          find.byType(quill.QuillEditor).evaluate().isNotEmpty,
      description: 'first saved note editor',
    );
    await settleWorkspace(tester, workspace);
    final firstNoteId = workspace.notes.single.id;
    inventory('CREATED');
    // First discovery friction: icon-only formatting has no Tooltip labels in
    // the widget inventory. Inspect rendered semantics before implementation.
    debugPrint(
      'ICONS: ${tester.widgetList<Icon>(find.byType(Icon)).map((w) => '${w.icon?.codePoint}:${w.semanticLabel}').toList()}',
    );
    await tester.enterText(
      find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == 'Без названия',
      ),
      'План поездки',
    );
    Future<void> flush() async {
      final state = tester.state<NotesViewState>(find.byType(NotesView));
      expect(await pumpWorkspaceOperation(tester, state.flush), isTrue);
      await tester.pump();
    }

    await flush();
    final editorFinder = find.byType(quill.QuillEditor);
    await tester.tapAt(tester.getTopLeft(editorFinder) + const Offset(30, 30));
    await tester.pump();
    for (final value in ['П', 'По', 'Пое', 'Поез', 'Поезд', 'Поездка']) {
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: '$value\n',
          selection: TextSelection.collapsed(offset: value.length),
        ),
      );
      await tester.pump();
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 650));
      });
      await flush();
      expect(
        tester.widget<quill.QuillEditor>(editorFinder).focusNode.hasFocus,
        isTrue,
      );
      expect(workspace.notes.single.plainText, '$value\n');
    }
    for (final expected in ['Поездк\n', 'Поезд\n', 'Поез\n']) {
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(
        tester
            .widget<quill.QuillEditor>(editorFinder)
            .controller
            .document
            .toPlainText(),
        expected,
      );
    }
    await flush();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'Поез\n',
        selection: TextSelection(baseOffset: 0, extentOffset: 4),
      ),
    );
    await tester.pump();
    await tester.tap(find.byIcon(Icons.format_bold));
    await tester.pump();
    await flush();
    expect(
      tester
          .widget<quill.QuillEditor>(editorFinder)
          .controller
          .document
          .toDelta()
          .toJson()
          .first['attributes'],
      containsPair('bold', true),
    );
    await tester.tap(find.text('Размер шрифта'));
    await tester.pump();
    inventory('SIZE MENU');
    final size = find.text('20');
    expect(size, findsOneWidget);
    {
      await tester.tap(size.last);
      await tester.pump();
      debugPrint(
        'AFTER SIZE: ${tester.widget<quill.QuillEditor>(editorFinder).controller.document.toDelta().toJson()}',
      );
    }
    await flush();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Добавить заметку'));
    await waitForWorkspaceUI(
      tester,
      () =>
          workspace.notes.length == 2 &&
          find.byType(NotesView).evaluate().isNotEmpty &&
          tester.widget<NotesView>(find.byType(NotesView)).selectedId !=
              firstNoteId &&
          find.byType(quill.QuillEditor).evaluate().isNotEmpty,
      description: 'second note selected after creation',
    );
    await settleWorkspace(tester, workspace);
    expect(workspace.notes.length, 2);
    await tester.tap(find.widgetWithText(ListTile, 'План поездки'));
    await waitForWorkspaceUI(
      tester,
      () =>
          find.byType(NotesView).evaluate().isNotEmpty &&
          tester.widget<NotesView>(find.byType(NotesView)).selectedId ==
              firstNoteId,
      description: 'first note reselected',
    );
    await settleWorkspace(tester, workspace);
    expect(
      tester
          .widget<quill.QuillEditor>(editorFinder)
          .controller
          .document
          .toPlainText(),
      'Поез\n',
    );
    await tester.tap(find.widgetWithText(ListTile, 'Все задачи'));
    await waitForWorkspaceUI(
      tester,
      () => find.byType(NotesView).evaluate().isEmpty,
      description: 'task section after leaving notes',
    );
    await settleWorkspace(tester, workspace);
    await tester.tap(find.widgetWithText(ListTile, 'Заметки'));
    await waitForWorkspaceUI(
      tester,
      () => find.byType(NotesView).evaluate().isNotEmpty,
      description: 'notes section reopened',
    );
    await settleWorkspace(tester, workspace);
    await tester.tap(find.widgetWithText(ListTile, 'План поездки'));
    await waitForWorkspaceUI(
      tester,
      () =>
          find.byType(NotesView).evaluate().isNotEmpty &&
          tester.widget<NotesView>(find.byType(NotesView)).selectedId ==
              firstNoteId &&
          find.byType(quill.QuillEditor).evaluate().isNotEmpty,
      description: 'original note restored after section navigation',
    );
    await settleWorkspace(tester, workspace);
    expect(
      tester
          .widget<quill.QuillEditor>(editorFinder)
          .controller
          .document
          .toPlainText(),
      'Поез\n',
    );
    expect(
      tester
          .widget<quill.QuillEditor>(editorFinder)
          .controller
          .document
          .toDelta()
          .toJson()
          .first['attributes'],
      containsPair('size', 20.0),
    );
    expect(
      tester
          .widget<quill.QuillEditor>(editorFinder)
          .controller
          .document
          .toDelta()
          .toJson()
          .first['attributes'],
      containsPair('bold', true),
    );
    debugPrint('REOPENED size20 and bold preserved');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
