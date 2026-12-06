import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart';

import 'week_column_header.dart';

import '../../../app/workspace/workspace_controller.dart';
import '../../../shared/ui/empty_state.dart';
import '../domain/calendar_bounds.dart';
import 'task_card.dart';

class WeekBoard extends StatefulWidget {
  const WeekBoard({
    super.key,
    required this.workspace,
    required this.week,
    required this.items,
    required this.onAdd,
    this.onAddWeekly,
    this.includeUnscheduled = false,
    this.query = '',
    this.revealTaskId,
    this.onOpenNote,
  });
  final WorkspaceController workspace;
  final DateTime week;
  final List<TaskOccurrence> items;
  final ValueChanged<DateTime?> onAdd;
  final VoidCallback? onAddWeekly;
  final bool includeUnscheduled;
  final String query;
  final String? revealTaskId;
  final ValueChanged<String>? onOpenNote;
  @override
  State<WeekBoard> createState() => _WeekBoardState();
}

class _WeekBoardState extends State<WeekBoard> {
  final _horizontal = ScrollController();
  final _columns = <String, ScrollController>{};
  final _revealKey = GlobalKey();
  String? _revealOccurrenceKey;
  String _revealedSearch = '';
  DateTime? _lastSearchWeek;
  String? _lastRevealedTask;
  DateTime? _lastRevealedWeek;

