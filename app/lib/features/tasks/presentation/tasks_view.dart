import 'package:material_ui/material_ui.dart';

import 'week_board.dart';
import 'week_list.dart';
import 'week_navigation.dart';

import 'package:intl/intl.dart';

import '../../../app/workspace/workspace_controller.dart';
import '../../../shared/ui/empty_state.dart';
import '../../statistics/presentation/statistics_dialog.dart';
import 'task_card.dart';
import 'task_dialog.dart';
import 'task_reschedule.dart';
import '../domain/task_query.dart';
import 'task_filters.dart';
import 'planning_cover.dart';

enum TasksViewMode { week, today, all }

class TasksView extends StatefulWidget {
  const TasksView({
    super.key,
    required this.workspace,
    required this.mode,
    this.listId,
    this.search = '',
    this.onOpenNote,
    this.onTaskCreated,
    this.taskToReveal,
  });
  final WorkspaceController workspace;
  final TasksViewMode mode;
  final String? listId;
  final String search;
  final ValueChanged<String>? onOpenNote;
  final ValueChanged<PlanivroTask>? onTaskCreated;
  final PlanivroTask? taskToReveal;
  @override
  State<TasksView> createState() => _TasksViewState();
}

class _TasksViewState extends State<TasksView> {
  DateTime _selectedWeek = weekStart(DateTime.now());
  late bool _board = widget.mode == TasksViewMode.week;
  TaskQuery _query = TaskQuery();
  String? _revealTaskId;
  bool _restored = false;

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  DateTime get _monday => _selectedWeek;

