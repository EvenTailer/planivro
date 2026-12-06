import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../shared/ui/planivro_colors.dart';
import '../../../app/workspace/workspace_controller.dart';
import '../domain/calendar_bounds.dart';
import '../../../shared/ui/empty_state.dart';
import 'task_dialog.dart';

class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.occurrence,
    required this.workspace,
    this.onOpenNote,
    this.showDate = false,
    this.seriesOnly = false,
  });
  final TaskOccurrence occurrence;
  final WorkspaceController workspace;
  final ValueChanged<String>? onOpenNote;
  final bool showDate;
  final bool seriesOnly;

  @override
  Widget build(BuildContext context) {
    final task = occurrence.task;
    final list = workspace.lists
        .where((list) => list.id == task.listId)
        .firstOrNull;
    return Material(
      key: ValueKey('task-card-${task.id}'),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: PlanivroColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showTaskDialog(context, workspace, task: task),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: seriesOnly
                        ? const Tooltip(
                            message: 'Серия. Отмечайте повторы в «Сегодня» или «Неделя».',
                            child: Icon(
                              Icons.repeat,
                              size: 20,
                              color: PlanivroColors.muted,
                            ),
                          )
                        : Checkbox(
                            value: occurrence.completed,
                            semanticLabel: occurrence.completed
                                ? 'Вернуть в работу: ${task.title}'
                                : 'Завершить: ${task.title}',
                            onChanged: (_) async {
                              try {
                                await workspace.toggleOccurrence(occurrence);
                              } catch (error) {
                                if (context.mounted) {
                                  showFailure(context, error);
                                }
                              }
                            },
                          ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 10),
                      child: Text(
                        task.title,
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.45,
                          color: occurrence.completed
                              ? PlanivroColors.muted
                              : PlanivroColors.ink,
                          decoration: occurrence.completed
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Действия с задачей',
                    icon: const Icon(Icons.more_horiz, size: 20),
                    constraints: const BoxConstraints(minWidth: 210),
                    onSelected: (action) => _action(context, action),
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'edit',
                        child: Text('Изменить задачу'),
                      ),
                      if (!seriesOnly && task.schedule == TaskSchedule.week)
                        const PopupMenuItem(
                          value: 'assign',
                          child: Text('Назначить день…'),
                        ),
                      if (!seriesOnly)
                        PopupMenuItem(
                          value: 'move',
                          child: Text(
                            task.schedule == TaskSchedule.week
                                ? 'Перенести на другую неделю…'
                                : 'Перенести на день…',
                          ),
                        ),
                      if (task.noteId != null && onOpenNote != null)
                        const PopupMenuItem(
                          value: 'note',
                          child: Text('Открыть заметку'),
                        ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          task.recurrence.frequency == RepeatFrequency.none
                              ? 'Удалить задачу'
                              : 'Удалить всю серию',
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (task.scheduledTime != null ||
                  list != null ||
                  task.recurrence.frequency != RepeatFrequency.none ||
                  task.noteId != null ||
                  (showDate && occurrence.date != null))
                Padding(
                  padding: const EdgeInsets.only(left: 16, right: 12),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (list != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: Color(list.color),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Tooltip(
                                message: list.name,
                                child: Text(
                                  list.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: PlanivroColors.muted,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      if (showDate && occurrence.date != null)
                        Text(
                          task.schedule == TaskSchedule.week
                              ? 'На неделю'
                              : DateFormat(
                                  occurrence.date!.year == DateTime.now().year
                                      ? 'd MMM'
                                      : 'd MMM yyyy',
                                  'ru',
                                ).format(occurrence.date!),
                          style: const TextStyle(
                            fontSize: 12,
                            color: PlanivroColors.muted,
                          ),
                        ),
                      if (task.recurrence.frequency != RepeatFrequency.none)
                        const Tooltip(
                          message: 'Повторяющаяся задача',
                          child: Icon(
                            Icons.repeat,
                            size: 15,
                            color: PlanivroColors.muted,
                          ),
                        ),
                      if (seriesOnly)
                        const Text(
                          'Серия · повторы в плане по дням',
                          style: TextStyle(
                            fontSize: 12,
                            color: PlanivroColors.muted,
                          ),
                        ),
                      if (task.scheduledTime != null)
                        Text(
                          task.scheduledTime!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: PlanivroColors.blue,
                          ),
                        ),
                      if (task.noteId != null && onOpenNote != null)
                        SizedBox(
                          height: 44,
                          child: TextButton.icon(
                            onPressed: () => onOpenNote!(task.noteId!),
                            icon: const Icon(
                              Icons.description_outlined,
                              size: 16,
                            ),
                            label: const Text(
                              'Заметка',
                              style: TextStyle(fontSize: 12),
                            ),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => _action(context, 'edit'),
                      child: const Text('Изменить'),
                    ),
                    if (!seriesOnly)
                      PopupMenuButton<String>(
                        tooltip: 'Выбрать перенос задачи',
                        onSelected: (action) => _action(context, action),
                        itemBuilder: (_) => [
                          if (task.schedule == TaskSchedule.week)
                            const PopupMenuItem(
                              value: 'assign',
                              child: Text('Назначить день…'),
                            ),
                          PopupMenuItem(
                            value: 'move',
                            child: Text(
                              task.schedule == TaskSchedule.week
                                  ? 'На другую неделю…'
                                  : 'На другой день…',
                            ),
                          ),
                        ],
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 13,
                          ),
                          child: Text(
                            'Перенести',
                            style: TextStyle(color: PlanivroColors.blue),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _action(BuildContext context, String action) async {
    if (action == 'edit') {
      await showTaskDialog(context, workspace, task: occurrence.task);
      return;
    }
    if (action == 'note') {
      onOpenNote?.call(occurrence.task.noteId!);
      return;
    }
    if (action == 'move' || action == 'assign') {
      final date = await showDatePicker(
        context: context,
        initialDate: clampToSupportedDate(occurrence.date ?? DateTime.now()),
        firstDate: firstSupportedDate,
        lastDate: lastSupportedDate,
      );
      if (date != null) {
        try {
          if (action == 'assign') {
            await workspace.saveTask(
              occurrence.task.copyWith(
                schedule: TaskSchedule.day,
                plannedDate: date,
              ),
            );
          } else {
            await workspace.moveOccurrence(occurrence, date);
          }
        } catch (error) {
          if (context.mounted) showFailure(context, error);
        }
      }
    }
    if (action == 'delete' &&
        context.mounted &&
        await confirmDelete(
          context,
          title: 'Удалить задачу?',
          message: occurrence.task.recurrence.frequency == RepeatFrequency.none
              ? 'Задача будет удалена с этого устройства.'
              : 'Будет удалена вся серия, включая все её повторы.',
        )) {
      try {
        await workspace.deleteTask(occurrence.task.id);
      } catch (error) {
        if (context.mounted) showFailure(context, error);
      }
    }
  }
}
