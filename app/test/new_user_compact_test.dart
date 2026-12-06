import 'support/workspace_database.dart';
import 'support/workspace_harness.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';

void describeScreen(WidgetTester tester, String stage) {
  final labels = <String>[];
  for (final element in find.byType(Text).evaluate()) {
    final text = element.widget as Text;
    final value = text.data ?? text.textSpan?.toPlainText() ?? '';
    final render = element.renderObject;
    if (render is RenderBox && render.hasSize) {
      final offset = render.localToGlobal(Offset.zero);
      labels.add('$value @ ${offset.dx.round()},${offset.dy.round()}');
    }
  }
  final tips = tester
      .widgetList<Tooltip>(find.byType(Tooltip))
      .map((e) => e.message)
      .toList();
  debugPrint('SCREEN $stage: $labels TOOLTIP: $tips');
}

void main() {
  for (final size in [const Size(390, 844), const Size(1024, 768)]) {
    testWidgets('new user compact ${size.width.toInt()}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final workspace = (await tester.runAsync(
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await pumpWorkspaceOperation(tester, workspace.close);
      });
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await settleWorkspace(tester, workspace);
      describeScreen(tester, 'initial');
      await tester.tap(
        find.byTooltip('Добавить задачу из строки').hitTestable(),
      );
      await settleWorkspace(tester, workspace);
      describeScreen(tester, 'empty submit');
      final field = find.byKey(const ValueKey('quick-task-title'));
      await tester.enterText(field, 'Записаться на плавание');
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await settleWorkspace(tester, workspace);
      describeScreen(tester, 'keyboard');
      expect(
        find.byTooltip('Добавить задачу из строки').hitTestable(),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Выбрать дату задачи').hitTestable());
      await settleWorkspace(tester, workspace);
      describeScreen(tester, 'date options');
      await tester.tap(find.text('Сегодня').hitTestable().last);
      await settleWorkspace(tester, workspace);
      expect(find.text('Время').hitTestable(), findsOneWidget);
      expect(find.text('Повтор').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Повтор').hitTestable());
      await settleWorkspace(tester, workspace);
      describeScreen(tester, 'repeat options');
      await tester.tap(find.text('Не повторять').hitTestable());
      await settleWorkspace(tester, workspace);
      describeScreen(tester, 'repeat frequency');
      await tester.tap(find.text('По дням недели').hitTestable());
      await settleWorkspace(tester, workspace);
      describeScreen(tester, 'weekdays');
      await tester.tap(find.text('Пн').hitTestable());
      await tester.tap(find.text('Ср').hitTestable());
      await settleWorkspace(tester, workspace);
      expect(find.textContaining('Повторять до').hitTestable(), findsOneWidget);
      await tester.tap(find.textContaining('Повторять до').hitTestable());
      await settleWorkspace(tester, workspace);
      describeScreen(tester, 'end date');
      await tester.tap(find.text('ОК').hitTestable());
      await settleWorkspace(tester, workspace);
      await tester.tap(find.text('Применить').hitTestable());
      await settleWorkspace(tester, workspace);
      await tester.tap(find.text('Время').hitTestable());
      await settleWorkspace(tester, workspace);
      describeScreen(tester, 'time');
      await tester.tap(find.text('ОК').hitTestable());
      await settleWorkspace(tester, workspace);
      tester.view.resetViewInsets();
      await settleWorkspace(tester, workspace);
      await tester.tap(
        find.byTooltip('Добавить задачу из строки').hitTestable(),
      );
      await settleWorkspace(tester, workspace);
      debugPrint(
        'SAVED ${size.width}: ${workspace.tasks.map((e) => e.title).toList()}',
      );
      expect(workspace.tasks, hasLength(1));
      await tester.ensureVisible(find.byTooltip('Следующая неделя'));
      await settleWorkspace(tester, workspace);
      await tester.tap(find.byTooltip('Следующая неделя').hitTestable());
      await settleWorkspace(tester, workspace);
      describeScreen(tester, 'future week');
      await tester.ensureVisible(find.byTooltip('Предыдущая неделя'));
      await settleWorkspace(tester, workspace);
      await tester.tap(find.byTooltip('Предыдущая неделя').hitTestable());
      await settleWorkspace(tester, workspace);
      final search = find.widgetWithText(TextField, 'Найти задачу');
      await tester.enterText(search, 'плавание');
      await settleWorkspace(tester, workspace);
      describeScreen(tester, 'searched');
      await tester.tap(find.byTooltip('Очистить поиск').hitTestable());
      await settleWorkspace(tester, workspace);
      await tester.enterText(field, 'Не потерять ввод');
      await pumpWorkspaceOperation(
        tester,
        () => databaseOf(workspace).customStatement(
          "CREATE TEMP TRIGGER fail_compact BEFORE INSERT ON outbox BEGIN SELECT RAISE(ABORT, 'compact-write-error'); END",
        ),
      );
      await tester.tap(
        find.byTooltip('Добавить задачу из строки').hitTestable(),
      );
      await settleWorkspace(tester, workspace);
      expect(workspace.tasks, hasLength(1));
      expect(
        tester.widget<TextField>(field).controller!.text,
        'Не потерять ввод',
      );
      expect(
        find.textContaining('Не удалось добавить задачу.'),
        findsOneWidget,
      );
      expect(find.textContaining('compact-write-error'), findsNothing);
      await pumpWorkspaceOperation(
        tester,
        () =>
            databaseOf(workspace).customStatement('DROP TRIGGER fail_compact'),
      );
      await tester.tap(
        find.byTooltip('Добавить задачу из строки').hitTestable(),
      );
      await settleWorkspace(tester, workspace);
      expect(workspace.tasks, hasLength(2));
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
