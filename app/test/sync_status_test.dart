import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_theme.dart';
import 'package:planivro/app/workspace/account_workspace_controller.dart';
import 'package:planivro/app/workspace/sync_status_button.dart';
import 'package:planivro/app/workspace/workspace_sync_controller.dart';
import 'package:planivro/core/sync/sync_record.dart';

import 'support/auth_fakes.dart';

void main() {
  testWidgets(
    'conflict comparison and retry remain accessible on desktop and narrow screens',
    (tester) async {
      final account = authController(
        FakeAuthTransport((_) => {}),
        FakeAccountVault(),
      );
      final workspaces = AccountWorkspaceController(
        account: account,
        openWorkspace: (_) => throw StateError('Not needed'),
      );
      final sync = WorkspaceSyncController(account, workspaces);
      sync.error =
          'Нет защищённого соединения. Изменения сохранены на устройстве.';
      sync.conflicts = [
        const SyncConflict(
          'note',
          'n',
          {
            'title': 'Сценарий: мой вариант',
            'plainText':
                'Новая вступительная сцена. Черновик сохранён на устройстве.',
          },
          SyncRecord('note', 'n', 2, false, {
            'title': 'Сценарий: вариант с планшета',
            'plainText': 'Другое начало, записанное в дороге.',
          }),
          false,
        ),
      ];
      addTearDown(() {
        sync.dispose();
        workspaces.dispose();
        account.dispose();
      });
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final output = Platform.environment['PLANIVRO_SYNC_RENDER_DIR'];
      if (output != null) {
        await tester.runAsync(() async {
          final font = FontLoader('Manrope')
            ..addFont(
              Future.value(
                ByteData.sublistView(
                  await File('assets/fonts/Manrope.ttf').readAsBytes(),
                ),
              ),
            );
          await font.load();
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
          await Directory(output).create(recursive: true);
        });
      }
      final boundary = GlobalKey();
      for (final size in [const Size(1000, 900), const Size(390, 844)]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: planivroTheme(),
              home: Scaffold(
                body: Center(child: SyncStatusButton(controller: sync)),
              ),
            ),
          ),
        );
        await tester.tap(find.byType(IconButton));
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Сценарий: мой вариант\nНовая вступительная сцена. Черновик сохранён на устройстве.',
          ),
          findsOneWidget,
        );
        final keep = find.text('Оставить мою версию');
        await tester.ensureVisible(keep);
        expect(keep.hitTestable(), findsOneWidget);
        expect(find.text('Принять серверную'), findsOneWidget);
        expect(find.text('Повторить обмен').hitTestable(), findsOneWidget);
        if (output != null) {
          await tester.runAsync(() async {
            final image =
                await (boundary.currentContext!.findRenderObject()
                        as RenderRepaintBoundary)
                    .toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await File('$output/sync-${size.width.toInt()}.png')
                .writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Закрыть'));
        await tester.pumpAndSettle();
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
