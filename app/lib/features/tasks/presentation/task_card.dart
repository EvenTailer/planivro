import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../app/workspace/workspace_controller.dart';
import '../../../shared/ui/empty_state.dart';
import '../../../shared/ui/planivro_theme_tokens.dart';
import '../domain/calendar_bounds.dart';
import 'task_card_metadata.dart';
import 'task_checklist.dart';
import 'task_dialog.dart';

class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.occurrence,
    required this.workspace,
    this.onOpenNote,
    this.showDate = false,
    this.seriesOnly = false,
    this.dense = false,
    this.dragHandle,
  });
  final TaskOccurrence occurrence;
  final WorkspaceController workspace;
  final ValueChanged<String>? onOpenNote;
  final bool showDate;
  final bool seriesOnly;
  final bool dense;
  final Widget? dragHandle;

  Future<void> _subtask(BuildContext context) => showTaskDialog(
    context,
    workspace,
    task: occurrence.task,
    focusSubtask: true,
  );

  @override
  Widget build(BuildContext context) {
    final task = occurrence.task;
    final tokens = PlanivroThemeTokens.of(context);
    final list = workspace.lists
        .where((list) => list.id == task.listId)
        .firstOrNull;
    final index = list == null ? 3 : workspace.lists.indexOf(list);
    final completed = occurrence.completed && !seriesOnly;
    final scheme = Theme.of(context).colorScheme;
    final ink = tokens.taskInk;
    final headerInk = completed ? tokens.softCompletionInk : ink;
    final compact = MediaQuery.sizeOf(context).width < 650;
    return Material(
      key: ValueKey('task-card-${task.id}'),
      color: tokens.taskSurface.withValues(alpha: tokens.glass ? .88 : .94),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(
          dense
              ? 10
              : tokens.glass
              ? 20
              : 14,
        ),
        side: BorderSide(
          color: tokens.glass
              ? scheme.onSurface.withValues(alpha: .12)
              : scheme.outlineVariant.withValues(alpha: .7),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            key: ValueKey('task-status-${task.id}'),
            padding: EdgeInsets.symmetric(horizontal: dense ? 0 : 4),
            decoration: BoxDecoration(
              color: completed
                  ? tokens.softCompletion
                  : tokens.cardSurface(index).withValues(alpha: .65),
              border: Border(
                bottom: BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: .4),
                ),
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: dense
                      ? 36
                      : compact
                      ? 48
                      : 40,
                  height: dense
                      ? 44
                      : compact
                      ? 48
                      : 40,
                  child: seriesOnly
                      ? Tooltip(
                          message: 'Серия. Отмечайте повторы в «Сегодня» или «Неделя».',
                          child: Icon(
                            Icons.repeat_rounded,
                            size: 20,
                            color: headerInk,
                          ),
                        )
                      : Checkbox(
                          activeColor: headerInk,
                          checkColor: completed ? tokens.taskSurface : null,
                          shape: const CircleBorder(),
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
                if (dense)
                  const Spacer()
                else
                  Expanded(
                    child: Text(
                      completed
                          ? 'Выполнено'
                          : seriesOnly
                          ? 'Серия'
                          : 'В работе',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: headerInk,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                if (!dense) ?dragHandle,
                SizedBox(
                  width: dense
                      ? 36
                      : compact
                      ? 48
                      : 36,
                  height: dense
                      ? 44
                      : compact
                      ? 48
                      : 40,
                  child: Semantics(
                    label: 'Действия с задачей',
                    child: PopupMenuButton<String>(
                      key: const ValueKey('task-actions'),
                      padding: EdgeInsets.zero,
                      tooltip: '',
                      icon: Icon(
                        Icons.more_horiz_rounded,
                        size: 20,
                        color: headerInk,
                      ),
                      constraints: const BoxConstraints(minWidth: 230),
                      onSelected: (action) => _action(context, action),
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Text('Изменить задачу'),
                        ),
                        const PopupMenuItem(
                          value: 'subtask',
                          child: Text('Добавить подзадачу'),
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
                        if (!seriesOnly && occurrence.originalDate != null)
                          PopupMenuItem(
                            value: 'delete-occurrence',
                            child: Text(
                              'Удалить задачу на эту дату',
                              style: TextStyle(color: scheme.error),
                            ),
                          ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text(
                            task.repeats
                                ? 'Удалить всю серию'
                                : 'Удалить задачу',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: dense
                ? const EdgeInsets.all(8)
                : const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Tooltip(
                  message: task.title,
                  child: Text(
                    task.title,
                    maxLines: dense ? 3 : 4,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: dense ? 13 : 15,
                      fontWeight: dense ? FontWeight.w600 : FontWeight.w500,
                      height: dense ? 1.3 : 1.5,
                      color: ink,
                      decoration: occurrence.completed
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                ),
                SizedBox(height: dense ? 5 : 14),
                TaskCardMetadata(
                  occurrence: occurrence,
                  ink: ink,
                  list: list,
                  showDate: showDate,
                  seriesOnly: seriesOnly,
                  onOpenNote: onOpenNote,
                  dense: dense,
                ),
                if (occurrence.subtasks.isNotEmpty)
                  TaskChecklist(
                    key: ValueKey('checklist-${occurrence.key}'),
                    items: occurrence.subtasks,
                    ink: ink,
                    seriesOnly: seriesOnly,
                    dense: dense,
                    onAdd: () => _subtask(context),
                    onToggle: (item) async {
                      try {
                        await workspace.toggleSubtask(occurrence, item.id);
                      } catch (error) {
                        if (context.mounted) showFailure(context, error);
                      }
                    },
                  ),
              ],
            ),
          ),
          if (dense && dragHandle != null)
            Align(alignment: Alignment.centerRight, child: dragHandle),
        ],
      ),
    );
  }

  Future<void> _action(BuildContext context, String action) async {
    if (action == 'edit' || action == 'subtask') {
      await showTaskDialog(
        context,
        workspace,
        task: occurrence.task,
        focusSubtask: action == 'subtask',
      );
      return;
    }
    if (action == 'note') {
      onOpenNote?.call(occurrence.task.noteId!);
      return;
    }
    if (action == 'move' || action == 'assign') {
      final date = await showDatePicker(
        context: context,
        helpText: occurrence.originalDate != null
            ? 'Куда перенести этот повтор?'
            : 'Куда перенести задачу?',
        confirmText: 'Перенести',
        initialDate: clampToSupportedDate(occurrence.date ?? DateTime.now()),
        firstDate: firstSupportedDate,
        lastDate: lastSupportedDate,
      );
      if (date != null && context.mounted) {
        try {
          final weekly =
              action == 'move' && occurrence.task.schedule == TaskSchedule.week;
          final destination = weekly ? weekStart(date) : date;
          if (!DateUtils.isSameDay(destination, occurrence.date) ||
              action == 'assign') {
            await workspace.moveOccurrence(
              occurrence,
              date,
              assignDay: action == 'assign',
            );
            if (context.mounted) {
              final label = DateFormat('d MMMM', 'ru').format(destination);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    weekly
                        ? 'Перенесено на неделю с $label'
                        : 'Перенесено на $label',
                  ),
                ),
              );
            }
          }
        } catch (error) {
          if (context.mounted) showFailure(context, error);
        }
      }
      return;
    }
    final single = action == 'delete-occurrence';
    if ((single || action == 'delete') &&
        context.mounted &&
        await confirmDelete(
          context,
          title: single
              ? 'Удалить только эту задачу?'
              : occurrence.task.repeats
              ? 'Удалить всю серию?'
              : 'Удалить задачу?',
          message: single
              ? 'Задача на ${DateFormat('d MMMM', 'ru').format(occurrence.date!)} будет удалена. Повторы в другие даты сохранятся.'
              : occurrence.task.repeats
              ? 'Будет удалена вся серия, включая все её повторы.'
              : 'Задача будет удалена.',
        )) {
      try {
        if (single) {
          await workspace.deleteOccurrence(occurrence);
        } else {
          await workspace.deleteTask(occurrence.task.id);
        }
      } catch (error) {
        if (context.mounted) showFailure(context, error);
      }
    }
  }
}
