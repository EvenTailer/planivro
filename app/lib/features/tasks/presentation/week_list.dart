import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../shared/ui/planivro_colors.dart';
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
    this.onOpenNote,
    this.query = '',
    this.revealTaskId,
  });
  final WorkspaceController workspace;
  final DateTime week;
  final List<TaskOccurrence> items;
  final ValueChanged<DateTime> onAdd;
  final ValueChanged<String>? onOpenNote;
  final String query;
  final String? revealTaskId;

  @override
  State<WeekList> createState() => _WeekListState();
}

class _WeekListState extends State<WeekList> {
  final _target = GlobalKey();
  String? _revealedRequest;

  @override
  Widget build(BuildContext context) {
    final days = supportedWeekDays(widget.week)
        .where(
          (day) =>
              widget.query.trim().isEmpty ||
              widget.items.any(
                (item) =>
                    item.task.schedule == TaskSchedule.day &&
                    DateUtils.isSameDay(item.date, day),
              ),
        )
        .toList();
    if (days.isEmpty) {
      if (widget.items.any((item) => item.task.schedule == TaskSchedule.week)) {
        return const Center(
          child: Text(
            'Совпадения — в задачах на неделю выше',
            style: TextStyle(color: PlanivroColors.muted),
          ),
        );
      }
      return const EmptyState(
        icon: Icons.search,
        title: 'Ничего не найдено',
        message: 'Попробуйте другое название или другую неделю.',
      );
    }
    final matches =
        widget.items
            .where(
              (item) =>
                  item.task.schedule == TaskSchedule.day &&
                  item.date != null &&
                  isSupportedDate(item.date!) &&
                  (widget.query.trim().isNotEmpty ||
                      item.task.id == widget.revealTaskId),
            )
            .toList()
          ..sort((a, b) => a.date!.compareTo(b.date!));
    final target = matches.firstOrNull;
    final centerDay = target?.date ?? days.first;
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
      center: ValueKey('week-list-${dateKey(centerDay)}'),
      slivers: [for (final day in days) ..._day(day, centerDay, target)],
    );
  }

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
        child: Row(
          children: [
            Expanded(
              child: Text(
                DateFormat('EEEE, d MMMM', 'ru').format(day),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () => widget.onAdd(day),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Добавить'),
            ),
          ],
        ),
      ),
      if (ordered.isEmpty)
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: 4, bottom: 8),
            child: Text(
              'Пока без задач',
              style: TextStyle(color: PlanivroColors.muted, fontSize: 13),
            ),
          ),
        ),
      SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) => Padding(
            key: ordered[index].key == target?.key ? _target : null,
            padding: const EdgeInsets.only(bottom: 8),
            child: TaskCard(
              occurrence: ordered[index],
              workspace: widget.workspace,
              onOpenNote: widget.onOpenNote,
            ),
          ),
          childCount: ordered.length,
        ),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 20)),
    ];
  }
}
