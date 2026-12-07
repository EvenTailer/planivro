import 'package:material_ui/material_ui.dart';

import 'android_updates_controller.dart';
import 'android_updates_dialog.dart';

class AndroidUpdateButton extends StatelessWidget {
  const AndroidUpdateButton({
    super.key,
    required this.controller,
    required this.beforeInstall,
  });
  final AndroidUpdatesController controller;
  final Future<bool> Function() beforeInstall;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      if (!controller.available) return const SizedBox.shrink();
      return IconButton(
        tooltip: 'Обновить Planivro до ${controller.release!.version}',
        onPressed: controller.busy
            ? null
            : () {
                if (controller.busy) return;
                Tooltip.dismissAllToolTips();
                FocusManager.instance.primaryFocus?.unfocus();
                showAndroidUpdatesDialog(
                  context,
                  controller,
                  beforeInstall: beforeInstall,
                  installImmediately: true,
                );
              },
        icon: Badge(
          smallSize: 8,
          backgroundColor: Theme.of(context).colorScheme.primary,
          child: const Icon(Icons.system_update_outlined, size: 22),
        ),
      );
    },
  );
}
