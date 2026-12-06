import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../app/workspace/workspace_controller.dart';
import '../../../shared/ui/empty_state.dart';
import '../domain/calendar_bounds.dart';
import 'task_card.dart';

class WeekList extends StatefulWidget {
  const WeekList({
    super.key,
    required this.workspace,
    required this.week,
    required this.items,
    required this.onAdd,
    this.onAddWeekly,
    this.onOpenNote,
    this.query = '',
    this.filtering = false,
    this.revealTaskId,
  });
  final WorkspaceController workspace;
  final DateTime week;
  final List<TaskOccurrence> items;
  final ValueChanged<DateTime> onAdd;
  final VoidCallback? onAddWeekly;
  final ValueChanged<String>? onOpenNote;
  final String query;
  final bool filtering;
  final String? revealTaskId;

  @override
  State<WeekList> createState() => _WeekListState();
}

class _WeekListState extends State<WeekList> {
  final _target = GlobalKey();
  String? _revealedRequest;

  @override
  Widget build(BuildContext context) {
    final weekly = widget.items.where((item) => item.isWeekTask).toList();
    final hasQuery = widget.filtering || widget.query.trim().isNotEmpty;
    final weeklyTarget = weekly.indexWhere(
      (item) => item.task.id == widget.revealTaskId,
    );
    if (weeklyTarget > 0) weekly.insert(0, weekly.removeAt(weeklyTarget));
    final includeWeekly = widget.onAddWeekly != null || weekly.isNotEmpty;
    final days = supportedWeekDays(widget.week)
        .where(
          (day) =>
              !hasQuery ||
              widget.items.any(
                (item) =>
                    item.task.schedule == TaskSchedule.day &&
                    DateUtils.isSameDay(item.date, day),
              ),
        )
        .toList();
    if (days.isEmpty && weekly.isEmpty) {
      return EmptyState(
        icon: Icons.search,
        title: 'Ничего не найдено',
        message: 'Попробуйте другое название или другую неделю.',
      );
    }
    final matches = widget.items
        .where(
          (item) =>
              item.task.schedule == TaskSchedule.day &&
              item.date != null &&
              isSupportedDate(item.date!) &&
              (hasQuery || item.task.id == widget.revealTaskId),
        )
        .toList();
    TaskOccurrence? target;
    for (final item in matches) {
      if (target == null || item.date!.isBefore(target.date!)) target = item;
    }
    final centerDay = target?.date ?? days.firstOrNull;
    final centerWeekly =
        includeWeekly &&
        (target == null ||
            (hasQuery && weekly.isNotEmpty) ||
            weekly.any((item) => item.task.id == widget.revealTaskId));
    final request = target == null
        ? null
        : '${widget.week}/${widget.query}/${target.key}';
    if (request != _revealedRequest) {
      _revealedRequest = request;
      if (request != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _revealedRequest != request) return;
          final targetContext = _target.currentContext;
          if (targetContext != null) {
            Scrollable.ensureVisible(targetContext, alignment: 0);
          }
        });
      }
    }
    return CustomScrollView(
      key: ValueKey('${widget.week}/${widget.revealTaskId}/${widget.query}'),
      center: centerWeekly
          ? ValueKey('week-list-weekly')
          : ValueKey('week-list-${dateKey(centerDay!)}'),
      slivers: [
        if (includeWeekly)
          ..._weekly(centerWeekly ? weekly : weekly.reversed.toList()),
        for (final day in days) ..._day(day, centerDay!, target),
      ],
    );
  }

  List<Widget> _weekly(List<TaskOccurrence> items) => [
    SliverToBoxAdapter(
      key: ValueKey('week-list-weekly'),
      child: Row(
        children: [
          Icon(
            Icons.date_range_outlined,
            size: 20,
            color: Theme.of(context).colorScheme.primary,
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'На неделю',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),
          if (widget.onAddWeekly != null)
            TextButton.icon(
              key: ValueKey('add-weekly'),
              onPressed: widget.onAddWeekly,
              icon: Icon(Icons.add, size: 18),
              label: Text('Добавить'),
            ),
        ],
      ),
    ),
    if (items.isEmpty)
      SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: Text(
            'Задачи без конкретного дня',
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    SliverList(
      delegate: SliverChildBuilderDelegate(
        (_, index) => Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: TaskCard(
            occurrence: items[index],
            workspace: widget.workspace,
            onOpenNote: widget.onOpenNote,
          ),
        ),
        childCount: items.length,
      ),
    ),
    SliverToBoxAdapter(child: SizedBox(height: 16)),
  ];

  List<Widget> _day(DateTime day, DateTime centerDay, TaskOccurrence? target) {
    final dayItems = widget.items
        .where(
          (item) =>
              item.task.schedule == TaskSchedule.day &&
              DateUtils.isSameDay(item.date, day),
        )
        .toList();
    final targetIndex = dayItems.indexWhere((item) => item.key == target?.key);
    if (targetIndex > 0) dayItems.insert(0, dayItems.removeAt(targetIndex));
    // Slivers before the center grow upward; reverse data to preserve visual order.
    final ordered = day.isBefore(centerDay)
        ? dayItems.reversed.toList()
        : dayItems;
    return [
      SliverToBoxAdapter(
        key: ValueKey('week-list-${dateKey(day)}'),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface.withValues(alpha: .7),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant
                  .withValues(alpha: .6),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  DateFormat('EEEE, d MMMM', 'ru').format(day),
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 16,
                    color: DateUtils.isSameDay(day, DateTime.now())
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => widget.onAdd(day),
                icon: Icon(Icons.add, size: 18),
                label: Text('Добавить'),
              ),
            ],
          ),
        ),
      ),
      if (ordered.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: 4, bottom: 8),
            child: Text(
              'Пока без задач',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
              ),
            ),
          ),
        ),
      SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) => Padding(
            key: ordered[index].key == target?.key ? _target : null,
            padding: EdgeInsets.only(bottom: 8),
            child: TaskCard(
              occurrence: ordered[index],
              workspace: widget.workspace,
              onOpenNote: widget.onOpenNote,
            ),
          ),
          childCount: ordered.length,
        ),
      ),
      SliverToBoxAdapter(
        child: SizedBox(height: day.weekday == DateTime.sunday ? 88 : 20),
      ),
    ];
  }
}
