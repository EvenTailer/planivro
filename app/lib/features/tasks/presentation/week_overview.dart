import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/task_models.dart';
import 'board_backdrop.dart';

class WeekOverview extends StatelessWidget {
  const WeekOverview({
    super.key,
    required this.days,
    required this.items,
    required this.onOpenDay,
    required this.onMove,
  });

  final List<DateTime> days;
  final List<TaskOccurrence> items;
  final ValueChanged<DateTime> onOpenDay;
  final void Function(TaskOccurrence, DateTime) onMove;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 650;
    return BoardBackdrop(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final day in days)
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: compact ? 1 : 3),
                child: DragTarget<TaskOccurrence>(
                  onWillAcceptWithDetails: (details) =>
                      !DateUtils.isSameDay(details.data.date, day),
                  onAcceptWithDetails: (details) => onMove(details.data, day),
                  builder: (context, candidates, _) {
                    final today = DateUtils.isSameDay(day, DateTime.now());
                    final tasks = items
                        .where(
                          (item) =>
                              !item.isWeekTask &&
                              DateUtils.isSameDay(item.date, day),
                        )
                        .toList();
                    final label = DateFormat('EEEE, d MMMM', 'ru').format(day);
                    return Material(
                      key: ValueKey('overview-${dateKey(day)}'),
                      borderRadius: BorderRadius.circular(12),
                      clipBehavior: Clip.antiAlias,
                      color: candidates.isNotEmpty
                          ? colors.primaryContainer
                          : colors.surface.withValues(alpha: .94),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                            label:
                                'Открыть день, $label, задач: ${tasks.length}',
                            excludeSemantics: true,
                            button: true,
                            child: InkWell(
                              onTap: () => onOpenDay(day),
                              child: ColoredBox(
                                color: today
                                    ? colors.primaryContainer
                                    : colors.surfaceContainerHigh,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Column(
                                      children: [
                                        Text(
                                          DateFormat('EEE', 'ru').format(day),
                                        ),
                                        Text(
                                          '${day.day}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium,
                                        ),
                                        Text('${tasks.length}'),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: ListView.separated(
                              primary: false,
                              padding: EdgeInsets.all(compact ? 2 : 6),
                              itemCount: tasks.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 4),
                              itemBuilder: (context, index) {
                                final item = tasks[index];
                                final title = DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: colors.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Padding(
                                    padding: EdgeInsets.all(compact ? 3 : 6),
                                    child: Text(
                                      item.task.title,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        decoration: item.completed
                                            ? TextDecoration.lineThrough
                                            : null,
                                      ),
                                    ),
                                  ),
                                );
                                return LongPressDraggable<TaskOccurrence>(
                                  data: item,
                                  delay: const Duration(milliseconds: 220),
                                  feedback: Material(
                                    type: MaterialType.transparency,
                                    child: SizedBox(width: 180, child: title),
                                  ),
                                  childWhenDragging: Opacity(
                                    opacity: .35,
                                    child: title,
                                  ),
                                  child: title,
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}
