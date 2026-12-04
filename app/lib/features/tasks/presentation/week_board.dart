import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:intl/intl.dart';

import '../../../shared/ui/planivro_colors.dart';
import '../../../core/database/workspace_controller.dart';
import '../../../shared/ui/empty_state.dart';
import 'task_card.dart';

class WeekBoard extends StatefulWidget {
  const WeekBoard({
    super.key,
    required this.workspace,
    required this.week,
    required this.items,
    required this.onAdd,
    this.includeUnscheduled = false,
    this.query = '',
    this.revealTaskId,
    this.onOpenNote,
  });
  final WorkspaceController workspace;
  final DateTime week;
  final List<TaskOccurrence> items;
  final ValueChanged<DateTime?> onAdd;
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
  DateTime get _today => dateOnly(DateTime.now());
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
          _columns[target.date == null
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
    final withUnscheduled = widget.includeUnscheduled;
    final count = withUnscheduled ? 8 : 7;
    return LayoutBuilder(
      builder: (context, bounds) {
        final width = ((bounds.maxWidth - (count - 1) * 12) / count).clamp(
          220.0,
          double.infinity,
        );
        final query = widget.query.trim();
        final candidates = items
            .where((item) => item.task.schedule != TaskSchedule.week)
            .toList();
        int columnOf(TaskOccurrence item) => item.date == null
            ? 0
            : item.date!.weekday - 1 + (withUnscheduled ? 1 : 0);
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
                padding: const EdgeInsets.only(bottom: 20),
                itemCount: count,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final DateTime? date = withUnscheduled && index == 0
                      ? null
                      : addCalendarDays(
                          widget.week,
                          index - (withUnscheduled ? 1 : 0),
                        );
                  final dayItems = items
                      .where(
                        (item) => date == null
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
                      date == null
                          ? 'board-unscheduled'
                          : 'board-${dateKey(date)}',
                    ),
                    width: width,
                    child: _boardColumn(context, date, dayItems),
                  );
                },
              ),
            ),
          ),
        );
        return Column(
          children: [
            if (width * count + (count - 1) * 12 > bounds.maxWidth + 1)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'Остальные дни — прокрутите доску в сторону',
                  style: TextStyle(fontSize: 12, color: PlanivroColors.muted),
                ),
              ),
            Expanded(child: board),
          ],
        );
      },
    );
  }

  Widget _boardColumn(
    BuildContext context,
    DateTime? date,
    List<TaskOccurrence> items,
  ) => DragTarget<TaskOccurrence>(
    onWillAcceptWithDetails: (details) =>
        date != null || !details.data.task.repeats,
    onAcceptWithDetails: (details) async {
      try {
        await widget.workspace.moveOccurrence(details.data, date);
      } catch (error) {
        if (context.mounted) showFailure(context, error);
      }
    },
    builder: (context, candidates, rejected) => AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        color: candidates.isNotEmpty
            ? const Color(0xFFEAF0FF)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (date != null)
            _dayHeading(date, items.length)
          else
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Без даты',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  '${items.length}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: PlanivroColors.muted,
                  ),
                ),
                _addToColumn(null),
              ],
            ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.separated(
              controller: _columns.putIfAbsent(
                date == null ? 'unscheduled' : '${date.weekday}',
                ScrollController.new,
              ),
              padding: const EdgeInsets.all(2),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final card = KeyedSubtree(
                  key: items[index].key == _revealOccurrenceKey
                      ? _revealKey
                      : null,
                  child: _card(items[index]),
                );
                return LongPressDraggable<TaskOccurrence>(
                  data: items[index],
                  delay: const Duration(milliseconds: 220),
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

  Widget _addToColumn(DateTime? date) => IconButton(
    key: ValueKey(date == null ? 'add-unscheduled' : 'add-${dateKey(date)}'),
    tooltip: date == null
        ? 'Добавить задачу без даты'
        : 'Добавить на ${DateFormat('d MMMM', 'ru').format(date)}',
    onPressed: () => widget.onAdd(date),
    icon: const Icon(Icons.add, size: 20),
  );
  Widget _dayHeading(DateTime date, int count) {
    final today = DateUtils.isSameDay(date, _today);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 44,
            decoration: BoxDecoration(
              color: today ? PlanivroColors.blue : Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Text(
              '${date.day}',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: today ? Colors.white : PlanivroColors.ink,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat('EEEE', 'ru').format(date),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  today ? 'Сегодня' : DateFormat('MMMM', 'ru').format(date),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: today ? PlanivroColors.blue : PlanivroColors.muted,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '$count',
            style: const TextStyle(fontSize: 13, color: PlanivroColors.muted),
          ),
          _addToColumn(date),
        ],
      ),
    );
  }
}
