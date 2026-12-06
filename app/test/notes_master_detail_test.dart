import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter_localizations/flutter_localizations.dart'
    as localization;
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/notes/domain/note_query.dart';
import 'package:planivro/features/notes/presentation/notes_list_pane.dart';
import 'package:planivro/features/notes/presentation/notes_view.dart';

import 'support/workspace_database.dart';
import 'support/workspace_harness.dart';

Widget notesHost(WorkspaceController workspace) {
  String? selected;
  return MaterialApp(
    locale: const Locale('ru'),
    supportedLocales: const [Locale('ru')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      localization.GlobalWidgetsLocalizations.delegate,
      cupertino.GlobalCupertinoLocalizations.delegate,
      quill.FlutterQuillLocalizations.delegate,
    ],
    home: Scaffold(
      body: StatefulBuilder(
        builder: (_, change) => AnimatedBuilder(
          animation: workspace,
          builder: (_, _) => NotesView(
            workspace: workspace,
            selectedId: selected,
            onSelected: (id) => change(() => selected = id),
            onCreate: () {},
          ),
        ),
      ),
    ),
  );
}

List<String?> visibleNoteTitles(WidgetTester tester) => tester
    .widgetList<ListTile>(
      find.descendant(
        of: find.byType(NotesListPane),
        matching: find.byType(ListTile),
      ),
    )
    .map((tile) => (tile.title! as Text).data)
    .toList();

void main() {
  for (final width in [1440.0, 390.0]) {
    testWidgets('notes browser search and filters remain usable at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 1000);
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
      await tester.runAsync(() async {
        await workspace.saveNote(
          PlanivroNote(
            title: 'Референсы',
            deltaJson: '[{"insert":"Мягкий свет и спокойная композиция\\n"}]',
          ),
        );
        await workspace.saveNote(
          PlanivroNote(
            title: 'План поездки',
            deltaJson: '[{"insert":"Горы, тропы и остановки по дороге\\n"}]',
          ),
        );
        await workspace.saveNote(PlanivroNote(title: 'Пустая заметка'));
      });
      final pendingBefore = await tester.runAsync(
        () => databaseOf(workspace).pendingCount('local'),
      );
      await tester.pumpWidget(notesHost(workspace));
      await settleWorkspace(tester, workspace);
      expect(visibleNoteTitles(tester), hasLength(3));
      expect(
        find.byType(quill.QuillEditor),
        width >= 760 ? findsOneWidget : findsNothing,
      );
      expect(workspace.notes, hasLength(3));
      expect(
        await tester.runAsync(
          () => databaseOf(workspace).pendingCount('local'),
        ),
        pendingBefore,
        reason: 'Selecting an existing note is not a content mutation.',
      );
      final search = find.byKey(const ValueKey('notes-list-search'));
      await tester.enterText(search, 'Горы');
      await tester.pumpAndSettle();
      expect(visibleNoteTitles(tester), ['План поездки']);
      await tester.enterText(search, 'Нет такого текста');
      await tester.pumpAndSettle();
      expect(visibleNoteTitles(tester), isEmpty);
      expect(find.text('Нет совпадений'), findsOneWidget);
      await tester.tap(find.byTooltip('Очистить поиск заметок'));
      await tester.pumpAndSettle();
      expect(visibleNoteTitles(tester), hasLength(3));
      await tester.tap(find.byTooltip('Фильтр заметок'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<NoteContentFilter>, 'Пустые'),
      );
      await tester.pumpAndSettle();
      expect(visibleNoteTitles(tester), ['Пустая заметка']);
      await tester.tap(find.text('Сбросить'));
      await tester.pumpAndSettle();
      expect(visibleNoteTitles(tester), hasLength(3));
      if (width < 760) {
        await tester.enterText(search, 'поездки');
        await tester.pumpAndSettle();
        await tester.tap(find.text('План поездки'));
        await settleWorkspace(tester, workspace);
        expect(find.byType(quill.QuillEditor), findsOneWidget);
        expect(search, findsNothing);
        await tester.tap(find.byTooltip('Все заметки'));
        await settleWorkspace(tester, workspace);
        expect(visibleNoteTitles(tester), ['План поездки']);
        expect(tester.widget<TextField>(search).controller!.text, 'поездки');
      }
      expect(tester.takeException(), isNull);
    });
  }
}
