import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_theme.dart';
import 'package:planivro/features/updates/presentation/android_updates_controller.dart';
import 'package:planivro/features/updates/presentation/android_updates_dialog.dart';

import 'android_updates_controller_test.dart'
    show UpdateGatewayFake, UpdatePlatformFake;

void main() {
  testWidgets(
    'update dialog fits phone and tablet and distinguishes permission from installation',
    (tester) async {
      final directory = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('planivro-update-ui-'),
      ))!;
      final gateway = UpdateGatewayFake();
      final platform = UpdatePlatformFake(directory.path);
      final controller = AndroidUpdatesController(
        gateway: gateway,
        platform: platform,
      );
      addTearDown(() async {
        controller.dispose();
        await directory.delete(recursive: true);
      });
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final output = Platform.environment['PLANIVRO_UPDATE_RENDER_DIR'];
      if (output != null) {
        await tester.runAsync(() async {
          await Directory(output).create(recursive: true);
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
      final boundary = GlobalKey();
      for (final size in [
        const Size(390, 844),
        const Size(840, 1260),
        const Size(1200, 800),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MaterialApp(
              theme: planivroTheme(),
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showAndroidUpdatesDialog(
                      context,
                      controller,
                      beforeInstall: () async => true,
                    ),
                    child: const Text('Обновления'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Обновления'));
        await tester.pumpAndSettle();
        expect(find.text('Доступно обновление.'), findsOneWidget);
        expect(tester.takeException(), isNull);
        if (output != null) {
          await tester.runAsync(() async {
            final picture =
                await (boundary.currentContext!.findRenderObject()
                        as RenderRepaintBoundary)
                    .toImage();
            final bytes = await picture.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await File('$output/update-${size.width.toInt()}.png')
                .writeAsBytes(bytes!.buffer.asUint8List());
            picture.dispose();
          });
        }
        await tester.tap(find.text('Закрыть'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Обновления'));
      await tester.pumpAndSettle();
      // Real file I/O needs the real event loop outside the widget fake clock.
      await tester.runAsync(() => controller.install(() async => true));
      await tester.pumpAndSettle();
      expect(find.textContaining('Разрешите Planivro'), findsOneWidget);
      expect(find.text('Открыть установку'), findsOneWidget);
      expect(find.textContaining('успешно'), findsNothing);
      platform.permission = true;
      await tester.runAsync(() => controller.install(() async => true));
      await tester.pumpAndSettle();
      expect(find.textContaining('Подтвердите обновление'), findsOneWidget);
      expect(gateway.downloads, 1);
      await tester.tap(find.text('Закрыть'));
      await tester.pumpAndSettle();
      gateway.release = null;
      await tester.tap(find.text('Обновления'));
      await tester.pumpAndSettle();
      expect(
        find.text('Обновления на сервере пока не опубликованы.'),
        findsOneWidget,
      );
      expect(find.text('Обновить'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
