import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/notes/presentation/notes_view.dart';

import 'support/workspace_harness.dart';

void main() {
  testWidgets(
    'actual note toolbar applies color, size and heading, undoes and persists formatting',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 1000);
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
      final note = PlanivroNote(
        title: 'Проверка инструментов',
        deltaJson: '[{"insert":"Проверка текста\\n"}]',
      );
      await tester.runAsync(() => workspace.saveNote(note));
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await tester.tap(find.widgetWithText(ListTile, 'Заметки'));
      await settleWorkspace(tester, workspace);
      final editor = tester
          .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
          .controller;
      editor.updateSelection(
        const TextSelection(baseOffset: 0, extentOffset: 8),
        quill.ChangeSource.local,
      );
      await tester.pump();
      await tester.tap(find.byTooltip('Жирный'));
      await tester.pumpAndSettle();
      expect(editor.getSelectionStyle().attributes['bold']?.value, isTrue);
      await tester.tap(find.byTooltip('Цвет текста'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('note-color-C43C46')));
      await tester.tap(find.text('Применить'));
      await tester.pumpAndSettle();
      expect(editor.getSelectionStyle().attributes['color']?.value, '#c43c46');
      await tester.tap(find.byType(quill.QuillToolbarFontSizeButton));
      await tester.pumpAndSettle();
      expect(find.text('22').hitTestable(), findsOneWidget);
      await tester.tap(find.text('22').hitTestable());
      await tester.pumpAndSettle();
      expect('${editor.getSelectionStyle().attributes['size']?.value}', '22.0');
      await tester.tap(
        find.byType(quill.QuillToolbarSelectHeaderStyleDropdownButton),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Заголовок 2').hitTestable());
      await tester.pumpAndSettle();
      expect(editor.getSelectionStyle().attributes['header']?.value, 2);
      final snapshot = jsonEncode(editor.document.toDelta().toJson());
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is quill.QuillToolbarHistoryButton && w.isUndo,
        ),
      );
      await tester.pumpAndSettle();
      expect(jsonEncode(editor.document.toDelta().toJson()), isNot(snapshot));
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is quill.QuillToolbarHistoryButton && !w.isUndo,
        ),
      );
      await tester.pumpAndSettle();
      expect(jsonEncode(editor.document.toDelta().toJson()), snapshot);
      final state = tester.state<NotesViewState>(find.byType(NotesView));
      expect(await pumpWorkspaceOperation(tester, state.flush), isTrue);
      expect(workspace.notes.single.deltaJson, snapshot);
      await tester.tap(find.widgetWithText(ListTile, 'Сегодня'));
      await settleWorkspace(tester, workspace);
      await tester.tap(find.widgetWithText(ListTile, 'Заметки'));
      await settleWorkspace(tester, workspace);
      expect(
        jsonEncode(
          tester
              .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
              .controller
              .document
              .toDelta()
              .toJson(),
        ),
        snapshot,
      );
      final restored = tester
          .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
          .controller;
      restored.updateSelection(
        const TextSelection(baseOffset: 0, extentOffset: 8),
        quill.ChangeSource.local,
      );
      await tester.pump();
      for (final label in ['Курсив', 'Подчеркнуть']) {
        await tester.tap(find.byTooltip(label));
        await tester.pumpAndSettle();
      }
      expect(restored.getSelectionStyle().attributes['italic']?.value, isTrue);
      expect(
        restored.getSelectionStyle().attributes['underline']?.value,
        isTrue,
      );
      for (final attribute in <quill.Attribute<dynamic>>[
        quill.Attribute.strikeThrough,
        quill.Attribute.subscript,
        quill.Attribute.superscript,
        quill.Attribute.ol,
        quill.Attribute.ul,
        quill.Attribute.blockQuote,
      ]) {
        final control = find.byWidgetPredicate(
          (w) =>
              w is quill.QuillToolbarToggleStyleButton &&
              w.attribute == attribute,
        );
        await tester.ensureVisible(control);
        await tester.tap(control);
        await tester.pumpAndSettle();
        expect(
          restored.getSelectionStyle().attributes[attribute.key]?.value,
          attribute.value,
        );
      }
      final clear = find.byType(quill.QuillToolbarClearFormatButton);
      await tester.ensureVisible(clear);
      await tester.tap(clear);
      await tester.pumpAndSettle();
      expect(restored.getSelectionStyle().attributes['bold'], isNull);
      expect(restored.getSelectionStyle().attributes['italic'], isNull);
      expect(restored.document.toPlainText(), 'Проверка текста\n');
      expect(
        await pumpWorkspaceOperation(
          tester,
          tester.state<NotesViewState>(find.byType(NotesView)).flush,
        ),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
