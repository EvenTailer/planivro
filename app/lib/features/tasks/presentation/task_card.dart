import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../shared/ui/planivro_colors.dart';
import '../../../app/workspace/workspace_controller.dart';
import '../domain/calendar_bounds.dart';
import '../../../shared/ui/empty_state.dart';
import 'task_dialog.dart';
import 'task_priority_ui.dart';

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
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: task.priority == TaskPriority.none
              ? Theme.of(context).colorScheme.outlineVariant
              : priorityColor(task.priority, context).withValues(alpha: .4),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showTaskDialog(context, workspace, task: task),
        child: Padding(
          padding: EdgeInsets.fromLTRB(4, 6, 4, 10),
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
                        ? Tooltip(
                            message: 'Серия. Отмечайте повторы в «Сегодня» или «Неделя».',
                            child: Icon(
                              Icons.repeat,
                              size: 20,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          )
                        : Checkbox(
                            activeColor: task.priority == TaskPriority.none
                                ? PlanivroColors.blue
                                : priorityColor(task.priority, context),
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
                      padding: EdgeInsets.only(top: 12, bottom: 10),
                      child: Tooltip(
                        message: task.title,
                        child: Text(
                          task.title,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            height: 1.45,
                            color: occurrence.completed
                                ? Theme.of(context).colorScheme.onSurfaceVariant
                                : Theme.of(context).colorScheme.onSurface,
                            decoration: occurrence.completed
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                      ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Действия с задачей',
                    icon: Icon(Icons.more_horiz, size: 20),
                    constraints: BoxConstraints(minWidth: 210),
                    onSelected: (action) => _action(context, action),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'edit',
                        child: Text('Изменить задачу'),
                      ),
                      if (!seriesOnly && task.schedule == TaskSchedule.week)
                        PopupMenuItem(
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
                        PopupMenuItem(
                          value: 'note',
                          child: Text('Открыть заметку'),
                        ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          task.recurrence.frequency == RepeatFrequency.none
                              ? 'Удалить задачу'
                              : 'Удалить всю серию',
                          style: TextStyle(color: Colors.red),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (task.priority != TaskPriority.none ||
                  task.scheduledTime != null ||
                  list != null ||
                  task.recurrence.frequency != RepeatFrequency.none ||
                  task.noteId != null ||
                  (showDate && occurrence.date != null))
                Padding(
                  padding: EdgeInsets.only(left: 16, right: 12),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (task.priority != TaskPriority.none)
                        Text.rich(
                          TextSpan(
                            children: [
                              WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: Icon(
                                  Icons.flag,
                                  size: 13,
                                  color: priorityColor(task.priority, context),
                                ),
                              ),
                              TextSpan(
                                text: ' ${priorityLabel(task.priority)}',
                              ),
                            ],
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: priorityColor(task.priority, context),
                          ),
                        ),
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
                            SizedBox(width: 6),
                            Flexible(
                              child: Tooltip(
                                message: list.name,
                                child: Text(
                                  list.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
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
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                      if (task.recurrence.frequency != RepeatFrequency.none)
                        Tooltip(
                          message: 'Повторяющаяся задача',
                          child: Icon(
                            Icons.repeat,
                            size: 15,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                      if (seriesOnly)
                        Text(
                          'Серия · повторы в плане по дням',
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                      if (task.scheduledTime != null)
                        Text(
                          task.scheduledTime!,
                          style: TextStyle(
                            fontSize: 12,
                            color: PlanivroColors.blue,
                          ),
                        ),
                      if (task.noteId != null && onOpenNote != null)
                        SizedBox(
                          height: 44,
                          child: TextButton.icon(
                            onPressed: () => onOpenNote!(task.noteId!),
                            icon: Icon(Icons.description_outlined, size: 16),
                            label: Text(
                              'Заметка',
                              style: TextStyle(fontSize: 12),
                            ),
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.symmetric(horizontal: 6),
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
