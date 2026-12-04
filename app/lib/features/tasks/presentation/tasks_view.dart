import 'package:material_ui/material_ui.dart';

import 'week_board.dart';
import 'week_list.dart';
import 'week_navigation.dart';

import 'package:intl/intl.dart';

import '../../../shared/ui/planivro_colors.dart';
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
  bool _showCompleted = false;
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
    final saved = PageStorage.maybeOf(context)
        ?.readState(context, identifier: _storageId);
    if (saved is Map) {
      _selectedWeek = saved['week'] as DateTime? ?? _selectedWeek;
      _board = saved['board'] as bool? ?? _board;
      _showCompleted = saved['completed'] as bool? ?? false;
    }
    if (widget.taskToReveal != null) _reveal(widget.taskToReveal!);
  }

  @override
  void didUpdateWidget(TasksView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.search != widget.search) _revealTaskId = null;
    if (widget.taskToReveal != null &&
        oldWidget.taskToReveal != widget.taskToReveal) {
      _reveal(widget.taskToReveal!);
    }
  }

  void _remember() => PageStorage.maybeOf(context)?.writeState(context, {
    'week': _selectedWeek,
    'board': _board,
    'completed': _showCompleted,
  }, identifier: _storageId);
  void _reveal(PlanivroTask task) {
    _revealTaskId = task.id;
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

  Future<void> _add({DateTime? date, TaskSchedule? schedule}) async {
    final task = await showTaskDialog(
      context,
      widget.workspace,
      date: date,
      schedule: schedule,
      listId: widget.listId,
    );
    if (task != null && mounted) _created(task);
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
              final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
              final minimumHeight =
                  (planning ? (hasWeeklyCards ? 820.0 : 650.0) : 240.0) *
                  textScale.clamp(1.0, 2.0);
              if (bounds.maxHeight < minimumHeight) {
                return SingleChildScrollView(
                  key: ValueKey(
                    'planning-$_revealTaskId/${widget.search.trim()}',
                  ),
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
          onTaskCreated: _created,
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
    final weeklyTarget = weekly.indexWhere(
      (item) => item.task.id == _revealTaskId,
    );
    if (weeklyTarget > 0) weekly.insert(0, weekly.removeAt(weeklyTarget));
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
          onChanged: (week) => setState(() {
            _selectedWeek = week;
            _revealTaskId = null;
            _remember();
          }),
        ),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [_viewSwitch(), _completedSwitch()],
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
              ? WeekBoard(
                  workspace: widget.workspace,
                  week: _monday,
                  items: items,
                  onAdd: (date) => _add(date: date),
                  includeUnscheduled: widget.mode == TasksViewMode.all,
                  query: widget.search,
                  revealTaskId: _revealTaskId,
                  onOpenNote: widget.onOpenNote,
                )
              : WeekList(
                  workspace: widget.workspace,
                  week: _monday,
                  items: items,
                  onAdd: (date) => _add(date: date),
                  query: widget.search,
                  revealTaskId: _revealTaskId,
                  onOpenNote: widget.onOpenNote,
                ),
        ),
      ],
    );
  }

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
    onSelectionChanged: (value) => setState(() {
      _board = value.first;
      _remember();
    }),
  );
  Widget _completedSwitch() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Checkbox(
        value: _showCompleted,
        onChanged: (value) => setState(() {
          _showCompleted = value!;
          _remember();
        }),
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
                  onPressed: () =>
                      _add(date: _monday, schedule: TaskSchedule.week),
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
                height: 212,
                child: ListView.separated(
                  key: ValueKey('weekly-$_revealTaskId'),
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
                          onPressed: () => _add(
                            date: widget.mode == TasksViewMode.today
                                ? today
                                : null,
                          ),
                          icon: const Icon(Icons.add),
                          label: const Text('Добавить задачу'),
                        ),
                )
              : ListView.separated(
                  key: ValueKey('tasks-$_revealTaskId'),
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
