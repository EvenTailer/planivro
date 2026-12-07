import 'package:material_ui/material_ui.dart';

import 'android_updates_controller.dart';

Future<void> showAndroidUpdatesDialog(
  BuildContext context,
  AndroidUpdatesController controller, {
  required Future<bool> Function() beforeInstall,
  bool installImmediately = false,
}) {
  if (installImmediately) {
    controller.install(beforeInstall);
  } else if (!controller.busy) {
    controller.check();
  }
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) => PopScope(
        canPop:
            controller.stage != UpdateStage.downloading &&
            controller.stage != UpdateStage.installing,
        child: AlertDialog(
          title: const Text('Обновления Planivro'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (controller.installed != null) ...[
                    Text('Установлена версия ${controller.installed!.version}'),
                    const SizedBox(height: 16),
                  ],
                  Text(_status(controller)),
                  if (controller.available) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Версия ${controller.release!.version} · '
                      '${(controller.release!.bytes / (1024 * 1024)).toStringAsFixed(1)} МБ',
                    ),
                    if (controller.release!.notes.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(controller.release!.notes),
                    ],
                  ],
                  if (controller.stage == UpdateStage.downloading) ...[
                    const SizedBox(height: 20),
                    LinearProgressIndicator(value: controller.progress),
                    const SizedBox(height: 8),
                    Text('${(controller.progress * 100).round()}%'),
                  ],
                  if (controller.notice != null) ...[
                    const SizedBox(height: 12),
                    Text(controller.notice!),
                  ],
                  const SizedBox(height: 20),
                  const Text(
                    'Обновление сохраняет ваши задачи, заметки и аккаунт. '
                    'Установку нужно подтвердить в системном окне.',
                  ),
                ],
              ),
            ),
          ),
          actions: [
            if (controller.stage == UpdateStage.downloading)
              TextButton(
                onPressed: controller.cancel,
                child: const Text('Отменить скачивание'),
              )
            else
              TextButton(
                onPressed: controller.stage == UpdateStage.installing
                    ? null
                    : () => Navigator.pop(context),
                child: const Text('Закрыть'),
              ),
            if (controller.available)
              FilledButton(
                onPressed: controller.busy
                    ? null
                    : () => controller.install(beforeInstall),
                child: Text(
                  controller.stage == UpdateStage.permission ||
                          controller.stage == UpdateStage.opened
                      ? 'Открыть установку'
                      : 'Обновить',
                ),
              )
            else
              TextButton(
                onPressed: controller.busy ? null : controller.check,
                child: const Text('Проверить ещё раз'),
              ),
          ],
        ),
      ),
    ),
  );
}

String _status(AndroidUpdatesController controller) =>
    switch (controller.stage) {
      UpdateStage.idle || UpdateStage.checking => 'Проверяем новые версии…',
      UpdateStage.unpublished => 'Обновления на сервере пока не опубликованы.',
      UpdateStage.current => 'У вас актуальная версия.',
      UpdateStage.available => 'Доступно обновление.',
      UpdateStage.downloading => 'Скачиваем обновление…',
      UpdateStage.installing => 'Проверяем пакет и сохраняем ваши изменения…',
      UpdateStage.permission =>
        'Разрешите Planivro устанавливать обновления в открывшихся настройках, '
            'затем вернитесь и нажмите «Открыть установку».',
      UpdateStage.opened =>
        'Подтвердите обновление в системном установщике. '
            'Если вы закрыли его, можно открыть установку снова.',
      UpdateStage.failed => 'Обновление не установлено.',
    };
