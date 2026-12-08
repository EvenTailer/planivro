import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/planivro_theme_tokens.dart';
import '../domain/task_models.dart';
import 'board_backdrop.dart';

class WeekOverview extends StatelessWidget {
  const WeekOverview({
    super.key,
    required this.days,
    required this.items,
    required this.card,
    required this.onAdd,
    required this.onOpenDay,
    required this.onMove,
    this.revealTaskId,
  });

  final List<DateTime?> days;
  final List<TaskOccurrence> items;
  final Widget Function(TaskOccurrence) card;
  final String? revealTaskId;
  final ValueChanged<DateTime?> onAdd;
  final ValueChanged<DateTime> onOpenDay;
  final void Function(TaskOccurrence, DateTime?) onMove;

  static const _gap = 6.0;

  @override
  Widget build(BuildContext context) => BoardBackdrop(
    child: LayoutBuilder(
      builder: (context, bounds) {
        final capacity = ((bounds.maxWidth + _gap) / 86).floor().clamp(
          1,
          days.length,
        );
        final rowCount = (days.length / capacity).ceil();
        final daysPerRow = (days.length / rowCount).ceil();
        final rowHeight = math.max(
          164.0,
          (bounds.maxHeight - (rowCount - 1) * _gap) / rowCount,
        );
        return ListView.separated(
          primary: false,
          padding: EdgeInsets.zero,
          physics:
              rowHeight * rowCount + (rowCount - 1) * _gap <=
                  bounds.maxHeight + .5
              ? const NeverScrollableScrollPhysics()
              : null,
          itemCount: rowCount,
          separatorBuilder: (_, _) => const SizedBox(height: _gap),
          itemBuilder: (context, row) {
            final rowDays = days.skip(row * daysPerRow).take(daysPerRow);
            return SizedBox(
              height: rowHeight,
              child: Row(
                spacing: _gap,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final day in rowDays)
                    Expanded(child: _day(context, day)),
                ],
              ),
            );
          },
        );
      },
    ),
  );

  Widget _day(BuildContext context, DateTime? day) {
    final tokens = PlanivroThemeTokens.of(context);
    final colors = Theme.of(context).colorScheme;
    final today = DateUtils.isSameDay(day, DateTime.now());
    final tasks = items
        .where(
          (item) => !item.isWeekTask && DateUtils.isSameDay(item.date, day),
        )
        .toList();
    final revealed = tasks.indexWhere((item) => item.task.id == revealTaskId);
    if (revealed > 0) tasks.insert(0, tasks.removeAt(revealed));
    final label = day == null
        ? 'Без даты'
        : DateFormat('d MMMM', 'ru').format(day);
    return DragTarget<TaskOccurrence>(
      onWillAcceptWithDetails: (details) =>
          (day != null || !details.data.task.repeats) &&
          !DateUtils.isSameDay(details.data.date, day),
      onAcceptWithDetails: (details) => onMove(details.data, day),
      builder: (context, candidates, _) => Material(
        key: ValueKey(
          day == null ? 'overview-unscheduled' : 'overview-${dateKey(day)}',
        ),
        color: candidates.isNotEmpty
            ? colors.primaryContainer
            : tokens.columnSurface.withValues(
                alpha: tokens.imageAsset == null ? 1 : .76,
              ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: today
                ? colors.primary.withValues(alpha: .55)
                : colors.outlineVariant.withValues(alpha: .45),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: today ? tokens.softAccent : colors.surfaceContainerHigh,
              child: LayoutBuilder(
                builder: (context, bounds) {
                  final wide = bounds.maxWidth >= 140;
                  final ink = today ? tokens.softAccentInk : colors.onSurface;
                  return Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          label:
                              '${today ? 'Сегодня, ' : ''}$label, задач: ${tasks.length}',
                          button: day != null,
                          onTap: day == null ? null : () => onOpenDay(day),
                          excludeSemantics: true,
                          child: InkWell(
                            onTap: day == null ? null : () => onOpenDay(day),
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                wide ? 12 : 6,
                                8,
                                0,
                                8,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    day == null
                                        ? 'Без даты'
                                        : DateFormat(
                                            wide ? 'EEEE' : 'EEE',
                                            'ru',
                                          ).format(day),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 11, color: ink),
                                  ),
                                  if (day != null)
                                    Text(
                                      DateFormat(
                                        wide ? 'd MMM' : 'd',
                                        'ru',
                                      ).format(day),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                        color: ink,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        key: ValueKey(
                          day == null
                              ? 'add-overview-unscheduled'
                              : 'add-overview-${dateKey(day)}',
                        ),
                        tooltip: day == null
                            ? 'Добавить задачу без даты'
                            : 'Добавить на $label',
                        style: IconButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: Size(wide ? 44 : 34, 44),
                          foregroundColor: ink,
                        ),
                        onPressed: () => onAdd(day),
                        icon: const Icon(Icons.add_rounded, size: 18),
                      ),
                    ],
                  );
                },
              ),
            ),
            Expanded(
              child: ListView.separated(
                primary: false,
                padding: const EdgeInsets.fromLTRB(3, 6, 3, 12),
                itemCount: tasks.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (context, index) {
                  final item = tasks[index];
                  final taskCard = card(item);
                  return LongPressDraggable<TaskOccurrence>(
                    key: ValueKey(item.key),
                    data: item,
                    delay: const Duration(milliseconds: 220),
                    feedback: Material(
                      type: MaterialType.transparency,
                      child: SizedBox(width: 176, child: card(item)),
                    ),
                    childWhenDragging: Opacity(opacity: .35, child: taskCard),
                    child: taskCard,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
