import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_theme.dart';
import 'package:planivro/app/workspace_header.dart';
import 'package:planivro/features/auth/presentation/welcome_screen.dart';
import 'package:planivro/features/updates/presentation/android_update_button.dart';
import 'package:planivro/features/updates/presentation/android_updates_controller.dart';

import 'android_updates_controller_test.dart'
    show UpdateGatewayFake, UpdatePlatformFake, newerRelease;
import 'support/auth_fakes.dart';

void main() {
  testWidgets(
    'notice appears only for a newer release; one tap downloads and hands off installation',
    (tester) async {
      final directory = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('planivro-update-notice-'),
      ))!;
      final gateway = UpdateGatewayFake()..release = null;
      final platform = UpdatePlatformFake(directory.path)..permission = true;
      final controller = AndroidUpdatesController(
        gateway: gateway,
        platform: platform,
      );
      final account = authController(
        FakeAuthTransport((_) => {}),
        FakeAccountVault(),
      );
      await account.initialize();
      addTearDown(() async {
        controller.dispose();
        account.dispose();
        await directory.delete(recursive: true);
      });
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var flushed = 0;
      final action = AndroidUpdateButton(
        controller: controller,
        beforeInstall: () async {
          flushed++;
          return true;
        },
      );
      final boundary = GlobalKey();
      final output = Platform.environment['PLANIVRO_UPDATE_NOTICE_RENDER_DIR'];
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
      Future<void> capture(String name) async {
        if (output == null) return;
        await tester.runAsync(() async {
          final picture =
              await (boundary.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage();
          final bytes = await picture.toByteData(
            format: ui.ImageByteFormat.png,
          );
          await File('$output/$name.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
          picture.dispose();
        });
      }

      for (final size in [
        const Size(390, 844),
        const Size(840, 1260),
        const Size(1280, 800),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: planivroTheme(dark: size.width == 840),
              home: Scaffold(
                body: Column(
                  children: [
                    WorkspaceHeader(
                      title: 'Моя неделя',
                      desktop: size.width > 1000,
                      compact: size.width < 600,
                      onMenu: () {},
                      onToggleTheme: () {},
                      onProfile: () {},
                      syncAction: const IconButton(
                        onPressed: null,
                        icon: Icon(Icons.cloud_done_outlined),
                      ),
                      updateAction: action,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        gateway.release = null;
        await controller.check();
        await tester.pumpAndSettle();
        expect(find.byTooltip('Обновить Planivro до 0.1.6'), findsNothing);
        gateway.release = newerRelease;
        await controller.check();
        await tester.pumpAndSettle();
        expect(find.byTooltip('Обновить Planivro до 0.1.6'), findsOneWidget);
        expect(gateway.downloads, 0);
        expect(tester.takeException(), isNull);
        await capture('header-${size.width.toInt()}');
      }
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: planivroTheme(),
            home: WelcomeScreen(account: account, updateAction: action),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Обновить Planivro до 0.1.6'), findsOneWidget);
      await capture('welcome-phone');
      gateway.pending = Completer<String>();
      await tester.tap(find.byTooltip('Обновить Planivro до 0.1.6'));
      await tester.pumpAndSettle();
      expect(gateway.downloads, 1);
      expect(find.text('Скачиваем обновление…'), findsOneWidget);
      expect(platform.installs, 0);
      await capture('download-phone');
      await tester.runAsync(() async {
        final file = await File('${directory.path}/update-7.apk')
            .writeAsBytes([1, 2, 3, 4]);
        gateway.pending!.complete(file.path);
      });
      await tester.pumpAndSettle();
      expect(flushed, 1);
      expect(platform.installs, 1);
      expect(find.textContaining('Подтвердите обновление'), findsOneWidget);
      expect(find.textContaining('успешно'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Закрыть'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
