import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/core/database/workspace_controller.dart';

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
        () => WorkspaceController.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() => tester.runAsync(workspace.close));
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await tester.pumpAndSettle();
      describeScreen(tester, 'initial');
      await tester.tap(
        find.byTooltip('Добавить задачу из строки').hitTestable(),
      );
      await tester.pumpAndSettle();
      describeScreen(tester, 'empty submit');
      final field = find.byKey(const ValueKey('quick-task-title'));
      await tester.enterText(field, 'Записаться на плавание');
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      describeScreen(tester, 'keyboard');
      expect(
        find.byTooltip('Добавить задачу из строки').hitTestable(),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Выбрать дату задачи').hitTestable());
      await tester.pumpAndSettle();
      describeScreen(tester, 'date options');
      await tester.tap(find.text('Сегодня').hitTestable().last);
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const ValueKey('quick-task-composer')),
        const Offset(-620, 0),
      );
      await tester.pumpAndSettle();
      describeScreen(tester, 'scrolled options');
      await tester.tap(find.text('Повтор').hitTestable());
      await tester.pumpAndSettle();
      describeScreen(tester, 'repeat options');
      await tester.tap(find.text('Не повторять').hitTestable());
      await tester.pumpAndSettle();
      describeScreen(tester, 'repeat frequency');
      await tester.tap(find.text('По дням недели').hitTestable());
      await tester.pumpAndSettle();
      describeScreen(tester, 'weekdays');
      await tester.tap(find.text('Пн').hitTestable());
      await tester.tap(find.text('Ср').hitTestable());
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.textContaining('Повторять до'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Повторять до').hitTestable());
      await tester.pumpAndSettle();
      describeScreen(tester, 'end date');
      await tester.tap(find.text('ОК').hitTestable());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Применить').hitTestable());
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const ValueKey('quick-task-composer')),
        const Offset(350, 0),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Время').hitTestable());
      await tester.pumpAndSettle();
      describeScreen(tester, 'time');
      await tester.tap(find.text('ОК').hitTestable());
      await tester.pumpAndSettle();
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(
          find.byTooltip('Добавить задачу из строки').hitTestable(),
        );
        await workspace.refresh();
      });
      await tester.pumpAndSettle();
      debugPrint(
        'SAVED ${size.width}: ${workspace.tasks.map((e) => e.title).toList()}',
      );
      expect(workspace.tasks, hasLength(1));
      await tester.tap(find.byTooltip('Следующая неделя').hitTestable());
      await tester.pumpAndSettle();
      describeScreen(tester, 'future week');
      await tester.tap(find.byTooltip('Предыдущая неделя').hitTestable());
      await tester.pumpAndSettle();
      final search = find.widgetWithText(TextField, 'Найти задачу');
      await tester.enterText(search, 'плавание');
      await tester.pumpAndSettle();
      describeScreen(tester, 'searched');
      await tester.tap(find.byTooltip('Очистить поиск').hitTestable());
      await tester.pumpAndSettle();
      await tester.enterText(field, 'Не потерять ввод');
      await tester.runAsync(
        () => workspace.database.customStatement(
          "CREATE TEMP TRIGGER fail_compact BEFORE INSERT ON outbox BEGIN SELECT RAISE(ABORT, 'compact-write-error'); END",
        ),
      );
      await tester.runAsync(() async {
        await tester.tap(
          find.byTooltip('Добавить задачу из строки').hitTestable(),
        );
        await workspace.refresh();
      });
      await tester.pumpAndSettle();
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
      await tester.runAsync(() async {
        await workspace.database.customStatement('DROP TRIGGER fail_compact');
        await tester.tap(
          find.byTooltip('Добавить задачу из строки').hitTestable(),
        );
        await workspace.refresh();
      });
      await tester.pumpAndSettle();
      expect(workspace.tasks, hasLength(2));
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
