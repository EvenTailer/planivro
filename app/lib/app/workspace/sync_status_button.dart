import 'package:material_ui/material_ui.dart';

import '../../core/sync/sync_record.dart';
import 'workspace_sync_controller.dart';

class SyncStatusButton extends StatelessWidget {
  const SyncStatusButton({super.key, required this.controller});
  final WorkspaceSyncController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final problem =
          controller.connectionProblem != null ||
          controller.conflicts.isNotEmpty;
      final verified = controller.lastSynced != null && !problem;
      final dark = Theme.of(context).brightness == Brightness.dark;
      return IconButton(
        tooltip:
            controller.connectionProblem ??
            (controller.conflicts.isNotEmpty
                ? 'Есть разные версии: ${controller.conflicts.length}'
                : controller.lastSynced == null
                ? 'Проверяем подключение к серверу'
                : controller.pendingCount > 0
                ? 'Связь с сервером есть. Ожидают отправки: ${controller.pendingCount}'
                : 'Синхронизация работает'),
        onPressed: () => _showStatus(context),
        icon: Icon(
          controller.connectionProblem != null
              ? Icons.cloud_off_outlined
              : controller.conflicts.isNotEmpty
              ? Icons.sync_problem_outlined
              : verified
              ? Icons.cloud_done_outlined
              : Icons.cloud_queue_outlined,
          color: problem
              ? Theme.of(context).colorScheme.error
              : verified
              ? (dark ? Colors.green.shade300 : Colors.green.shade700)
              : Theme.of(context).colorScheme.onSurfaceVariant,
          size: 22,
        ),
      );
    },
  );

  Future<void> _showStatus(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) => AlertDialog(
        title: const Text('Синхронизация'),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (controller.account.user != null) ...[
                  Text('Аккаунт: ${controller.account.user!.email}'),
                  const SizedBox(height: 12),
                ],
                Text(
                  controller.busy
                      ? 'Обмениваемся изменениями с сервером…'
                      : controller.connectionProblem ??
                            (controller.lastSynced == null
                                ? 'Подключаем ваше пространство к серверу'
                                : 'Последний обмен: ${TimeOfDay.fromDateTime(controller.lastSynced!).format(context)}'),
                ),
                const SizedBox(height: 12),
                Text('Ожидают отправки: ${controller.pendingCount}'),
                const SizedBox(height: 12),
                const Text(
                  'Задачи, заметки и списки доступны без сети. Изменения отправляются при подключении.',
                ),
                for (final conflict in controller.conflicts) ...[
                  const SizedBox(height: 20),
                  Text(
                    '${_kind(conflict.entity)} · ${conflict.reason == null ? 'разные версии' : 'нужно исправить запись'}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  if (conflict.reason != null)
                    const Text(
                      'Проверьте название, связанные записи и повторение в редакторе. Затем выберите «Оставить мою версию» для новой отправки.',
                    ),
                  const Text('На этом устройстве'),
                  SelectableText(_preview(conflict.local, conflict.deleted)),
                  const SizedBox(height: 12),
                  const Text('На сервере'),
                  SelectableText(
                    _preview(
                      conflict.remote?.data,
                      conflict.remote?.deleted ?? true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: controller.busy
                            ? null
                            : () => _resolve(context, conflict, true),
                        child: const Text('Оставить мою версию'),
                      ),
                      TextButton(
                        onPressed: controller.busy
                            ? null
                            : () => _resolve(context, conflict, false),
                        child: const Text('Принять серверную'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Закрыть'),
          ),
          FilledButton(
            onPressed: controller.busy ? null : controller.synchronize,
            child: const Text('Повторить обмен'),
          ),
        ],
      ),
    ),
  );

  Future<void> _resolve(
    BuildContext context,
    SyncConflict conflict,
    bool local,
  ) async {
    try {
      await controller.resolve(conflict, keepLocal: local);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Не удалось сохранить выбор. Обе версии сохранены.'),
          ),
        );
      }
    }
  }

  String _kind(String entity) => switch (entity) {
    'note' => 'Заметка',
    'list' => 'Список',
    'occurrence' => 'Повторение',
    'board_order' => 'Порядок задач',
    _ => 'Задача',
  };
  String _preview(Map<String, dynamic>? data, bool deleted) {
    if (deleted || data == null) return 'Удалено';
    if (data['taskKeys'] case final List keys) {
      final tasks = controller.workspaces.workspace?.tasks ?? [];
      final titles = {for (final task in tasks) task.id: task.title};
      final day = data['day'];
      return [
        day == 'unscheduled' ? 'Без даты' : '$day',
        for (final key in keys.cast<String>()) ?titles[key.split('@').first],
      ].join('\n');
    }
    final lines = <String>[
      '${data['title'] ?? data['name'] ?? data['originalDate'] ?? ''}',
    ];
    if (data['plainText'] != null) lines.add(data['plainText'] as String);
    if (data.containsKey('completed')) {
      final completedOn = data['completedOn'];
      lines.add(
        data['completed'] != true
            ? 'В работе'
            : completedOn == null
            ? 'Выполнено'
            : 'Выполнено · $completedOn',
      );
    }
    if (data['priority'] != null) {
      lines.add(
        'Приоритет: ${switch (data['priority']) {
          'high' => 'высокий',
          'medium' => 'средний',
          'low' => 'низкий',
          _ => 'без приоритета',
        }}',
      );
    }
    if (data['plannedDate'] != null) lines.add('Дата: ${data['plannedDate']}');
    for (final item in data['subtasks'] as List? ?? []) {
      lines.add('${item['completed'] == true ? '✓' : '○'} ${item['title']}');
    }
    return lines.join('\n');
  }
}
