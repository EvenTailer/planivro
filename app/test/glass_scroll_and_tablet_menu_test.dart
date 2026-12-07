import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/app/sidebar_transition.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/features/settings/presentation/settings_controller.dart';
import 'package:planivro/features/tasks/presentation/week_board.dart';

import 'support/workspace_harness.dart';
import 'tablet_interaction_test.dart' show tabletSize, openWorkspace, capture;

void main() {
  testWidgets(
    'portrait tablet keeps navigation open until the same header button closes it',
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
      await loadGlass(tester);
      final original = tester.getRect(find.byType(WeekBoard));
      final toggle = find.byKey(const ValueKey('toggle-sidebar'));
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<Scaffold>(find.byType(Scaffold)).drawer, isNull);
      expect(
        tester.getRect(find.byType(WeekBoard)).width,
        lessThan(original.width),
      );
      await capture(tester, boundary, 'portrait-glass-menu-open');
      await tester.tap(find.widgetWithText(ListTile, 'Заметки'));
      await settleWorkspace(tester, workspace);
      expect(find.text('Planivro'), findsOneWidget);
      expect(tester.getSize(find.byType(SidebarTransition)).width, 240);
      await tester.tap(find.widgetWithText(ListTile, 'Неделя'));
      await settleWorkspace(tester, workspace);
      expect(find.text('Planivro'), findsOneWidget);
      expect(tester.getSize(find.byType(SidebarTransition)).width, 240);
      final scroll = tester
          .widget<Scrollbar>(
            find.descendant(
              of: find.byType(WeekBoard),
              matching: find.byType(Scrollbar),
            ),
          )
          .controller!;
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      final offset = scroll.offset;
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(WeekBoard)), original);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(scroll.offset, closeTo(offset, 1));
      expect(tester.takeException(), isNull);
    },
  );

  for (final platform in [TargetPlatform.android, TargetPlatform.windows]) {
    testWidgets(
      'glass board scrolls on $platform without live image filters or losing tasks',
      (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        await tabletSize(tester, const Size(1280, 840));
        final workspace = await openWorkspace(tester);
        final settings = SettingsController()..appearanceId = 'glass_tide';
        addTearDown(settings.dispose);
        final today = DateTime.now();
        await tester.runAsync(() async {
          for (var i = 0; i < 14; i++) {
            await workspace.submitTaskDraft(
              TaskDraft(
                title: 'Задача ${i + 1}',
                plannedDate: DateTime(
                  today.year,
                  today.month,
                  today.day,
                ).add(Duration(days: i % 7)),
                schedule: TaskSchedule.day,
              ),
            );
          }
        });
        final boundary = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: PlanivroApp(controller: workspace, settings: settings),
          ),
        );
        await settleWorkspace(tester, workspace);
        await loadGlass(tester);
        expect(find.byType(ImageFiltered), findsNothing);
        expect(
          find.byWidgetPredicate((w) => w is BackdropFilter && w.enabled),
          findsNothing,
        );
        final bar = find.descendant(
          of: find.byType(WeekBoard),
          matching: find.byWidgetPredicate(
            (w) =>
                w is Scrollbar &&
                w.scrollbarOrientation == ScrollbarOrientation.bottom,
          ),
        );
        final scroll = tester.widget<Scrollbar>(bar).controller!;
        scroll.jumpTo(0);
        await tester.pumpAndSettle();
        await capture(tester, boundary, 'glass-${platform.name}-start');
        for (var i = 0; i < 3; i++) {
          await tester.fling(
            find.byType(WeekBoard),
            const Offset(-500, 0),
            1000,
          );
          await tester.pumpAndSettle();
        }
        expect(scroll.offset, greaterThan(0));
        expect(workspace.tasks, hasLength(14));
        expect(tester.takeException(), isNull);
        await capture(tester, boundary, 'glass-${platform.name}-scrolled');
      },
    );
  }
}

Future<void> loadGlass(WidgetTester tester) async {
  final context = tester.element(find.byType(WeekBoard));
  await tester.runAsync(
    () => Future.wait([
      precacheImage(const AssetImage('assets/themes/glass_tide.png'), context),
      precacheImage(
        const ResizeImage(
          AssetImage('assets/themes/glass_tide.png'),
          width: 1024,
        ),
        context,
      ),
    ]),
  );
  await tester.pumpAndSettle();
}
