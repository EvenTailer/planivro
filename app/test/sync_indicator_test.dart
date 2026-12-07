import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_theme.dart';
import 'package:planivro/app/workspace/account_workspace_controller.dart';
import 'package:planivro/app/workspace/sync_status_button.dart';
import 'package:planivro/app/workspace/workspace_sync_controller.dart';

import 'support/auth_fakes.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'sync indicator keeps its healthy color during exchange and explains failures; dark=$dark',
      (tester) async {
        final account = authController(
          FakeAuthTransport((_) => {}),
          FakeAccountVault(),
        );
        final workspaces = AccountWorkspaceController(
          account: account,
          openWorkspace: (_) => throw StateError('No database needed'),
        );
        final sync = WorkspaceSyncController(account, workspaces);
        addTearDown(() {
          sync.dispose();
          workspaces.dispose();
          account.dispose();
        });
        Future<void> mount() async {
          await tester.pumpWidget(
            MaterialApp(
              theme: planivroTheme(dark: dark),
              home: Scaffold(
                body: Center(child: SyncStatusButton(controller: sync)),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        await mount();
        expect(
          find.byTooltip('Проверяем подключение к серверу'),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.cloud_done_outlined), findsNothing);
        sync.lastSynced = DateTime.now();
        await mount();
        final expectedGreen = dark
            ? Colors.green.shade300
            : Colors.green.shade700;
        expect(
          tester.widget<Icon>(find.byIcon(Icons.cloud_done_outlined)).color,
          expectedGreen,
        );
        sync.busy = true;
        await mount();
        expect(
          tester.widget<Icon>(find.byIcon(Icons.cloud_done_outlined)).color,
          expectedGreen,
        );
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.byTooltip('Синхронизация работает'), findsOneWidget);
        sync.error =
            'Нет защищённого соединения. Изменения сохранены на устройстве.';
        await mount();
        final errorIcon = find.byIcon(Icons.cloud_off_outlined);
        expect(
          tester.widget<Icon>(errorIcon).color,
          planivroTheme(dark: dark).colorScheme.error,
        );
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(errorIcon));
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(find.text(sync.error!), findsOneWidget);
        await mouse.removePointer();
        await tester.pumpWidget(const SizedBox.shrink());
        sync.error = null;
        sync.busy = false;
        await mount();
        expect(
          tester.widget<Icon>(find.byIcon(Icons.cloud_done_outlined)).color,
          expectedGreen,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
