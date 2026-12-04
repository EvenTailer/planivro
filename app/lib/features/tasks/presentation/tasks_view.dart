import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart';

import 'package:intl/intl.dart';

import '../../../app/planivro_theme.dart';
import '../../../core/database/workspace_controller.dart';
import '../../../shared/ui/empty_state.dart';
import 'task_card.dart';
import 'task_dialog.dart';
import 'quick_task_composer.dart';

enum TasksViewMode { week, today, all }

class TasksView extends StatefulWidget {
  const TasksView({
    super.key,
    required this.workspace,
    required this.mode,
    this.listId,
    this.search = '',
    this.onOpenNote,
  });
  final WorkspaceController workspace;
  final TasksViewMode mode;
  final String? listId;
  final String search;
  final ValueChanged<String>? onOpenNote;
  @override
  State<TasksView> createState() => _TasksViewState();
}

class _TasksViewState extends State<TasksView> {
  int _weekOffset = 0;
  late bool _board = widget.mode == TasksViewMode.week;
  bool _showCompleted = false;
  String _revealedSearch = '';
  final _horizontal = ScrollController();
  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  DateTime get _monday => addCalendarDays(weekStart(_today), 7 * _weekOffset);
  @override
  void dispose() {
    _horizontal.dispose();
    super.dispose();
  }

  List<TaskOccurrence> _filter(Iterable<TaskOccurrence> source) => source
      .where(
        (item) =>
            (_showCompleted || !item.completed) &&
            (widget.listId == null || item.task.listId == widget.listId) &&
            item.task.title.toLowerCase().contains(
              widget.search.toLowerCase().trim(),
            ),
      )
      .toList();

