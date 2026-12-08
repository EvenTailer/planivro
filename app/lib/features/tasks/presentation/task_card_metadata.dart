import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../lists/domain/task_list.dart';
import '../domain/task_models.dart';
import 'task_priority_ui.dart';

class TaskCardMetadata extends StatelessWidget {
  const TaskCardMetadata({
    super.key,
    required this.occurrence,
    required this.ink,
    this.list,
    this.showDate = false,
    this.seriesOnly = false,
    this.dense = false,
    this.onOpenNote,
  });
  final TaskOccurrence occurrence;
  final Color ink;
  final TaskList? list;
  final bool showDate;
  final bool seriesOnly;
  final bool dense;
  final ValueChanged<String>? onOpenNote;

  @override
  Widget build(BuildContext context) {
    final task = occurrence.task;
    final style = TextStyle(fontSize: 12, height: 1.5, color: ink);
    return DefaultTextStyle.merge(
      style: style,
      child: IconTheme(
        data: IconThemeData(color: ink, size: 14),
        child: Wrap(
          spacing: dense ? 6 : 10,
          runSpacing: dense ? 4 : 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (task.priority != TaskPriority.none)
              if (dense)
                Tooltip(
                  message: '${priorityLabel(task.priority)} приоритет',
                  child: Icon(
                    priorityIcon(task.priority),
                    color: priorityColor(task.priority, context),
                  ),
                )
              else
                PriorityBadge(task.priority),
            if (list != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: Color(list!.color),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Tooltip(
                      message: list!.name,
                      child: Text(
                        list!.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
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
              ),
            if (task.repeats)
              Tooltip(
                message: 'Повторяющаяся задача',
                child: Icon(Icons.repeat_rounded, size: 16, color: ink),
              ),
            if (seriesOnly) const Text('Серия · повторы в плане по дням'),
            if (task.scheduledTime != null)
              Text.rich(
                TextSpan(
                  children: [
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Icon(Icons.schedule_rounded, size: 14, color: ink),
                    ),
                    TextSpan(text: ' ${task.scheduledTime}'),
                  ],
                ),
              ),
            if (!dense && task.noteId != null && onOpenNote != null)
              TextButton.icon(
                onPressed: () => onOpenNote!(task.noteId!),
                style: TextButton.styleFrom(
                  foregroundColor: ink,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
                icon: const Icon(Icons.description_outlined, size: 16),
                label: const Text('Заметка', style: TextStyle(fontSize: 12)),
              ),
          ],
        ),
      ),
    );
  }
}
