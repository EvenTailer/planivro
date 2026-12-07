import 'support/creation_menu_harness.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/features/notes/presentation/notes_view.dart';

import 'support/workspace_harness.dart';

void main() {
  testWidgets(
    'creating a list exposes named rename and delete actions on a tablet',
    (tester) async {
      final originalErrorHandler = FlutterError.onError!;
      FlutterError.onError = (details) {
        debugPrint(details.toString());
        originalErrorHandler(details);
      };
      addTearDown(() => FlutterError.onError = originalErrorHandler);
      tester.view.physicalSize = const Size(390, 844);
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
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('toggle-sidebar')));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Создать список').hitTestable(), findsOneWidget);
      await tester.tap(find.byTooltip('Создать список'));
      await tester.pumpAndSettle();
      final name = find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'Название списка',
      );
      await tester.enterText(name, 'Семья');
      await tester.tap(find.widgetWithText(FilledButton, 'Сохранить'));
      await tester.pumpAndSettle();
      await flushWorkspace(tester, workspace);
      await tester.pumpAndSettle();
      expect(find.text('Переименовать список').hitTestable(), findsOneWidget);
      expect(find.text('Удалить список').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'named formatting actions preserve selection and persist bold on a small note screen',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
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
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await tester.pumpAndSettle();
      await createNoteFromMenu(tester);
      await settleWorkspace(tester, workspace);
      await waitForWorkspaceUI(
        tester,
        () => find.byType(quill.QuillEditor).evaluate().isNotEmpty,
        description: 'created note editor',
      );
      await tester.pumpAndSettle();
      final editor = find.byType(quill.QuillEditor);
      await tester.tapAt(tester.getTopLeft(editor) + const Offset(30, 30));
      await tester.pump();
      expect(tester.testTextInput.hasAnyClients, isTrue);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'Слово\n',
          selection: TextSelection(baseOffset: 0, extentOffset: 5),
        ),
      );
      await tester.pump();
      expect(find.byTooltip('Жирный').hitTestable(), findsOneWidget);
      await tester.tap(find.byTooltip('Жирный'));
      await tester.pump();
      final state = tester.state<NotesViewState>(find.byType(NotesView));
      expect(await pumpWorkspaceOperation(tester, state.flush), isTrue);
      expect(workspace.notes.single.deltaJson, contains('"bold":true'));
      expect(find.byTooltip('Курсив').hitTestable(), findsOneWidget);
      expect(find.byTooltip('Подчеркнуть').hitTestable(), findsOneWidget);
      expect(find.text('Название заметки'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
