import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_theme.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/auth/presentation/welcome_screen.dart';
import 'package:planivro/features/tasks/presentation/week_board.dart';

import 'support/auth_fakes.dart';

void main() {
  final output = Platform.environment['PLANIVRO_WEEK_PREVIEW_DIR'];
  testWidgets('render welcome and the seven-day overview at native sizes', (
    tester,
  ) async {
    final account = authController(
      FakeAuthTransport((_) => authLoginResponse()),
      FakeAccountVault(),
      mailActionsEnabled: true,
    );
    final workspace = (await tester.runAsync(() async {
      await initializeDateFormatting('ru');
      await account.initialize();
      final font = FontLoader('Manrope')
        ..addFont(rootBundle.load('assets/fonts/Manrope.ttf'));
      await font.load();
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
      return WorkspaceFactory.withDatabase(PlanivroDatabase.memory());
    }))!;
    addTearDown(account.dispose);
    addTearDown(workspace.dispose);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final boundary = GlobalKey();
    Widget frame(Widget screen) => RepaintBoundary(
      key: boundary,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: planivroTheme(),
        home: screen,
      ),
    );
    Future<void> capture(String name) async {
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await render.toImage();
        try {
          final data = (await image.toByteData(
            format: ui.ImageByteFormat.png,
          ))!;
          final directory = await Directory(output!).create(recursive: true);
          await File('${directory.path}/$name.png')
              .writeAsBytes(data.buffer.asUint8List());
        } finally {
          image.dispose();
        }
      });
    }

    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpWidget(frame(WelcomeScreen(account: account)));
    await tester.runAsync(
      () => precacheImage(
        const AssetImage('assets/themes/summer_coast.png'),
        tester.element(find.byType(WelcomeScreen)),
      ),
    );
    await capture('welcome-390');
    await tester.tap(find.text('Регистрация'));
    await capture('registration-390');
    await tester.tap(find.text('Вход'));
    tester.view.physicalSize = const Size(900, 1100);
    await capture('welcome-900');
    tester.view.physicalSize = const Size(1440, 900);
    await capture('welcome-1440');

    final week = weekStart(DateTime.now());
    await tester.runAsync(
      () => workspace.saveTask(
        PlanivroTask(
          title: 'Подготовить план недели',
          schedule: TaskSchedule.day,
          plannedDate: week,
          recurrence: const RecurrenceRule(frequency: RepeatFrequency.daily),
        ),
      ),
    );
    await tester.pumpWidget(
      frame(
        Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: WeekBoard(
              workspace: workspace,
              week: week,
              items: workspace.occurrences(week, addCalendarDays(week, 6)),
              onAdd: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('week-zoom')));
    await capture('overview-1440');
    tester.view.physicalSize = const Size(390, 844);
    await capture('overview-390');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(workspace.close);
  }, skip: output == null);
}
