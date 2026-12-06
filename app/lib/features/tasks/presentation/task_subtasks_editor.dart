import 'package:material_ui/material_ui.dart';

import '../domain/task_models.dart';

class TaskSubtasksEditor extends StatelessWidget {
  const TaskSubtasksEditor({
    super.key,
    required this.subtasks,
    required this.onChanged,
    this.allowCompletion = true,
  });

  final List<TaskSubtask> subtasks;
  final ValueChanged<List<TaskSubtask>>? onChanged;
  final bool allowCompletion;

  void _replace(TaskSubtask value) => onChanged?.call([
    for (final item in subtasks) item.id == value.id ? value : item,
  ]);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Подзадачи',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
            if (subtasks.isNotEmpty)
              Text(
                '${subtasks.length}',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
          ],
        ),
        if (!allowCompletion && subtasks.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Отмечайте шаги в конкретном дне. Для каждого повторения — свой список отметок.',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ),
        for (final item in subtasks)
          Padding(
            key: ValueKey('subtask-row-${item.id}'),
            padding: const EdgeInsets.only(top: 8),
            child: Container(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 44,
                    height: 48,
                    child: Checkbox(
                      value: allowCompletion && item.completed,
                      semanticLabel: 'Завершить подзадачу: ${item.title}',
                      onChanged: onChanged == null || !allowCompletion
                          ? null
                          : (value) =>
                                _replace(item.copyWith(completed: value)),
                    ),
                  ),
                  Expanded(
                    child: TextFormField(
                      key: ValueKey('subtask-title-${item.id}'),
                      initialValue: item.title,
                      enabled: onChanged != null,
                      autofocus: item == subtasks.last && item.title.isEmpty,
                      minLines: 1,
                      maxLines: 3,
                      maxLength: 300,
                      buildCounter: (
                        _, {
                        required currentLength,
                        required isFocused,
                        maxLength,
                      }) => null,
                      decoration: const InputDecoration(
                        hintText: 'Небольшой шаг',
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(vertical: 12),
                      ),
                      onChanged: (title) =>
                          _replace(item.copyWith(title: title)),
                      validator: (title) =>
                          title == null || title.trim().isEmpty
                          ? 'Введите название или удалите пустой шаг'
                          : null,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Удалить подзадачу',
                    onPressed: onChanged == null
                        ? null
                        : () => onChanged!(
                            subtasks
                                .where((value) => value.id != item.id)
                                .toList(),
                          ),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('add-subtask'),
            onPressed: onChanged == null || subtasks.length >= 100
                ? null
                : () => onChanged!([...subtasks, TaskSubtask(title: '')]),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Добавить подзадачу'),
          ),
        ),
      ],
    );
  }
}
