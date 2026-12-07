import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/startup_transition.dart';
import 'package:planivro/features/auth/presentation/workspace_access_gate.dart';
import 'package:planivro/features/settings/presentation/settings_controller.dart';

import 'support/auth_fakes.dart';

void main() {
  final output = Platform.environment['PLANIVRO_STARTUP_RENDER_DIR'];
  testWidgets('render native startup and authentication layouts', (
    tester,
  ) async {
    final account = authController(
      FakeAuthTransport((_) => {}),
      FakeAccountVault(),
    );
    final settings = SettingsController();
    await account.initialize();
    addTearDown(account.dispose);
    addTearDown(settings.dispose);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      await Directory(output!).create(recursive: true);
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
    final boundary = GlobalKey();
    Future<void> capture(String name) async {
      await tester.runAsync(() async {
        final image =
            await (boundary.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('$output/$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    for (final size in [
      const Size(1200, 900),
      const Size(840, 1260),
      const Size(390, 844),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: StartupTransition(
            settings: settings,
            child: WorkspaceAccessGate(
              account: account,
              settings: settings,
              child: const MaterialApp(home: Text('Private')),
            ),
          ),
        ),
      );
      if (size.width == 1200) {
        await tester.pump(const Duration(milliseconds: 400));
        await capture('startup');
      }
      await tester.pumpAndSettle();
      await capture('welcome-${size.width.toInt()}');
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.text('Регистрация'));
    await tester.pumpAndSettle();
    await capture('registration-mobile');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }, skip: output == null);
}