  String get _storageId =>
      'tasks/${widget.workspace.accountId}/${widget.mode.name}/${widget.listId ?? "all"}';
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_restored) return;
    _restored = true;
    if (MediaQuery.sizeOf(context).width < 650) _board = false;
    final saved = PageStorage.maybeOf(context)
        ?.readState(context, identifier: _storageId);
    if (saved is Map) {
      _selectedWeek = saved['week'] as DateTime? ?? _selectedWeek;
      _board = saved['board'] as bool? ?? _board;
      _query =
          saved['query'] as TaskQuery? ??
          TaskQuery(
            status: saved['completed'] == true
                ? TaskStatusFilter.all
                : TaskStatusFilter.active,
          );
    }
    if (widget.taskToReveal != null) _reveal(widget.taskToReveal!);
  }

  @override
  void didUpdateWidget(TasksView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_query.listId != null &&
        !widget.workspace.lists.any((list) => list.id == _query.listId)) {
      _query = _query.copyWith(clearList: true);
      _remember();
    }
    if (oldWidget.search != widget.search) {
      _revealTaskId = null;
      final matches = _filter(
        widget.workspace.occurrences(_monday, addCalendarDays(_monday, 6)),
      );
      if (widget.search.trim().isNotEmpty &&
          matches.isNotEmpty &&
          matches.every((item) => item.isWeekTask)) {
        _board = false;
        _remember();
      }
    }
    if (widget.taskToReveal != null &&
        oldWidget.taskToReveal != widget.taskToReveal) {
      _reveal(widget.taskToReveal!);
    }
  }

  void _remember() => PageStorage.maybeOf(context)?.writeState(context, {
    'week': _selectedWeek,
    'board': _board,
    'query': _query,
  }, identifier: _storageId);
  void _reveal(PlanivroTask task) {
    _revealTaskId = task.id;
    if (task.schedule == TaskSchedule.week) _board = false;
    final occurrence = TaskOccurrence(
      task: task,
      date: task.plannedDate,
      completed: task.completed,
      key: task.id,
    );
    if (_query.apply([occurrence]).isEmpty) {
      _query = TaskQuery(sort: _query.sort);
    }
    if (task.plannedDate != null) _selectedWeek = weekStart(task.plannedDate!);
    _remember();
  }

  void _created(PlanivroTask task) {
    final matchingList = widget.listId == null || widget.listId == task.listId;
    final matchingMode =
        widget.mode == TasksViewMode.all ||
        (widget.mode == TasksViewMode.week &&
            task.schedule != TaskSchedule.unscheduled) ||
        (widget.mode == TasksViewMode.today &&
            task.schedule == TaskSchedule.day &&
            DateUtils.isSameDay(task.plannedDate, _today));
    if (matchingList && matchingMode) setState(() => _reveal(task));
    widget.onTaskCreated?.call(task);
  }

  bool get _planning =>
      widget.mode == TasksViewMode.week ||
      (widget.mode == TasksViewMode.all && _board);
  bool get _hasConstraints =>
      widget.search.trim().isNotEmpty || _query.activeFilters > 0;

  Future<void> _add({DateTime? date, TaskSchedule? schedule}) async {
    final selectedSchedule =
        schedule ?? (date != null ? TaskSchedule.day : TaskSchedule.day);
    final selectedDate = selectedSchedule == TaskSchedule.unscheduled
        ? null
        : date ?? _today;
    final task = await showTaskDialog(
      context,
      widget.workspace,
      date: selectedDate,
      schedule: selectedSchedule,
      listId: widget.listId,
      fixedDay: date != null && selectedSchedule == TaskSchedule.day,
    );
    if (task != null && mounted) _created(task);
  }

  Future<void> _showSummary() async {
    final workspace = widget.workspace;
    final selected = await showStatisticsDialog(
      context,
      initialDate: _monday,
      readSummary: workspace.summary,
      updates: workspace,
    );
    if (!mounted || selected == null || widget.workspace != workspace) return;
    if (selected.originalDate != null && selected.date != null) {
      final date = selected.date!;
      final current = workspace
          .occurrences(date, date)
          .where((item) => item.key == selected.key && !item.completed)
          .firstOrNull;
      if (current != null) {
        await showTaskReschedule(context, workspace, current);
      }
      return;
    }
    final task = workspace.tasks
        .where((task) => task.id == selected.task.id)
        .firstOrNull;
    if (task != null) await showTaskDialog(context, workspace, task: task);
  }

  List<TaskOccurrence> _filter(Iterable<TaskOccurrence> source) => _query.apply(
    source.where(
      (item) => widget.listId == null || item.task.listId == widget.listId,
    ),
    search: widget.search,
  );

  Widget _filters(int count, {bool compact = false}) => TaskFilters(
    query: _query,
    lists: widget.workspace.lists,
    resultCount: count,
    compact: compact,
    onChanged: (query) => setState(() {
      _query = query;
      if (query.schedule == TaskSchedule.week) _board = false;
      _revealTaskId = null;
      _remember();
    }),
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, bounds) {
        final content = _planning
            ? _planningView(context)
            : _ordinaryView(context);
        final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
        final planningMinimum = bounds.maxWidth < 800 ? 560.0 : 480.0;
        final minimumHeight =
            (_planning ? planningMinimum : 240.0) * textScale.clamp(1.0, 2.0);
        if (bounds.maxHeight < minimumHeight) {
          return SingleChildScrollView(
            key: ValueKey('planning-$_revealTaskId/${widget.search.trim()}'),
            child: SizedBox(height: minimumHeight, child: content),
          );
        }
        return content;
      },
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
        WeekNavigation(
          week: _monday,
          onSummary: widget.mode == TasksViewMode.week ? _showSummary : null,
          onChanged: (week) => setState(() {
            _selectedWeek = week;
            _revealTaskId = null;
            _remember();
          }),
        ),
        LayoutBuilder(
          builder: (context, bounds) {
            if (bounds.maxWidth < 600 &&
                MediaQuery.textScalerOf(context).scale(14) <= 18) {
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _viewSwitch(compact: true),
                  _filters(items.length, compact: true),
                ],
              );
            }
            return Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _viewSwitch(),
                _filters(items.length),
                if (items.any((item) => item.isWeekTask)) _weeklyLink(items),
              ],
            );
          },
        ),
        if (widget.mode == TasksViewMode.all && otherDates > 0)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() {
                _board = false;
                _remember();
              }),
              child: Text('На другие даты: $otherDates · показать в списке'),
            ),
          ),
        SizedBox(height: 16),
        Expanded(
          child: !_board && _hasConstraints && items.isEmpty
              ? EmptyState(
                  icon: Icons.search,
                  title: 'На этой неделе нет совпадений',
                  message:
                      'Измените фильтры, запрос или выберите другую неделю.',
                )
              : _board
              ? WeekBoard(
                  manualOrder: _query.sort == TaskSort.date,
                  navigationLeading: items.any((item) => item.isWeekTask)
                      ? _weeklyLink(items, compact: true)
                      : null,
                  workspace: widget.workspace,
                  week: _monday,
                  items: items,
                  onAdd: (date) => _add(
                    date: date,
                    schedule: date == null
                        ? TaskSchedule.unscheduled
                        : TaskSchedule.day,
                  ),
                  includeUnscheduled: widget.mode == TasksViewMode.all,
                  query: widget.search,
                  revealTaskId: _revealTaskId,
                  onOpenNote: widget.onOpenNote,
                )
              : WeekList(
                  key: ValueKey(_query),
                  workspace: widget.workspace,
                  week: _monday,
                  items: items,
                  onAdd: (date) => _add(date: date),
                  query: widget.search,
                  filtering: _query.activeFilters > 0,
                  revealTaskId: _revealTaskId,
                  onOpenNote: widget.onOpenNote,
                ),
        ),
      ],
    );
  }

  Widget _viewSwitch({bool compact = false}) => SegmentedButton<bool>(
    style: compact
        ? const ButtonStyle(
            padding: WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 10),
            ),
            minimumSize: WidgetStatePropertyAll(Size(44, 44)),
          )
        : null,
    showSelectedIcon: false,
    segments: [
      ButtonSegment(
        value: true,
        label: compact ? null : const Text('Канбан'),
        tooltip: 'Канбан',
        icon: const Icon(Icons.view_week_outlined, size: 18),
      ),
      ButtonSegment(
        value: false,
        label: compact ? null : const Text('Список'),
        tooltip: 'Список',
        icon: const Icon(Icons.view_list_outlined, size: 18),
      ),
    ],
    selected: {_board},
    onSelectionChanged: (value) => setState(() {
      _board = value.first;
      _remember();
    }),
  );
  Widget _weeklyLink(
    List<TaskOccurrence> items, {
    bool compact = false,
  }) => Tooltip(
    message: 'Задачи без дня',
    child: TextButton.icon(
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 4),
      ),
      key: const ValueKey('show-weekly-tasks'),
      onPressed: () => setState(() {
        _board = false;
        _remember();
      }),
      icon: const Icon(Icons.inbox_outlined, size: 18),
      label: Text(
        '${compact ? '' : 'Без дня · '}${items.where((item) => item.isWeekTask).length}',
      ),
    ),
  );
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
    final target = items.indexWhere((item) => item.task.id == _revealTaskId);
    if (target > 0) items.insert(0, items.removeAt(target));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.mode == TasksViewMode.today)
          PlanningCover(
            title: 'Сегодня',
            subtitle: DateFormat('EEEE, d MMMM', 'ru').format(today),
          ),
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
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            _filters(items.length),
          ],
        ),
        SizedBox(height: 16),
        Expanded(
          child: items.isEmpty
              ? EmptyState(
                  icon: Icons.checklist_outlined,
                  title: _hasConstraints
                      ? 'Ничего не найдено'
                      : 'Здесь пока нет задач',
                  message: _hasConstraints
                      ? 'Измените фильтры или поисковый запрос.'
                      : 'Нажмите плюс внизу справа. В форме можно выбрать дату, список, важность и повторение.',
                )
              : ListView.separated(
                  key: ValueKey('tasks-$_revealTaskId'),
                  padding: EdgeInsets.only(bottom: 96),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => SizedBox(height: 10),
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
}
