import 'support/workspace_database.dart';

import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    as localization;
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/features/notes/presentation/notes_view.dart';

void main() {
  testWidgets(
    'typing and backspace keep focus and caret through autosave rebuilds',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = (await tester.runAsync(
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(workspace.close);
      final note = PlanivroNote(title: 'Проверка ввода');
      await tester.runAsync(() => workspace.saveNote(note));
      final key = GlobalKey<NotesViewState>();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            localization.GlobalWidgetsLocalizations.delegate,
            cupertino.GlobalCupertinoLocalizations.delegate,
            quill.FlutterQuillLocalizations.delegate,
          ],
          home: Scaffold(
            body: AnimatedBuilder(
              animation: workspace,
              builder: (_, _) => NotesView(
                key: key,
                workspace: workspace,
                selectedId: note.id,
                onSelected: (_) {},
                onCreate: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final editorFinder = find.byType(quill.QuillEditor);
      final original = tester.widget<quill.QuillEditor>(editorFinder);
      await tester.tapAt(
        tester.getTopLeft(editorFinder) + const Offset(30, 30),
      );
      await tester.pump();
      expect(original.focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      for (final text in ['П', 'Пр', 'При', 'Прив', 'Привет']) {
        await tester.runAsync(() async {
          tester.testTextInput.updateEditingValue(
            TextEditingValue(
              text: '$text\n',
              selection: TextSelection.collapsed(offset: text.length),
            ),
          );
        });
        await tester.pump();
        // Wait beyond debounce and wait for actual SQLite work on every character.
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 650));
          await key.currentState!.flush();
        });
        await tester.pump();
        final rebuilt = tester.widget<quill.QuillEditor>(editorFinder);
        expect(rebuilt.focusNode, same(original.focusNode));
        expect(rebuilt.scrollController, same(original.scrollController));
        expect(rebuilt.focusNode.hasFocus, isTrue);
        expect(tester.testTextInput.hasAnyClients, isTrue);
        expect(rebuilt.controller.selection.baseOffset, text.length);
        expect(workspace.notes.single.plainText, '$text\n');
      }
      // Hardware key events exercise deletion through the focused editor actions.
      for (final expected in ['Приве\n', 'Прив\n', 'При\n']) {
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pump();
        expect(original.focusNode.hasFocus, isTrue);
        expect(original.controller.document.toPlainText(), expected);
      }
      await tester.runAsync(() => key.currentState!.flush());
      await tester.pump();
      expect(workspace.notes.single.plainText, 'При\n');
      expect(
        await tester.runAsync(
          () => databaseOf(workspace).pendingCount('local'),
        ),
        1,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
