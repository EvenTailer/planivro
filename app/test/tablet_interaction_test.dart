import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/app/sidebar_transition.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/notes/presentation/notes_view.dart';
import 'package:planivro/features/settings/presentation/settings_controller.dart';
import 'package:planivro/features/tasks/presentation/week_board.dart';

import 'support/creation_menu_harness.dart';
import 'support/workspace_harness.dart';

void main() {
  testWidgets(
    'tablet touch dismisses note focus and preserves formatting and text',
    (tester) async {
      await tabletSize(tester, const Size(840, 1260));
      final workspace = await openWorkspace(tester);
      final note = PlanivroNote(title: 'Сценарий по игре');
      await tester.runAsync(() => workspace.saveNote(note));
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: PlanivroApp(controller: workspace),
        ),
      );
      await settleWorkspace(tester, workspace);
      await tester.tap(find.byKey(const ValueKey('toggle-sidebar')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Заметки'));
      await settleWorkspace(tester, workspace);
      expect(tester.getSize(find.byType(SidebarTransition)).width, 240);
      await tester.tap(find.byKey(const ValueKey('toggle-sidebar')));
      await tester.pumpAndSettle();
      final editor = find.byType(quill.QuillEditor);
      final focus = tester.widget<quill.QuillEditor>(editor).focusNode;
      await tester.tapAt(tester.getTopLeft(editor) + const Offset(12, 12));
      await tester.pump();
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'И тут я пишу интересную сцену\n',
          selection: TextSelection.collapsed(offset: 28),
        ),
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 420);
      await tester.pumpAndSettle();
      expect(focus.hasFocus, isTrue);
      await tester.tap(find.byTooltip('Жирный'));
      await tester.pump();
      expect(
        focus.hasFocus,
        isTrue,
        reason: 'formatting must keep the keyboard',
      );
      await capture(tester, boundary, 'tablet-note-keyboard');
      await tester.tap(find.text('Заметок: 1'));
      await tester.pump();
      expect(focus.hasFocus, isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.tapAt(tester.getTopLeft(editor) + const Offset(12, 12));
      await tester.pump();
      expect(focus.hasFocus, isTrue);
      await tester.tap(find.byTooltip('Скрыть клавиатуру'));
      await tester.pump();
      expect(focus.hasFocus, isFalse);
      final state = tester.state<NotesViewState>(find.byType(NotesView));
      expect(await pumpWorkspaceOperation(tester, state.flush), isTrue);
      expect(
        workspace.notes.single.plainText,
        'И тут я пишу интересную сцену\n',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'tablet menu has no lingering touch tooltip or live glass filters',
    (tester) async {
      await tabletSize(tester, const Size(840, 1260));
      final workspace = await openWorkspace(tester);
      final settings = SettingsController()..appearanceId = 'glass_tide';
      addTearDown(settings.dispose);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: PlanivroApp(controller: workspace, settings: settings),
        ),
      );
      await settleWorkspace(tester, workspace);
      final board = find.byType(WeekBoard);
      final original = tester.getRect(board);
      final toggle = find.byKey(const ValueKey('toggle-sidebar'));
      await tester.longPress(toggle);
      await tester.pumpAndSettle();
      expect(find.text('Открыть меню'), findsNothing);
      if (tester.getSize(find.byType(SidebarTransition)).width == 0) {
        await tester.tap(toggle);
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.getRect(board).width, lessThan(original.width));
      await tester.pumpAndSettle();
      expect(find.text('Planivro'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) => widget is BackdropFilter && widget.enabled,
        ),
        findsNothing,
      );
      await capture(tester, boundary, 'tablet-glass-drawer');
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.getRect(board), original);
      await capture(tester, boundary, 'tablet-glass-board');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'landscape task form scrolls above the tablet keyboard without clipping',
    (tester) async {
      await tabletSize(tester, const Size(1280, 840));
      final workspace = await openWorkspace(tester);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: PlanivroApp(controller: workspace),
        ),
      );
      await settleWorkspace(tester, workspace);
      await createTaskFromMenu(tester);
      await waitForWorkspaceUI(
        tester,
        () => find.byType(AlertDialog).evaluate().isNotEmpty,
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 470);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final title = find.byKey(const ValueKey('task-dialog-title'));
      expect(title.hitTestable(), findsOneWidget);
      expect(tester.getRect(title).bottom, lessThan(370));
      final submit = find.widgetWithText(FilledButton, 'Добавить задачу');
      expect(submit.hitTestable(), findsOneWidget);
      expect(tester.getRect(submit).bottom, lessThanOrEqualTo(370));
      await capture(tester, boundary, 'tablet-landscape-task');
      await tester.enterText(title, 'Сохранить черновик');
      await tester.tap(find.text('Отмена'));
      await settleWorkspace(tester, workspace);
      expect(workspace.taskDraft!.title, 'Сохранить черновик');
    },
  );
}

Future<WorkspaceController> openWorkspace(WidgetTester tester) async {
  final workspace = (await tester.runAsync(
    () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
  ))!;
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpWorkspaceOperation(tester, workspace.close);
  });
  return workspace;
}

Future<void> tabletSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetViewInsets);
  if (Platform.environment['PLANIVRO_TABLET_RENDER_DIR'] == null) return;
  await tester.runAsync(() async {
    for (final font in {
      'Manrope': 'assets/fonts/Manrope.ttf',
      'MaterialIcons': 'D:/program/progrmming/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    }.entries) {
      await (FontLoader(font.key)..addFont(
            Future.value(
              ByteData.sublistView(await File(font.value).readAsBytes()),
            ),
          ))
          .load();
    }
  });
}

Future<void> capture(
  WidgetTester tester,
  GlobalKey boundary,
  String name,
) async {
  final output = Platform.environment['PLANIVRO_TABLET_RENDER_DIR'];
  if (output == null) return;
  await tester.runAsync(() async {
    await Directory(output).create(recursive: true);
    final image =
        await (boundary.currentContext!.findRenderObject()
                as RenderRepaintBoundary)
            .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$output/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
