import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:planivro/app/planivro_theme.dart';
import 'package:planivro/features/notes/presentation/note_formatting_toolbar.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/settings/domain/theme_settings_store.dart';
import 'package:planivro/features/settings/presentation/settings_controller.dart';
import 'package:planivro/features/tasks/presentation/tasks_view.dart';

import 'support/task_modal_harness.dart';
import 'support/workspace_harness.dart';

class _ThemeStore implements ThemeSettingsStore {
  String? value;
  bool fail = false;
  @override
  Future<String?> read() async {
    if (fail) throw StateError('read');
    return value;
  }

  @override
  Future<void> write(String mode) async {
    if (fail) throw StateError('write');
    value = mode;
  }
}

void main() {
  testWidgets('dark editor toolbar has readable controls on a dark surface', (
    tester,
  ) async {
    final editor = quill.QuillController.basic();
    final focus = FocusNode();
    addTearDown(() {
      editor.dispose();
      focus.dispose();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: planivroTheme(dark: true),
        localizationsDelegates: const [
          quill.FlutterQuillLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en')],
        home: Scaffold(
          body: NoteFormattingToolbar(controller: editor, editorFocus: focus),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final toolbar = tester.widget<quill.QuillSimpleToolbar>(
      find.byType(quill.QuillSimpleToolbar),
    );
    final background = toolbar.config.color!;
    for (final color in [
      toolbar.config.buttonOptions.fontSize.style!.color!,
      toolbar
          .config
          .buttonOptions
          .selectHeaderStyleDropdownButton
          .textStyle!
          .color!,
      toolbar
          .config
          .buttonOptions
          .base
          .iconTheme!
          .iconButtonUnselectedData!
          .color!,
    ]) {
      final contrast =
          (color.computeLuminance() + .05) /
          (background.computeLuminance() + .05);
      expect(contrast, greaterThanOrEqualTo(4.5));
    }
    expect(tester.takeException(), isNull);
  });
  test(
    'theme survives reopen and storage failures retain the current setting',
    () async {
      final store = _ThemeStore();
      final first = SettingsController(store: store);
      await first.load();
      await first.setTheme(ThemeMode.dark);
      first.dispose();
      final reopened = SettingsController(store: store);
      await reopened.load();
      expect(reopened.mode, ThemeMode.dark);
      store.fail = true;
      await expectLater(reopened.setTheme(ThemeMode.light), throwsStateError);
      expect(reopened.mode, ThemeMode.dark);
      expect(reopened.saving, isFalse);
      reopened.dispose();
      final unreadable = SettingsController(store: store);
      await unreadable.load();
      expect(unreadable.mode, ThemeMode.system);
      expect(unreadable.notice, isNotNull);
      unreadable.dispose();
    },
  );

  testWidgets(
    'calendar icon opens calendar and column plus saves only on that day',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = (await tester.runAsync(
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await pumpWorkspaceOperation(tester, workspace.close);
      });
      await tester.pumpWidget(PlanivroApp(controller: workspace));
      await settleWorkspace(tester, workspace);
      await tester.tap(find.byKey(const ValueKey('open-week-calendar')));
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await tester.tap(find.text('Отмена').last);
      await tester.pumpAndSettle();
      final monday = weekStart(DateTime.now());
      await openTaskModal(
        tester,
        trigger: find.byKey(ValueKey('add-${dateKey(monday)}')),
      );
      expect(find.widgetWithText(ChoiceChip, 'На неделю'), findsNothing);
      expect(find.widgetWithText(ChoiceChip, 'Без срока'), findsNothing);
      await enterTaskModalTitle(tester, workspace, 'На выбранный день');
      await submitTaskModal(tester, workspace, 1);
      expect(workspace.tasks.single.plannedDate, monday);
      expect(workspace.tasks.single.schedule, TaskSchedule.day);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'settings change workspace theme and keep owner controls hidden for ordinary usage',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = (await tester.runAsync(
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      final settings = SettingsController(store: _ThemeStore());
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        settings.dispose();
        await pumpWorkspaceOperation(tester, workspace.close);
      });
      await tester.pumpWidget(
        PlanivroApp(controller: workspace, settings: settings),
      );
      await settleWorkspace(tester, workspace);
      expect(find.widgetWithText(ListTile, 'Управление'), findsNothing);
      await tester.tap(find.widgetWithText(ListTile, 'Настройки'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Тёмная'));
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.byType(TasksView))).brightness,
        Brightness.dark,
      );
      await tester.tap(find.byTooltip('Закрыть настройки'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Настройки'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Тёмная'))
            .selected,
        isTrue,
      );
      expect(find.text('Управление приложением'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
