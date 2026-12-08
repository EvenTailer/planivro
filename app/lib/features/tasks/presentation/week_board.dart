import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart';

import '../../../app/workspace/workspace_controller.dart';
import '../../../shared/ui/empty_state.dart';
import '../../../shared/ui/planivro_theme_tokens.dart';
import '../domain/calendar_bounds.dart';
import 'task_card.dart';
import 'week_column_header.dart';
import 'week_overview.dart';
import 'board_backdrop.dart';
import '../../../shared/ui/glass_surface.dart';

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
    this.navigationLeading,
  });
  final WorkspaceController workspace;
  final DateTime week;
  final List<TaskOccurrence> items;
  final ValueChanged<DateTime?> onAdd;
  final bool includeUnscheduled;
  final String query;
  final String? revealTaskId;
  final ValueChanged<String>? onOpenNote;
  final Widget? navigationLeading;

  @override
  State<WeekBoard> createState() => _WeekBoardState();
}

class _WeekBoardState extends State<WeekBoard> {
  final _horizontal = ScrollController();
  final _columns = <String, ScrollController>{};
  String? _revealOccurrenceKey;
  String? _lastRequest;
  String? _positionedWeek;
  double? _viewportWidth;
  bool _overview = false;
  double? _detailedOffset;

  bool get _hasUnscheduled =>
      widget.includeUnscheduled &&
      widget.items.any(
        (item) => item.task.schedule == TaskSchedule.unscheduled,
      );

  double _dayWidth(double viewport) =>
      viewport < 500 ? (viewport - 24).clamp(240.0, 360.0) : 320.0;

  void _showOverview() {
    _detailedOffset = _horizontal.hasClients ? _horizontal.offset : null;
    setState(() => _overview = true);
  }