  @override
  void dispose() {
    _horizontal.dispose();
    for (final controller in _columns.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Widget _card(TaskOccurrence item) => TaskCard(
    occurrence: item,
    workspace: widget.workspace,
    onOpenNote: widget.onOpenNote,
  );

  void _scheduleReveal(TaskOccurrence target, int column, double width) {
    void revealVertical() {
      if (!mounted || _revealOccurrenceKey != target.key) return;
      final controller =
          _columns[target.task.schedule == TaskSchedule.week
              ? 'weekly'
              : target.date == null
              ? 'unscheduled'
              : '${target.date!.weekday}'];
      if (controller?.hasClients ?? false) controller!.jumpTo(0);
      final targetContext = _revealKey.currentContext;
      if (targetContext != null) {
        Scrollable.ensureVisible(targetContext, alignment: 0);
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _revealOccurrenceKey != target.key ||
          !_horizontal.hasClients) {
        return;
      }
      _horizontal.jumpTo(
        (column * (width + 12)).clamp(
          0.0,
          _horizontal.position.maxScrollExtent,
        ),
      );
      revealVertical();
      WidgetsBinding.instance.addPostFrameCallback((_) => revealVertical());
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final withUnscheduled =
        widget.includeUnscheduled &&
        items.any((item) => item.task.schedule == TaskSchedule.unscheduled);
    final withWeekly = items.any((item) => item.isWeekTask);
    final days = <DateTime?>[
      if (withWeekly) null,
      if (withUnscheduled) null,
      ...supportedWeekDays(widget.week),
    ];
    final count = days.length;
    return LayoutBuilder(
      builder: (context, bounds) {
        final width = ((bounds.maxWidth - (count - 1) * 12) / count).clamp(
          216.0,
          double.infinity,
        );
        final query = widget.query.trim();
        int columnOf(TaskOccurrence item) {
          if (item.isWeekTask) return withWeekly ? 0 : -1;
          if (item.date == null) {
            return withUnscheduled ? (withWeekly ? 1 : 0) : -1;
          }
          return days.indexWhere(
            (date) => date != null && DateUtils.isSameDay(date, item.date),
          );
        }

        final candidates = items.where((item) => columnOf(item) >= 0).toList();
        TaskOccurrence? reveal;
        var shouldReveal = false;
        if (query.isNotEmpty) {
          if (candidates.isNotEmpty) {
            final firstColumn = candidates
                .map(columnOf)
                .reduce((a, b) => a < b ? a : b);
            reveal = candidates.firstWhere(
              (item) => columnOf(item) == firstColumn,
            );
          }
          shouldReveal =
              query != _revealedSearch || _lastSearchWeek != widget.week;
          if (reveal != null) {
            _revealedSearch = query;
            _lastSearchWeek = widget.week;
          }
        } else {
          _revealedSearch = '';
          _lastSearchWeek = null;
          reveal = candidates
              .where((item) => item.task.id == widget.revealTaskId)
              .firstOrNull;
          shouldReveal =
              reveal != null &&
              (_lastRevealedTask != reveal.task.id ||
                  _lastRevealedWeek != widget.week);
          if (reveal != null) {
            _lastRevealedTask = reveal.task.id;
            _lastRevealedWeek = widget.week;
          }
        }
        _revealOccurrenceKey = reveal?.key;
        if (reveal != null && shouldReveal) {
          _scheduleReveal(reveal, columnOf(reveal), width);
        }
        final board = Listener(
          onPointerSignal: (event) {
            if (event is PointerScrollEvent &&
                _horizontal.hasClients &&
                _horizontal.position.maxScrollExtent > 0) {
              GestureBinding.instance.pointerSignalResolver.register(event, (
                signal,
              ) {
                final wheel = signal as PointerScrollEvent;
                _horizontal.position.pointerScroll(
                  wheel.scrollDelta.dx == 0
                      ? wheel.scrollDelta.dy
                      : wheel.scrollDelta.dx,
                );
              });
            }
          },
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(
              dragDevices: {
                PointerDeviceKind.touch,
                PointerDeviceKind.mouse,
                PointerDeviceKind.trackpad,
                PointerDeviceKind.stylus,
              },
            ),
            child: Scrollbar(
              controller: _horizontal,
              thumbVisibility: true,
              trackVisibility: true,
              scrollbarOrientation: ScrollbarOrientation.bottom,
              child: ListView.separated(
                controller: _horizontal,
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.only(bottom: 20),
                itemCount: count,
                separatorBuilder: (_, _) => SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final date = days[index];
                  final weekly = withWeekly && index == 0;
                  final dayItems = items
                      .where(
                        (item) => weekly
                            ? item.isWeekTask
                            : date == null
                            ? item.task.schedule == TaskSchedule.unscheduled
                            : item.task.schedule == TaskSchedule.day &&
                                  DateUtils.isSameDay(item.date, date),
                      )
                      .toList();
                  final target = dayItems.indexWhere(
                    (item) => item.key == _revealOccurrenceKey,
                  );
                  if (target > 0) dayItems.insert(0, dayItems.removeAt(target));
                  return SizedBox(
                    key: ValueKey(
                      weekly
                          ? 'board-weekly'
                          : date == null
                          ? 'board-unscheduled'
                          : 'board-${dateKey(date)}',
                    ),
                    width: width,
                    child: _boardColumn(
                      context,
                      date,
                      dayItems,
                      weekly: weekly,
                    ),
                  );
                },
              ),
            ),
          ),
        );
        return Column(
          children: [
            if (!withWeekly && widget.onAddWeekly != null)
              Align(
                alignment: Alignment.centerLeft,
                child: DragTarget<TaskOccurrence>(
                  key: const ValueKey('board-weekly'),
                  onWillAcceptWithDetails: (details) =>
                      !details.data.task.repeats,
                  onAcceptWithDetails: (details) =>
                      _move(details.data, null, true),
                  builder: (context, candidates, _) => TextButton.icon(
                    key: const ValueKey('add-weekly'),
                    onPressed: widget.onAddWeekly,
                    style: TextButton.styleFrom(
                      backgroundColor: candidates.isEmpty
                          ? Colors.transparent
                          : Theme.of(context).colorScheme.primaryContainer,
                    ),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('На неделю'),
                  ),
                ),
              ),

            if (width * count + (count - 1) * 12 > bounds.maxWidth + 1)
              Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'Остальные дни — прокрутите доску в сторону',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            Expanded(child: board),
          ],
        );
      },
    );
  }

  Future<void> _move(TaskOccurrence item, DateTime? date, bool weekly) async {
    try {
      final task = item.task;
      if (weekly) {
        await widget.workspace.saveTask(
          task.copyWith(
            schedule: TaskSchedule.week,
            plannedDate: widget.week,
            clearTime: true,
            clearReminder: true,
          ),
        );
      } else if (task.schedule == TaskSchedule.week && date != null) {
        await widget.workspace.saveTask(
          task.copyWith(schedule: TaskSchedule.day, plannedDate: date),
        );
      } else {
        await widget.workspace.moveOccurrence(item, date);
      }
    } catch (error) {
      if (mounted) showFailure(context, error);
    }
  }

  Widget _boardColumn(
    BuildContext context,
    DateTime? date,
    List<TaskOccurrence> items, {
    bool weekly = false,
  }) => DragTarget<TaskOccurrence>(
    onWillAcceptWithDetails: (details) => weekly
        ? !details.data.task.repeats
        : date != null || !details.data.task.repeats,
    onAcceptWithDetails: (details) => _move(details.data, date, weekly),
    builder: (context, candidates, rejected) => AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : Duration(milliseconds: 160),
      decoration: BoxDecoration(
        color: candidates.isNotEmpty
            ? Theme.of(context).colorScheme.primaryContainer
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WeekColumnHeader(
            date: date,
            weekly: weekly,
            count: items.length,
            onAdd: weekly ? widget.onAddWeekly : () => widget.onAdd(date),
          ),
          SizedBox(height: 12),
          Expanded(
            child: ListView.separated(
              controller: _columns.putIfAbsent(
                weekly
                    ? 'weekly'
                    : date == null
                    ? 'unscheduled'
                    : '${date.weekday}',
                ScrollController.new,
              ),
              padding: EdgeInsets.fromLTRB(4, 2, 4, 88),
              itemCount: items.length,
              separatorBuilder: (_, _) => SizedBox(height: 10),
              itemBuilder: (context, index) {
                final card = KeyedSubtree(
                  key: items[index].key == _revealOccurrenceKey
                      ? _revealKey
                      : null,
                  child: _card(items[index]),
                );
                return LongPressDraggable<TaskOccurrence>(
                  data: items[index],
                  delay: Duration(milliseconds: 220),
                  feedback: Material(
                    color: Colors.transparent,
                    elevation: 6,
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(width: 240, child: _card(items[index])),
                  ),
                  childWhenDragging: Opacity(opacity: .35, child: card),
                  child: card,
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
