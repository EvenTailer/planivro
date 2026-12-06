import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter_localizations/flutter_localizations.dart'
    as localization;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/notes/presentation/notes_view.dart';
import 'package:planivro/features/tasks/presentation/task_card.dart';
import 'package:planivro/features/tasks/presentation/tasks_view.dart';
import 'package:planivro/features/tasks/domain/task_query.dart';
import 'package:planivro/features/notes/domain/note_query.dart';

import 'support/workspace_harness.dart';

Widget queryHost(Widget child) => MaterialApp(
  locale: const Locale('ru'),
  supportedLocales: const [Locale('ru')],
  localizationsDelegates: const [
    GlobalMaterialLocalizations.delegate,
    localization.GlobalWidgetsLocalizations.delegate,
    cupertino.GlobalCupertinoLocalizations.delegate,
  ],
  home: Scaffold(body: child),
);

void main() {
  testWidgets(
    'task filter and sort controls change actual visible tasks independently of search',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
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
        await workspace.saveTask(
          PlanivroTask(title: 'Alpha', priority: TaskPriority.low),
        );
        await workspace.saveTask(
          PlanivroTask(title: 'Beta', priority: TaskPriority.high),
        );
        await workspace.saveTask(
          PlanivroTask(
            title: 'Gamma',
            priority: TaskPriority.high,
            completed: true,
          ),
        );
      });
      var search = '';
      late StateSetter update;
      await tester.pumpWidget(
        queryHost(
          StatefulBuilder(
            builder: (_, change) {
              update = change;
              return TasksView(
                workspace: workspace,
                mode: TasksViewMode.all,
                search: search,
              );
            },
          ),
        ),
      );
      List<String> titles() => tester
          .widgetList<TaskCard>(find.byType(TaskCard))
          .map((card) => card.occurrence.task.title)
          .toList();
      expect(titles(), ['Alpha', 'Beta', 'Gamma']);
      await tester.tap(find.byTooltip('Сортировка задач'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<TaskSort>, 'По приоритету'),
      );
      await tester.pumpAndSettle();
      expect(titles(), ['Beta', 'Gamma', 'Alpha']);
      await tester.tap(find.byKey(const ValueKey('task-filters')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).at(0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Выполненные').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Высокий').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Применить'));
      await tester.pumpAndSettle();
      expect(titles(), ['Gamma']);
      update(() => search = 'Beta');
      await tester.pumpAndSettle();
      expect(titles(), isEmpty);
      await tester.tap(find.text('Сбросить'));
      await tester.pumpAndSettle();
      expect(titles(), ['Beta']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'notes sort and content filters operate on saved notes and combine with search',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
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
          PlanivroNote(title: 'Alpha', deltaJson: '[{"insert":"Сценарий\\n"}]'),
        );
        await workspace.saveNote(PlanivroNote(title: 'Zebra'));
      });
      var search = '';
      late StateSetter update;
      await tester.pumpWidget(
        queryHost(
          StatefulBuilder(
            builder: (_, change) {
              update = change;
              return NotesView(
                workspace: workspace,
                search: search,
                onSelected: (_) {},
                onCreate: () {},
              );
            },
          ),
        ),
      );
      List<String?> titles() => tester
          .widgetList<ListTile>(find.byType(ListTile))
          .map((tile) => (tile.title! as Text).data)
          .toList();
      expect(titles(), ['Zebra', 'Alpha']);
      await tester.tap(find.byTooltip('Сортировка заметок'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<NoteSort>, 'По названию'),
      );
      await tester.pumpAndSettle();
      expect(titles(), ['Alpha', 'Zebra']);
      await tester.tap(find.byTooltip('Фильтр заметок'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(
          CheckedPopupMenuItem<NoteContentFilter>,
          'С текстом',
        ),
      );
      await tester.pumpAndSettle();
      expect(titles(), ['Alpha']);
      update(() => search = 'Zebra');
      await tester.pumpAndSettle();
      expect(titles(), isEmpty);
      expect(find.text('Нет совпадений'), findsOneWidget);
      await tester.tap(find.text('Сбросить'));
      await tester.pumpAndSettle();
      expect(titles(), ['Zebra']);
      expect(tester.takeException(), isNull);
    },
  );
}
