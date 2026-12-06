import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_theme.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/app/workspace_shell.dart';
import 'package:planivro/app/workspace_creation_menu.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/settings/domain/theme_settings_store.dart';
import 'package:planivro/features/settings/presentation/settings_controller.dart';
import 'package:planivro/shared/ui/appearance_catalog.dart';
import 'package:planivro/shared/ui/planivro_theme_tokens.dart';

import 'support/workspace_harness.dart';

class _Store implements ThemeSettingsStore {
  String? value;
  bool fail = false;
  int writes = 0;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String mode) async {
    if (fail) throw StateError('simulated write refusal');
    writes++;
    value = mode;
  }
}

void main() {
  test(
    'legacy mode upgrades while appearance and motion survive reopen',
    () async {
      final store = _Store()..value = 'dark';
      final first = SettingsController(store: store);
      await first.load();
      expect(first.mode, ThemeMode.dark);
      expect(first.appearanceId, 'creative');
      await first.setAppearance('sakura');
      await first.setMotionEnabled(false);
      await first.setTheme(ThemeMode.light);
      first.dispose();
      final reopened = SettingsController(store: store);
      await reopened.load();
      expect(reopened.mode, ThemeMode.light);
      expect(reopened.appearanceId, 'sakura');
      expect(reopened.motionEnabled, isFalse);
      store.fail = true;
      await expectLater(reopened.setAppearance('cozy_cat'), throwsStateError);
      expect(reopened.appearanceId, 'sakura');
      expect(reopened.mode, ThemeMode.light);
      expect(reopened.motionEnabled, isFalse);
      expect(reopened.saving, isFalse);
      expect(reopened.notice, isNotNull);
      reopened.dispose();
    },
  );

  test('unknown appearance cannot overwrite preferences', () async {
    final store = _Store();
    final settings = SettingsController(store: store);
    await expectLater(settings.setAppearance('invalid'), throwsArgumentError);
    expect(store.writes, 0);
    expect(settings.appearanceId, 'creative');
    settings.dispose();
  });

  test(
    'all thirteen illustrated palettes keep card text and cover readable',
    () {
      double contrast(Color a, Color b) {
        final x = a.computeLuminance();
        final y = b.computeLuminance();
        return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
      }

      expect(
        appearances.where((item) => item.imageAsset != null),
        hasLength(13),
      );
      for (final appearance in appearances) {
        for (final dark in [false, true]) {
          final theme = planivroTheme(dark: dark, appearanceId: appearance.id);
          final tokens = theme.extension<PlanivroThemeTokens>()!;
          expect(
            contrast(tokens.cover, tokens.coverInk),
            greaterThanOrEqualTo(4.5),
            reason: appearance.id,
          );
          for (var index = 0; index < tokens.cardSurfaces.length; index++) {
            expect(
              contrast(tokens.cardSurface(index), tokens.cardInk(index)),
              greaterThanOrEqualTo(4.5),
              reason: '${appearance.id} / $dark / $index',
            );
          }
        }
      }
    },
  );

  testWidgets(
    'one circular creation button opens actions by tap and keyboard',
    (tester) async {
      var tasks = 0;
      var notes = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: planivroTheme(),
          home: Scaffold(
            floatingActionButton: WorkspaceCreationMenu(
              onTask: () => tasks++,
              onNote: () => notes++,
            ),
          ),
        ),
      );
      final trigger = find.byKey(const ValueKey('global-create-button'));
      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(find.byKey(const ValueKey('create-task-action')), findsNothing);
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('create-task-action')).hitTestable(),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('create-note-action')));
      await tester.pumpAndSettle();
      expect(notes, 1);
      expect(tasks, 0);
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('create-task-action')), findsNothing);
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('create-task-action')));
      await tester.pumpAndSettle();
      expect(tasks, 1);
    },
  );

  testWidgets('hover opens creation menu and mouse exit closes it', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: planivroTheme(),
        home: Scaffold(
          floatingActionButton: WorkspaceCreationMenu(
            onTask: () {},
            onNote: () {},
          ),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(
      tester.getCenter(find.byKey(const ValueKey('global-create-button'))),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('create-note-action')).hitTestable(),
      findsOneWidget,
    );
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('create-note-action')), findsNothing);
    await mouse.removePointer();
  });

  testWidgets('app-owned appearance controller updates the actual theme', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final workspace = (await tester.runAsync(
      () => WorkspaceFactory.withDatabase(PlanivroDatabase.memory()),
    ))!;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpWorkspaceOperation(tester, workspace.close);
    });
    await tester.pumpWidget(PlanivroApp(controller: workspace));
    await settleWorkspace(tester, workspace);
    expect(
      Theme.of(tester.element(find.byType(WorkspaceShell))).brightness,
      Brightness.light,
    );
    await tester.tap(find.byTooltip('Включить тёмную тему'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(WorkspaceShell))).brightness,
      Brightness.dark,
    );
    expect(tester.takeException(), isNull);
  });
}
