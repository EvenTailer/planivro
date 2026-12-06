import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/workspace/workspace_controller.dart';
import '../domain/calendar_bounds.dart';
import '../../../shared/ui/planivro_colors.dart';
import 'quick_task_options.dart';
import 'task_repeat_dialog.dart';

/// An account-scoped draft survives switching views and restarting the app.
class QuickTaskComposer extends StatefulWidget {
  const QuickTaskComposer({
    super.key,
    required this.workspace,
    required this.week,
    this.date,
    this.listId,
    required this.defaultSchedule,
    this.onTaskCreated,
  });
  final WorkspaceController workspace;
  final DateTime week;
  final DateTime? date;
  final String? listId;
  final TaskSchedule defaultSchedule;
  final ValueChanged<PlanivroTask>? onTaskCreated;
  @override
  State<QuickTaskComposer> createState() => _QuickTaskComposerState();
}

class _QuickTaskComposerState extends State<QuickTaskComposer> {
  final _title = TextEditingController();
  final _focus = FocusNode();
  late TaskDraft _draft;
  bool _saving = false;
  String? _error;
  String? _draftError;
  DateTime? _submittedWeek;

  TaskDraft _defaults() => TaskDraft(
    schedule: widget.defaultSchedule,
    plannedDate: widget.date ?? widget.week,
    listId: widget.listId,
    userEdited: false,
  );

  @override
  void initState() {
    super.initState();
    final persisted = widget.workspace.taskDraft;
    _draft =
        persisted != null &&
            (persisted.userEdited || persisted.title.isNotEmpty)
        ? persisted
        : _defaults();
    _title.text = _draft.title;
  }

  @override
  void didUpdateWidget(QuickTaskComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final submissionReveal =
        oldWidget.week != widget.week &&
        DateUtils.isSameDay(_submittedWeek, widget.week) &&
        oldWidget.date == widget.date &&
        oldWidget.defaultSchedule == widget.defaultSchedule &&
        oldWidget.listId == widget.listId;
    if (oldWidget.week != widget.week) _submittedWeek = null;
    final persisted = widget.workspace.taskDraft;
    if (!_saving &&
        persisted != null &&
        (persisted.userEdited || persisted.title.isNotEmpty) &&
        !identical(persisted, _draft)) {
      _draft = persisted;
      if (_title.text != _draft.title) _title.text = _draft.title;
    }
    if (!submissionReveal &&
        !_draft.userEdited &&
        _draft.title.isEmpty &&
        (oldWidget.week != widget.week ||
            oldWidget.date != widget.date ||
            oldWidget.defaultSchedule != widget.defaultSchedule ||
            oldWidget.listId != widget.listId)) {
      _draft = _defaults();
    }
  }

  Future<void> _persist(TaskDraft draft) async {
    try {
      await widget.workspace.saveTaskDraft(draft);
      if (mounted && identical(_draft, draft)) {
        setState(() => _draftError = null);
      }
    } catch (_) {
      if (mounted && identical(_draft, draft)) {
        setState(
          () => _draftError =
              'Черновик не сохранён на устройстве. Не закрывайте приложение.',
        );
      }
    }
  }

