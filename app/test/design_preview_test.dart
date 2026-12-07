import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:planivro/features/settings/presentation/settings_controller.dart';

import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/auth/presentation/account_dialog.dart';
import 'package:planivro/features/auth/presentation/workspace_access_gate.dart';

import 'support/workspace_harness.dart';
import 'support/auth_fakes.dart';
import 'support/creation_menu_harness.dart';
import 'support/board_navigation_harness.dart';

import 'package:planivro/shared/ui/appearance_catalog.dart';
import 'package:planivro/features/tasks/domain/task_query.dart';

void main() {
  final output = Platform.environment['PLANIVRO_RENDER_DIR'];
  testWidgets(
    'renders the real planning interface and modal at desktop and compact widths',
    (tester) async {
      final previousShadowSetting = debugDisableShadows;
      debugDisableShadows = false;
      addTearDown(() => debugDisableShadows = previousShadowSetting);
      await tester.runAsync(() async {
        for (final family in ['Segoe UI', 'Roboto', 'Ahem']) {
          final fonts = FontLoader(family);
          for (final path in [
            'C:/Windows/Fonts/segoeui.ttf',
            'C:/Windows/Fonts/seguisb.ttf',
          ]) {
            fonts.addFont(
              Future.value(
                ByteData.sublistView(await File(path).readAsBytes()),
              ),
            );
          }
          await fonts.load();
        }
        final manrope = FontLoader('Manrope')
          ..addFont(
            Future.value(
              ByteData.sublistView(
                await File('assets/fonts/Manrope.ttf').readAsBytes(),
              ),
            ),
          );
        await manrope.load();
        final icons = FontLoader('MaterialIcons')
          ..addFont(
            Future.value(
              ByteData.sublistView(
                await File(
                  'D:/program/progrmming/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
                ).readAsBytes(),
              ),
            ),
          );
        await icons.load();
      });
      final workspace = (await tester.runAsync(
        () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
      ))!;
      final settings = SettingsController();
      final account = authController(
        FakeAuthTransport((_) => authLoginResponse()),
        FakeAccountVault(),
      );
      await tester.runAsync(account.initialize);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(workspace.close);
        account.dispose();
        settings.dispose();
        debugDefaultTargetPlatformOverride = null;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.resetViewInsets();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });
      await tester.runAsync(() async {
        await workspace.saveList(name: 'Видео и творчество', color: 0xFF26745E);
        final list = workspace.lists.single;
        await workspace.saveList(name: 'Для себя', color: 0xFF589779);
        await workspace.saveList(name: 'Рабочие проекты', color: 0xFF9A7BBF);
        final monday = weekStart(DateTime.now());
        await workspace.saveTask(
          PlanivroTask(
            title: 'Согласовать обложку',
            listId: list.id,
            schedule: TaskSchedule.day,
            plannedDate: dateOnly(DateTime.now()),
            completed: true,
          ),
        );
        await workspace.saveTask(
          PlanivroTask(
            title: 'Допилить структуру сценария',
            listId: list.id,
            schedule: TaskSchedule.week,
            plannedDate: monday,
            priority: TaskPriority.medium,
          ),
        );
        await workspace.saveTask(
          PlanivroTask(
            title: 'Написать первые 30 секунд',
            listId: list.id,
            schedule: TaskSchedule.day,
            plannedDate: dateOnly(DateTime.now()),
            priority: TaskPriority.high,
            subtasks: [
              TaskSubtask(title: 'Найти живой пример'),
              TaskSubtask(title: 'Написать первый абзац'),
            ],
          ),
        );
        await workspace.saveTask(
          PlanivroTask(
            title: 'Прогулка без телефона',
            listId: workspace.lists[1].id,
            schedule: TaskSchedule.day,
            plannedDate: addCalendarDays(monday, 1),
            priority: TaskPriority.low,
          ),
        );
        await workspace.saveTask(
          PlanivroTask(
            title: 'Обсудить концепцию с заказчиком',
            listId: workspace.lists[2].id,
            schedule: TaskSchedule.day,
            plannedDate: addCalendarDays(monday, 2),
            scheduledTime: '18:30',
          ),
        );
        for (final offset in [5]) {
          await workspace.saveTask(
            PlanivroTask(
              title: offset == 5 ? 'Маленькое путешествие' : 'Время для себя',
              priority: TaskPriority.low,
              listId: workspace.lists[1].id,
              schedule: TaskSchedule.day,
              plannedDate: addCalendarDays(monday, offset),
            ),
          );
        }
      });
      tester.view.devicePixelRatio = 1;
      await tester.runAsync(
        () => workspace.saveTask(
          PlanivroTask(
            title: 'Сверить план на выходные',
            priority: TaskPriority.medium,
            schedule: TaskSchedule.day,
            plannedDate: addCalendarDays(weekStart(DateTime.now()), 4),
          ),
        ),
      );
      final boundaryKey = GlobalKey();
      Future<void> capture(String name, {bool advance = true}) async {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        if (advance) await tester.pump(const Duration(milliseconds: 200));
        final boundary =
            boundaryKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          final directory = Directory(output!);
          await directory.create(recursive: true);
          await File('${directory.path}/$name.png')
              .writeAsBytes(data!.buffer.asUint8List());
          image.dispose();
        });
        expect(tester.takeException(), isNull);
      }

      for (final size in [
        const Size(1440, 900),
        const Size(900, 1100),
        const Size(390, 844),
      ]) {
        debugDefaultTargetPlatformOverride = size.width >= 650
            ? TargetPlatform.windows
            : TargetPlatform.android;
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundaryKey,
            child: PlanivroApp(
              controller: workspace,
              settings: settings,
              accountLabel: 'Войти в аккаунт',
              onProfile: (context, flush) => showAccountDialog(
                context,
                account,
                beforeIdentityChange: flush,
              ),
            ),
          ),
        );
        await settleWorkspace(tester, workspace);
        await capture('planning-today-${size.width.toInt()}');
        await showBoardStart(tester);
        await capture('planning-${size.width.toInt()}');
        if (size.width == 1440) {
          await settings.setTheme(ThemeMode.dark);
          await tester.pumpAndSettle();
          await capture('planning-dark-1440');
          await tester.tap(globalCreateButton);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 140));
          await capture('creation-menu-opening-1440', advance: false);
          await tester.pumpAndSettle();
          await capture('creation-menu-1440');
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('open-week-calendar')));
          await tester.pumpAndSettle();
          await capture('calendar-1440');
          await tester.tap(find.text('Отмена'));
          await tester.pumpAndSettle();
          await settings.setTheme(ThemeMode.light);
          await tester.pumpAndSettle();
        }
        if (size.width == 390) {
          await tester.tap(find.byTooltip('Список'));
          await settleWorkspace(tester, workspace);
          await capture('planning-list-390');
          await tester.tap(find.byTooltip('Канбан'));
          await settleWorkspace(tester, workspace);
          await capture('planning-board-390');
        }
      }
      await createTaskFromMenu(tester);
      await waitForWorkspaceUI(
        tester,
        () => find.byType(Dialog).evaluate().isNotEmpty,
        description: 'task modal for visual review',
      );
      await capture('task-dialog-390');
      await tester.tap(find.byTooltip('Закрыть').first);
      await waitForWorkspaceUI(
        tester,
        () => find.byType(Dialog).evaluate().isEmpty,
        description: 'closed task modal after visual review',
      );
      tester.view.physicalSize = const Size(1440, 900);
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      await tester.pumpAndSettle();
      await createTaskFromMenu(tester);
      await waitForWorkspaceUI(
        tester,
        () => find.byType(Dialog).evaluate().isNotEmpty,
      );
      await capture('task-dialog-1440');
      await tester.tap(find.widgetWithText(OutlinedButton, 'Повтор'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Еженедельно'));
      await tester.pumpAndSettle();
      await capture('task-repeat-weekly-1440');
      await tester.tap(find.widgetWithText(ChoiceChip, 'Ежемесячно'));
      await tester.pumpAndSettle();
      await capture('task-repeat-monthly-1440');
      await tester.tap(find.text('Отмена').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Закрыть').first);
      await settleWorkspace(tester, workspace);
      await tester.tap(find.widgetWithText(ListTile, 'Сегодня'));
      await settleWorkspace(tester, workspace);
      await capture('today-1440');
      await tester.tap(find.widgetWithText(ListTile, 'Неделя'));
      await settleWorkspace(tester, workspace);
      final note = PlanivroNote(
        title: 'Маленькие привычки: начало',
        deltaJson: '[{"insert":"Открывающая сцена","attributes":{"bold":true}},{"insert":"\\nПоказать маленькое действие, с которого начинается день.\\n"}]',
      );
      await tester.runAsync(() => workspace.saveNote(note));
      await tester.tap(find.widgetWithText(ListTile, 'Заметки'));
      await settleWorkspace(tester, workspace);
      await tester.tap(find.text(note.title).first);
      await settleWorkspace(tester, workspace);
      await capture('notes-1440');
      await tester.tap(find.byTooltip('Цвет текста'));
      await tester.pumpAndSettle();
      await capture('note-palette-1440');
      await tester.tap(find.text('Отмена'));
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(390, 844);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await tester.pumpAndSettle();
      await capture('notes-390');
      final editor = find.byType(quill.QuillEditor);
      await tester.tapAt(tester.getTopLeft(editor) + const Offset(12, 12));
      await tester.pump();
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pump(const Duration(milliseconds: 350));
      await capture('notes-keyboard-390');
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      await tester.pump(const Duration(milliseconds: 350));
      await capture('notes-keyboard-large-390');
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      tester.view.resetViewInsets();
      tester.widget<quill.QuillEditor>(editor).focusNode.unfocus();
      tester.view.physicalSize = const Size(1440, 900);
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      await tester.pumpAndSettle();
      await settings.setTheme(ThemeMode.dark);
      await tester.pumpAndSettle();
      await capture('notes-dark-1440');
      await tester.tap(find.widgetWithText(ListTile, 'Настройки'));
      await tester.pumpAndSettle();
      await capture('settings-dark-1440');
      await tester.tap(find.byTooltip('Закрыть настройки'));
      await tester.pumpAndSettle();
      await settings.setTheme(ThemeMode.light);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Неделя'));
      await settleWorkspace(tester, workspace);
      await tester.tap(find.byTooltip('Состояние задач'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byWidgetPredicate(
          (widget) =>
              widget is CheckedPopupMenuItem &&
              widget.value == TaskStatusFilter.all,
        ),
      );
      await settleWorkspace(tester, workspace);
      for (final appearance in appearances) {
        for (final dark in [false, true]) {
          await settings.setAppearance(appearance.id);
          await settings.setTheme(dark ? ThemeMode.dark : ThemeMode.light);
          await settleWorkspace(tester, workspace);
          if (appearance.imageAsset != null) {
            await tester.runAsync(
              () => precacheImage(
                AssetImage(appearance.imageAsset!),
                boundaryKey.currentContext!,
              ),
            );
          }
          await tester.tap(find.byTooltip('К сегодняшнему дню'));
          await tester.pumpAndSettle();
          expect(find.text('Выполнено'), findsOneWidget);
          await capture(
            'theme-${appearance.id}-${dark ? 'dark' : 'light'}-1440',
          );
          await tester.tap(find.byTooltip('Список'));
          await settleWorkspace(tester, workspace);
          await tester.drag(
            find.byType(CustomScrollView),
            const Offset(0, -2200),
          );
          await tester.pumpAndSettle();
          expect(
            find.text('Согласовать обложку').hitTestable(),
            findsOneWidget,
          );
          await capture(
            'list-${appearance.id}-${dark ? 'dark' : 'light'}-1440',
          );
          await tester.tap(find.byKey(const ValueKey('task-filters')));
          await tester.pumpAndSettle();
          await capture(
            'filters-${appearance.id}-${dark ? 'dark' : 'light'}-1440',
          );
          await tester.tap(find.text('Отмена'));
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Канбан'));
          await settleWorkspace(tester, workspace);
        }
      }
      tester.view.physicalSize = const Size(390, 844);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('task-filters')));
      await tester.pumpAndSettle();
      await capture('filters-390-large');
      expect(find.text('Применить').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Отмена'));
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      tester.view.physicalSize = const Size(1440, 900);
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Настройки'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Коллекция настроений'));
      await tester.pumpAndSettle();
      await capture('theme-gallery-1440');
      await tester.ensureVisible(find.text('Глубина стекла').last);
      await tester.pumpAndSettle();
      await capture('theme-gallery-bottom-1440');
      await tester.tap(find.byTooltip('Закрыть настройки'));
      await tester.pumpAndSettle();
      await settings.setAppearance('glass_tide');
      await settings.setTheme(ThemeMode.dark);
      await tester.pumpAndSettle();
      await showBoardStart(tester);
      await capture('glass-dark-1440');
      await tester.tap(find.byKey(const ValueKey('toggle-sidebar')));
      await tester.pumpAndSettle();
      await capture('sidebar-hidden-1440');
      await tester.tap(find.byKey(const ValueKey('toggle-sidebar')));
      await tester.pumpAndSettle();
      await showBoardStart(tester);
      await tester.tap(find.byTooltip('К сегодняшнему дню'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Показать подзадачи'), findsWidgets);
      await capture('subtasks-collapsed-1440');
      await tester.tap(find.byTooltip('Показать подзадачи').first);
      await tester.pumpAndSettle();
      await capture('subtasks-expanded-1440');
      await tester.tap(find.text('Войти в аккаунт'));
      await waitForWorkspaceUI(
        tester,
        () => find.byType(Dialog).evaluate().isNotEmpty,
        description: 'account dialog visual review',
      );
      await capture('profile-1440');
      tester.view.physicalSize = const Size(390, 844);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await tester.pumpAndSettle();
      await capture('profile-390');
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundaryKey,
          child: WorkspaceAccessGate(
            account: account,
            settings: settings,
            child: const SizedBox.shrink(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await capture('auth-start-390');
      tester.view.physicalSize = const Size(1440, 900);
      await tester.pumpAndSettle();
      await capture('auth-start-1440');
    },
    skip: output == null,
  );
}