  void _showDetails({DateTime? day}) {
    setState(() => _overview = false);
    final week = dateKey(widget.week);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _overview || !_horizontal.hasClients) return;
      if (dateKey(widget.week) != week) return;
      final dayWidth = _dayWidth(_horizontal.position.viewportDimension);
      final destination = day == null
          ? _detailedOffset
          : (day.weekday - DateTime.monday + (_hasUnscheduled ? 1 : 0)) *
                (dayWidth + 12);
      if (destination != null) {
        _horizontal.jumpTo(
          destination.clamp(0.0, _horizontal.position.maxScrollExtent),
        );
      }
    });
  }

  @override
  void didUpdateWidget(WeekBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.week != widget.week) _detailedOffset = null;
  }

  void _preserveViewport(double viewport) {
    final previous = _viewportWidth;
    _viewportWidth = viewport;
    if (previous == null || previous == viewport || !_horizontal.hasClients) {
      return;
    }
    final identity = dateKey(widget.week);
    if (_positionedWeek != identity) return;
    // The window's right edge stays fixed while the sidebar releases space.
    // Preserve that board edge, except when the user is anchored at Monday.
    final offset = _horizontal.offset <= .5
        ? 0.0
        : _horizontal.offset + previous - viewport;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          _horizontal.hasClients &&
          _viewportWidth == viewport &&
          _positionedWeek == identity) {
        _horizontal.jumpTo(
          offset.clamp(0.0, _horizontal.position.maxScrollExtent),
        );
      }
    });
  }

  void _positionToday(
    List<DateTime?> days,
    double width,
    double viewport, {
    bool force = false,
  }) {
    final identity = dateKey(widget.week);
    if (!force && _positionedWeek == identity) return;
    _positionedWeek = identity;
    final today = dateOnly(DateTime.now());
    final index = days.indexWhere(
      (day) => day != null && DateUtils.isSameDay(day, today),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_horizontal.hasClients || _positionedWeek != identity) {
        return;
      }
      final offset = index < 0
          ? 0.0
          : index * (width + 12) - (viewport - width) / 2;
      _horizontal.jumpTo(
        offset.clamp(0.0, _horizontal.position.maxScrollExtent),
      );
    });
  }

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

  void _reveal(TaskOccurrence target, int column, double width) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _revealOccurrenceKey != target.key ||
          !_horizontal.hasClients) {
        return;
      }
      final left = column * (width + 12);
      final position = _horizontal.position;
      final right = left + width;
      final offset = left < position.pixels
          ? left
          : right > position.pixels + position.viewportDimension
          ? right - position.viewportDimension
          : position.pixels;
      if ((offset - position.pixels).abs() > .5) {
        _horizontal.jumpTo(offset.clamp(0.0, position.maxScrollExtent));
      }
      void revealCard() {
        if (!mounted || _revealOccurrenceKey != target.key) return;
        final controller =
            _columns[target.date == null
                ? 'unscheduled'
                : '${target.date!.weekday}'];
        if (controller?.hasClients ?? false) controller!.jumpTo(0);
      }

      revealCard();
      WidgetsBinding.instance.addPostFrameCallback((_) => revealCard());
    });
  }

  void _scroll(double offset) {
    if (!_horizontal.hasClients) return;
    final position = offset.clamp(0.0, _horizontal.position.maxScrollExtent);
    if (MediaQuery.disableAnimationsOf(context)) {
      _horizontal.jumpTo(position);
    } else {
      _horizontal.animateTo(
        position,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_overview) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextButton.icon(
            onPressed: _showDetails,
            icon: const Icon(Icons.zoom_in_map_rounded, size: 18),
            label: const Text('Обычный вид'),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: WeekOverview(
              days: supportedWeekDays(widget.week),
              items: widget.items,
              onOpenDay: (day) => _showDetails(day: day),
              onMove: _move,
            ),
          ),
        ],
      );
    }
    final unscheduled = _hasUnscheduled;
    final days = <DateTime?>[
      if (unscheduled) null,
      ...supportedWeekDays(widget.week),
    ];
    return LayoutBuilder(
      builder: (context, bounds) {
        final width = _dayWidth(bounds.maxWidth);
        final textFits = MediaQuery.textScalerOf(context).scale(14) <= 18;
        final overflow =
            width * days.length + (days.length - 1) * 12 > bounds.maxWidth + 1;
        int columnOf(TaskOccurrence item) {
          if (item.isWeekTask) return -1;
          if (item.date == null) return unscheduled ? 0 : -1;
          return days.indexWhere(
            (day) => day != null && DateUtils.isSameDay(day, item.date),
          );
        }

        final candidates = widget.items
            .where((item) => columnOf(item) >= 0)
            .toList();
        final search = widget.query.trim();
        final target = search.isNotEmpty
            ? candidates.firstOrNull
            : candidates
                  .where((item) => item.task.id == widget.revealTaskId)
                  .firstOrNull;
        final request = target == null
            ? null
            : '${widget.week}/$search/${target.key}/${widget.revealTaskId}';
        _revealOccurrenceKey = target?.key;
        if (request != null && request != _lastRequest) {
          _positionedWeek = dateKey(widget.week);
          _reveal(target!, columnOf(target), width);
        }
        if (target == null && search.isEmpty) {
          _preserveViewport(bounds.maxWidth);
          _positionToday(days, width, bounds.maxWidth);
        }
        _lastRequest = request;
        final board = Listener(
          onPointerSignal: (event) {
            if (overflow &&
                event is PointerScrollEvent &&
                _horizontal.hasClients) {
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
              thumbVisibility: overflow,
              trackVisibility: overflow,
              scrollbarOrientation: ScrollbarOrientation.bottom,
              child: ListView.separated(
                controller: _horizontal,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(bottom: 16),
                itemCount: days.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final date = days[index];
                  final items = widget.items
                      .where(
                        (item) => date == null
                            ? item.task.schedule == TaskSchedule.unscheduled
                            : item.task.schedule == TaskSchedule.day &&
                                  DateUtils.isSameDay(item.date, date),
                      )
                      .toList();
                  final targetIndex = items.indexWhere(
                    (item) => item.key == _revealOccurrenceKey,
                  );
                  if (targetIndex > 0) {
                    items.insert(0, items.removeAt(targetIndex));
                  }
                  return SizedBox(
                    key: ValueKey(
                      date == null
                          ? 'board-unscheduled'
                          : 'board-${dateKey(date)}',
                    ),
                    width: width,
                    child: _column(context, date, items),
                  );
                },
              ),
            ),
          ),
        );
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  if (bounds.maxWidth < 600 && textFits)
                    ?widget.navigationLeading,
                  const Spacer(),
                  if (textFits)
                    TextButton(
                      onPressed: _showOverview,
                      child: const Text('Вся неделя'),
                    )
                  else
                    IconButton(
                      tooltip: 'Вся неделя',
                      onPressed: _showOverview,
                      icon: const Icon(Icons.zoom_out_map_rounded),
                    ),
                  if (overflow &&
                      bounds.maxWidth >= 360 &&
                      days.any(
                        (day) =>
                            day != null &&
                            DateUtils.isSameDay(day, DateTime.now()),
                      ))
                    IconButton(
                      tooltip: 'К сегодняшнему дню',
                      onPressed: () => _positionToday(
                        days,
                        width,
                        bounds.maxWidth,
                        force: true,
                      ),
                      icon: const Icon(Icons.my_location_rounded, size: 18),
                    ),
                  if (overflow && bounds.maxWidth >= 400 && textFits)
                    TextButton(
                      onPressed: () =>
                          _scroll(_horizontal.position.maxScrollExtent),
                      child: const Text('К выходным'),
                    ),
                  if (overflow)
                    IconButton(
                      tooltip: 'Прокрутить доску влево',
                      onPressed: () => _scroll(_horizontal.offset - width - 12),
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                  if (overflow)
                    IconButton(
                      tooltip: 'Прокрутить доску вправо',
                      onPressed: () => _scroll(_horizontal.offset + width + 12),
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                ],
              ),
            ),
            Expanded(child: BoardBackdrop(child: board)),
          ],
        );
      },
    );
  }

  Future<void> _move(TaskOccurrence item, DateTime? date) async {
    if (date == null
        ? item.date == null
        : DateUtils.isSameDay(item.date, date)) {
      return;
    }
    try {
      await widget.workspace.moveOccurrence(item, date);
    } catch (error) {
      if (mounted) showFailure(context, error);
    }
  }

  Widget _column(
    BuildContext context,
    DateTime? date,
    List<TaskOccurrence> items,
  ) => DragTarget<TaskOccurrence>(
    onWillAcceptWithDetails: (details) =>
        date != null || !details.data.task.repeats,
    onAcceptWithDetails: (details) => _move(details.data, date),
    builder: (context, candidates, _) => GlassSurface(
      enabled: PlanivroThemeTokens.of(context).glass,
      radius: 20,
      showBorder: false,
      child: AnimatedContainer(
        duration:
            MediaQuery.disableAnimationsOf(context) ||
                !PlanivroThemeTokens.of(context).motionEnabled
            ? Duration.zero
            : const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          color: candidates.isNotEmpty
              ? Theme.of(context).colorScheme.primaryContainer
              : PlanivroThemeTokens.of(context).columnSurface.withValues(
                  alpha: PlanivroThemeTokens.of(context).imageAsset == null
                      ? 1
                      : PlanivroThemeTokens.of(context).glass
                      ? .48
                      : .86,
                ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              key: ValueKey(
                date == null
                    ? 'day-header-unscheduled'
                    : 'day-header-${dateKey(date)}',
              ),
              decoration: BoxDecoration(
                color: date != null && DateUtils.isSameDay(date, DateTime.now())
                    ? PlanivroThemeTokens.of(context).softAccent
                    : PlanivroThemeTokens.of(context).glass
                    ? Theme.of(context).colorScheme.surface
                          .withValues(alpha: .8)
                    : Colors.transparent,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(14),
                ),
              ),
              child: WeekColumnHeader(
                date: date,
                weekly: false,
                count: items.length,
                onAdd: date == null ? null : () => widget.onAdd(date),
              ),
            ),
            Expanded(
              child: ListView.separated(
                controller: _columns.putIfAbsent(
                  date == null ? 'unscheduled' : '${date.weekday}',
                  ScrollController.new,
                ),
                padding: const EdgeInsets.fromLTRB(10, 16, 10, 88),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final card = _card(items[index]);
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
    ),
  );
}