  void _change(TaskDraft draft) {
    setState(() {
      _draft = draft.copyWith(userEdited: true);
      _error = null;
    });
    unawaited(_persist(_draft));
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_draft.title.trim().isEmpty) {
      setState(() => _error = 'Введите название задачи');
      _focus.requestFocus();
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final PlanivroTask task;
    try {
      task = await widget.workspace.submitTaskDraft(_draft);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Не удалось добавить задачу. Текст остался в строке — попробуйте ещё раз.';
      });
      _focus.requestFocus();
      return;
    }
    if (!mounted) return;
    // Revealing this task must not reset the next entry's chosen day.
    _submittedWeek = task.plannedDate == null
        ? null
        : weekStart(task.plannedDate!);
    _draft = widget.workspace.taskDraft!;
    _title.text = _draft.title;
    setState(() {
      _saving = false;
      _draftError = null;
    });
    _focus.requestFocus();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Задача добавлена · $_dateLabel'),
        duration: const Duration(seconds: 2),
      ),
    );
    widget.onTaskCreated?.call(task);
  }

  void _setSchedule(TaskSchedule schedule, DateTime date) {
    var repeat = schedule == TaskSchedule.day
        ? _draft.recurrence
        : const RecurrenceRule();
    if (repeat.until != null && repeat.until!.isBefore(date)) {
      repeat = RecurrenceRule(
        frequency: repeat.frequency,
        weekdays: repeat.weekdays,
        until: addCalendarDays(date, 30),
      );
    }
    _change(
      _draft.copyWith(
        schedule: schedule,
        plannedDate: date,
        clearTime: schedule != TaskSchedule.day,
        recurrence: repeat,
      ),
    );
  }

  Future<void> _pickDate() async {
    final action = await _choose('Когда сделать', [
      ('', 'Без даты'),
      ('today', 'Сегодня'),
      ('tomorrow', 'Завтра'),
      (
        'week',
        'На выбранную неделю с ${DateFormat('d MMM', 'ru').format(widget.week)}',
      ),
      ('pick', 'Выбрать день…'),
    ]);
    if (!mounted || action == null) return;
    final today = dateOnly(DateTime.now());
    switch (action) {
      case '':
        _setSchedule(TaskSchedule.unscheduled, today);
      case 'today':
        _setSchedule(TaskSchedule.day, today);
      case 'tomorrow':
        _setSchedule(TaskSchedule.day, addCalendarDays(today, 1));
      case 'week':
        _setSchedule(TaskSchedule.week, widget.week);
      case 'pick':
        final date = await showDatePicker(
          context: context,
          initialDate: clampToSupportedDate(_draft.plannedDate ?? today),
          firstDate: firstSupportedDate,
          lastDate: lastSupportedDate,
        );
        if (date != null && mounted) _setSchedule(TaskSchedule.day, date);
    }
  }

  Future<void> _pickList() async {
    final id = await _choose('Список задачи', [
      ('', 'Без списка'),
      ...widget.workspace.lists.map((list) => (list.id, list.name)),
    ]);
    if (id != null && mounted) {
      _change(_draft.copyWith(listId: id, clearList: id.isEmpty));
    }
  }

  Future<void> _pickTime() async {
    _focus.unfocus();
    final parts = _draft.scheduledTime?.split(':');
    final time = await showTimePicker(
      context: context,
      initialEntryMode: TimePickerEntryMode.input,
      initialTime: parts == null
          ? TimeOfDay.now()
          : TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])),
    );
    if (time != null && mounted) {
      _change(
        _draft.copyWith(
          scheduledTime:
              '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
        ),
      );
    }
  }

  Future<void> _pickRepeat() async {
    _focus.unfocus();
    final repeat = await showDialog<RecurrenceRule>(
      context: context,
      builder: (_) =>
          TaskRepeatDialog(start: _draft.plannedDate!, rule: _draft.recurrence),
    );
    if (repeat != null && mounted) _change(_draft.copyWith(recurrence: repeat));
  }

  Future<String?> _choose(String title, List<(String, String)> options) {
    _focus.unfocus();
    return showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(title),
        children: options
            .map(
              (option) => SimpleDialogOption(
                onPressed: () => Navigator.pop(context, option.$1),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(option.$2),
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  String get _dateLabel => switch (_draft.schedule) {
    TaskSchedule.unscheduled => 'Без даты',
    TaskSchedule.day => DateFormat(
      'd MMM yyyy',
      'ru',
    ).format(_draft.plannedDate!),
    TaskSchedule.week =>
      'На неделю с ${DateFormat('d MMM', 'ru').format(weekStart(_draft.plannedDate!))}',
  };

  @override
  void dispose() {
    _title.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('quick-task-composer'),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: PlanivroColors.border),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.add, size: 22, color: PlanivroColors.blue),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                key: const ValueKey('quick-task-title'),
                controller: _title,
                focusNode: _focus,
                enabled: !_saving,
                maxLength: 300,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _save(),
                onChanged: (value) => _change(_draft.copyWith(title: value)),
                decoration: const InputDecoration(
                  hintText: 'Добавить задачу',
                  counterText: '',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
            IconButton.filled(
              tooltip: 'Добавить задачу из строки',
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.arrow_upward, size: 20),
            ),
          ],
        ),
        QuickTaskOptions(
          draft: _draft,
          listLabel:
              widget.workspace.lists
                  .where((list) => list.id == _draft.listId)
                  .firstOrNull
                  ?.name ??
              'Без списка',
          dateLabel: _dateLabel,
          saving: _saving,
          onList: _pickList,
          onDate: _pickDate,
          onTime: _pickTime,
          onRepeat: _pickRepeat,
          onRemoveTime: () => _change(_draft.copyWith(clearTime: true)),
        ),
        if (_draft.schedule == TaskSchedule.week)
          const Text(
            'Одна задача на неделю, без привязки к дню',
            style: TextStyle(fontSize: 11, color: PlanivroColors.muted),
          ),
        if (_draftError != null)
          Text(
            _draftError!,
            style: const TextStyle(fontSize: 12, color: Colors.red),
          ),
        if (_error != null)
          Text(
            _error!,
            style: const TextStyle(fontSize: 12, color: Colors.red),
          ),
      ],
    ),
  );
}