  @override
  Widget build(BuildContext context) {
    final planning =
        widget.mode == TasksViewMode.week ||
        (widget.mode == TasksViewMode.all && _board);
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, bounds) {
              final content = planning
                  ? _planningView(context)
                  : _ordinaryView(context);
              // Keep day headers usable even with weekly cards and the keyboard.
              final hasWeeklyCards =
                  planning &&
                  _filter(
                    widget.workspace.occurrences(
                      _monday,
                      addCalendarDays(_monday, 6),
                    ),
                  ).any((item) => item.task.schedule == TaskSchedule.week);
              final minimumHeight = planning
                  ? (hasWeeklyCards ? 560.0 : 448.0)
                  : 240.0;
              if (bounds.maxHeight < minimumHeight) {
                return SingleChildScrollView(
                  child: SizedBox(height: minimumHeight, child: content),
                );
              }
              return content;
            },
          ),
        ),
        const SizedBox(height: 12),
        QuickTaskComposer(
          workspace: widget.workspace,
          week: _monday,
          date: widget.mode == TasksViewMode.today ? _today : null,
          listId: widget.listId,
          defaultSchedule: planning
              ? TaskSchedule.week
              : widget.mode == TasksViewMode.today
              ? TaskSchedule.day
              : TaskSchedule.unscheduled,
        ),
      ],
    );
  }

  Widget _planningView(BuildContext context) {
    final end = addCalendarDays(_monday, 6);
    final items = _filter(widget.workspace.occurrences(_monday, end))
        .where(
          (item) =>
              widget.mode == TasksViewMode.all ||
              item.task.schedule != TaskSchedule.unscheduled,
        )
        .toList();
    final weekly = items
        .where((item) => item.task.schedule == TaskSchedule.week)
        .toList();
    final inWeekIds = widget.workspace
        .occurrences(_monday, end)
        .map((item) => item.task.id)
        .toSet();
    final otherDates = _filter(
      widget.workspace.tasks.map(
        (task) => TaskOccurrence(
          task: task,
          date: task.plannedDate,
          completed: task.completed,
          key: task.id,
        ),
      ),
    ).where((item) => !inWeekIds.contains(item.task.id)).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _weekToolbar(context, end),
        if (widget.mode == TasksViewMode.all && otherDates > 0)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _board = false),
              child: Text('На другие даты: $otherDates · показать в списке'),
            ),
          ),
        const SizedBox(height: 16),
        _weeklyTasks(context, weekly),
        const SizedBox(height: 20),
        Expanded(
          child: widget.search.trim().isNotEmpty && items.isEmpty
              ? const EmptyState(
                  icon: Icons.search,
                  title: 'На этой неделе нет совпадений',
                  message: 'Измените запрос или выберите другую неделю.',
                )
              : _board
              ? _weekBoard(context, items)
              : _weekList(context, items),
        ),
      ],
    );
  }

  Widget _weekToolbar(BuildContext context, DateTime end) => LayoutBuilder(
    builder: (context, bounds) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Предыдущая неделя',
              onPressed: () => setState(() => _weekOffset--),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                '${DateFormat('d MMM', 'ru').format(_monday)} — ${DateFormat('d MMM yyyy', 'ru').format(end)}',
                textAlign: TextAlign.center,
                maxLines: 2,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Следующая неделя',
              onPressed: () => setState(() => _weekOffset++),
              icon: const Icon(Icons.chevron_right),
            ),
            if (bounds.maxWidth > 560)
              TextButton(
                onPressed: () => setState(() => _weekOffset = 0),
                child: const Text('Эта неделя'),
              ),
          ],
        ),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [_viewSwitch(), _completedSwitch()],
        ),
      ],
    ),
  );

  Widget _viewSwitch() => SegmentedButton<bool>(
    showSelectedIcon: false,
    segments: const [
      ButtonSegment(
        value: true,
        label: Text('Канбан'),
        icon: Icon(Icons.view_week_outlined, size: 18),
      ),
      ButtonSegment(
        value: false,
        label: Text('Список'),
        icon: Icon(Icons.view_list_outlined, size: 18),
      ),
    ],
    selected: {_board},
    onSelectionChanged: (value) => setState(() => _board = value.first),
  );
  Widget _completedSwitch() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Checkbox(
        value: _showCompleted,
        onChanged: (value) => setState(() => _showCompleted = value!),
        semanticLabel: 'Показывать выполненные задачи',
      ),
      const Text(
        'Выполненные',
        style: TextStyle(fontSize: 13, color: PlanivroColors.muted),
      ),
    ],
  );

  Widget _weeklyTasks(BuildContext context, List<TaskOccurrence> items) =>
      Container(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 10),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF0FF),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.date_range_outlined,
                  size: 19,
                  color: PlanivroColors.blue,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'На эту неделю',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => showTaskDialog(
                    context,
                    widget.workspace,
                    date: _monday,
                    schedule: TaskSchedule.week,
                    listId: widget.listId,
                  ),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Добавить'),
                ),
              ],
            ),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Text(
                  'Для задач, которым ещё не нужен конкретный день.',
                  style: TextStyle(fontSize: 13, color: PlanivroColors.muted),
                ),
              ),
            if (items.isNotEmpty)
              SizedBox(
                height: 136,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, index) => SizedBox(
                    width: 280,
                    child: SingleChildScrollView(child: _card(items[index])),
                  ),
                ),
              ),
          ],
        ),
      );

  Widget _weekBoard(BuildContext context, List<TaskOccurrence> items) {
    final withUnscheduled = widget.mode == TasksViewMode.all;
    final count = withUnscheduled ? 8 : 7;
    return LayoutBuilder(
      builder: (context, bounds) {
        final width = ((bounds.maxWidth - (count - 1) * 12) / count).clamp(
          220.0,
          double.infinity,
        );
        final query = widget.search.trim();
        if (query.isEmpty) _revealedSearch = '';
        final matchingColumns =
            items
                .where((item) => item.task.schedule != TaskSchedule.week)
                .map(
                  (item) => item.date == null
                      ? 0
                      : item.date!.weekday - 1 + (withUnscheduled ? 1 : 0),
                )
                .toList()
              ..sort();
        if (query.isNotEmpty &&
            query != _revealedSearch &&
            matchingColumns.isNotEmpty) {
          _revealedSearch = query;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted &&
                widget.search.trim() == query &&
                _horizontal.hasClients) {
              _horizontal.jumpTo(
                (matchingColumns.first * (width + 12)).clamp(
                  0.0,
                  _horizontal.position.maxScrollExtent,
                ),
              );
            }
          });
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
                          _monday,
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
              padding: const EdgeInsets.all(2),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final card = _card(items[index]);
                return LongPressDraggable<TaskOccurrence>(
                  data: items[index],
                  delay: const Duration(milliseconds: 220),
                  feedback: Material(
                    color: Colors.transparent,
                    elevation: 6,
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(width: 240, child: card),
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
    onPressed: () => showTaskDialog(
      context,
      widget.workspace,
      date: date,
      listId: widget.listId,
    ),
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

  Widget _weekList(BuildContext context, List<TaskOccurrence> items) {
    final days = List.generate(7, (index) => addCalendarDays(_monday, index))
        .where(
          (day) =>
              widget.search.trim().isEmpty ||
              items.any(
                (item) =>
                    item.task.schedule == TaskSchedule.day &&
                    DateUtils.isSameDay(item.date, day),
              ),
        )
        .toList();
    if (days.isEmpty) {
      if (items.any((item) => item.task.schedule == TaskSchedule.week)) {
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
    return ListView.builder(
      itemCount: days.length,
      itemBuilder: (context, index) {
        final day = days[index];
        final dayItems = items
            .where(
              (item) =>
                  item.task.schedule == TaskSchedule.day &&
                  item.date != null &&
                  DateUtils.isSameDay(item.date, day),
            )
            .toList();
        return Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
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
                    onPressed: () => showTaskDialog(
                      context,
                      widget.workspace,
                      date: day,
                      listId: widget.listId,
                    ),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Добавить'),
                  ),
                ],
              ),
              if (dayItems.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 4, bottom: 8),
                  child: Text(
                    'Пока без задач',
                    style: TextStyle(color: PlanivroColors.muted, fontSize: 13),
                  ),
                ),
              for (final item in dayItems)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _card(item),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _ordinaryView(BuildContext context) {
    final today = _today;
    final source = widget.mode == TasksViewMode.today
        ? widget.workspace.occurrences(today, today)
        : widget.workspace.tasks.map(
            (task) => TaskOccurrence(
              task: task,
              date: task.plannedDate,
              completed: task.completed,
              key: task.id,
            ),
          );
    final items = _filter(source)
        .where(
          (item) =>
              widget.mode != TasksViewMode.today ||
              (item.task.schedule == TaskSchedule.day &&
                  DateUtils.isSameDay(item.date, today)),
        )
        .toList();
    return Column(
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (widget.mode == TasksViewMode.all) _viewSwitch(),
            Text(
              widget.mode == TasksViewMode.today
                  ? DateFormat('EEEE, d MMMM', 'ru').format(today)
                  : 'Задачи с датой, на неделю и без даты',
              style: const TextStyle(color: PlanivroColors.muted),
            ),
            _completedSwitch(),
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: items.isEmpty
              ? EmptyState(
                  icon: Icons.checklist_outlined,
                  title: widget.search.isNotEmpty
                      ? 'Ничего не найдено'
                      : 'Здесь пока нет задач',
                  message: widget.search.isNotEmpty
                      ? 'Попробуйте другое название.'
                      : 'Добавьте первую задачу. Дату, список и повторение можно выбрать при создании.',
                  action: widget.search.isNotEmpty
                      ? null
                      : FilledButton.icon(
                          onPressed: () => showTaskDialog(
                            context,
                            widget.workspace,
                            date: widget.mode == TasksViewMode.today
                                ? today
                                : null,
                            listId: widget.listId,
                          ),
                          icon: const Icon(Icons.add),
                          label: const Text('Добавить задачу'),
                        ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, index) => TaskCard(
                    occurrence: items[index],
                    workspace: widget.workspace,
                    onOpenNote: widget.onOpenNote,
                    showDate: true,
                    seriesOnly:
                        widget.mode == TasksViewMode.all &&
                        items[index].task.repeats,
                  ),
                ),
        ),
      ],
    );
  }

  Widget _card(TaskOccurrence item, {bool showDate = false}) => TaskCard(
    occurrence: item,
    workspace: widget.workspace,
    onOpenNote: widget.onOpenNote,
    showDate: showDate,
  );
}
