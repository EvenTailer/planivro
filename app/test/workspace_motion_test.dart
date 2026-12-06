import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_theme.dart';
import 'package:planivro/app/sidebar_toggle.dart';
import 'package:planivro/app/workspace_creation_menu.dart';

void main() {
  testWidgets(
    'fast pointer movement to an appearing action keeps the hover menu open',
    (tester) async {
      var notes = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: planivroTheme(),
          home: Scaffold(
            floatingActionButton: WorkspaceCreationMenu(
              onTask: () {},
              onNote: () => notes++,
            ),
          ),
        ),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(
        tester.getCenter(find.byKey(const ValueKey('global-create-button'))),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));
      await mouse.moveTo(
        tester.getCenter(find.byKey(const ValueKey('create-note-action'))),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('create-note-action')).hitTestable(),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('create-note-action')));
      await tester.pumpAndSettle();
      expect(notes, 1);
      await mouse.removePointer();
    },
  );

  testWidgets(
    'sidebar glyph morphs during the actual hide and restore action',
    (tester) async {
      var visible = true;
      await tester.pumpWidget(
        MaterialApp(
          theme: planivroTheme(),
          home: StatefulBuilder(
            builder: (_, update) => Scaffold(
              body: SidebarToggle(
                visible: visible,
                desktop: true,
                onPressed: () => update(() => visible = !visible),
              ),
            ),
          ),
        ),
      );
      double progress() =>
          ((tester
                      .widget<CustomPaint>(
                        find.byWidgetPredicate(
                          (w) => w is CustomPaint && w.painter is SidebarGlyph,
                        ),
                      )
                      .painter)
                  as SidebarGlyph)
              .progress;
      expect(progress(), 1);
      await tester.tap(find.byTooltip('Скрыть меню'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));
      expect(progress(), greaterThan(0));
      expect(progress(), lessThan(1));
      await tester.pumpAndSettle();
      expect(progress(), 0);
      await tester.tap(find.byTooltip('Показать меню'));
      await tester.pumpAndSettle();
      expect(progress(), 1);
    },
  );

  for (final motion in [true, false]) {
    testWidgets(
      'creation actions reveal separately and dismiss with Escape; motion=$motion',
      (tester) async {
        var tasks = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: planivroTheme(motionEnabled: motion),
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomRight,
                child: WorkspaceCreationMenu(
                  onTask: () => tasks++,
                  onNote: () {},
                ),
              ),
            ),
          ),
        );
        final button = find.byKey(const ValueKey('global-create-button'));
        expect(find.byKey(const ValueKey('global-create-menu')), findsNothing);
        await tester.tap(button);
        await tester.pump();
        if (motion) {
          await tester.pump(const Duration(milliseconds: 140));
          double dx(String key) => tester
              .widget<Transform>(find.byKey(ValueKey(key)))
              .transform
              .storage[12];
          expect(
            dx('create-task-motion'),
            greaterThan(dx('create-note-motion')),
          );
          expect(dx('create-note-motion'), greaterThan(0));
        }
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('create-task-action')).hitTestable(),
          findsOneWidget,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('global-create-menu')), findsNothing);
        await tester.tap(button);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('create-task-action')));
        await tester.pumpAndSettle();
        expect(tasks, 1);
        expect(find.byKey(const ValueKey('global-create-menu')), findsNothing);
      },
    );
  }
}
