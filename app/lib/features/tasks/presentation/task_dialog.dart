import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/workspace/workspace_controller.dart';
import '../../../shared/ui/empty_state.dart';
import '../../../shared/ui/planivro_colors.dart';
import '../../reminders/application/reminder_controller.dart';
import '../../reminders/presentation/reminder_scope.dart';
import '../domain/task_reminder.dart';
import 'task_priority_ui.dart';
import 'task_schedule_fields.dart';
import 'task_subtasks_editor.dart';

Future<PlanivroTask?> showTaskDialog(
  BuildContext context,
  WorkspaceController workspace, {
  PlanivroTask? task,
  DateTime? date,
  TaskSchedule? schedule,
  String? listId,
  bool fixedDay = false,
  bool focusSubtask = false,
}) => showDialog<PlanivroTask>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _TaskDialog(
    workspace: workspace,
    task: task,
    date: date,
    schedule: schedule,
    listId: listId,
    fixedDay: fixedDay,
    focusSubtask: focusSubtask,
  ),
);

class _TaskDialog extends StatefulWidget {
  const _TaskDialog({
    required this.workspace,
    this.task,
    this.date,
    this.schedule,
    this.listId,
    this.fixedDay = false,
    this.focusSubtask = false,
  });
  final WorkspaceController workspace;
  final PlanivroTask? task;
  final DateTime? date;
  final TaskSchedule? schedule;
  final String? listId;
  final bool fixedDay;
  final bool focusSubtask;
  @override
  State<_TaskDialog> createState() => _TaskDialogState();
}

class _TaskDialogState extends State<_TaskDialog> {
  final _form = GlobalKey<FormState>();
  final _titleFocus = FocusNode();
  late TaskDraft _draft;
  late final TextEditingController _title;
  bool _saving = false;
  bool _closing = false;
  String? _draftError;
  bool get _creating => widget.task == null;
  bool _changedReminder(DateTime? value) {
    final previous = widget.task?.reminderAt;
    return value == null
        ? previous != null
        : previous?.isAtSameMomentAs(value) != true;
  }

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    final existing = widget.workspace.taskDraft;
    _draft = task != null
        ? TaskDraft(
            title: task.title,
            schedule: task.schedule,
            plannedDate: task.plannedDate,
            listId: task.listId,
            noteId: task.noteId,
            scheduledTime: task.scheduledTime,
            reminderAt: task.reminderAt,
            priority: task.priority,
            recurrence: task.recurrence,
            subtasks: task.subtasks,
          )
        : existing != null && (existing.userEdited || existing.title.isNotEmpty)
        ? existing
        : TaskDraft(
            schedule:
                widget.schedule ??
                (widget.date == null ? TaskSchedule.day : TaskSchedule.day),
            plannedDate: widget.date ?? dateOnly(DateTime.now()),
            listId: widget.listId,
            userEdited: false,
          );
    _draft = _forSelectedDay(_draft);
    if (widget.focusSubtask) {
      _draft = _draft.copyWith(
        subtasks: [
          ..._draft.subtasks,
          TaskSubtask(title: ''),
        ],
      );
    }
    _title = TextEditingController(text: _draft.title);
  }

  void _change(TaskDraft draft) {
    if (!mounted || _saving) return;
    draft = _forSelectedDay(draft.copyWith(title: _title.text));
    setState(() => _draft = draft.copyWith(userEdited: true));
    if (_creating) unawaited(_persist(_draft));
  }

  TaskDraft _forSelectedDay(TaskDraft draft) {
    final selected = widget.date;
    if (!widget.fixedDay || selected == null) return draft;
    final day = dateOnly(selected);
    final rule = draft.recurrence;
    // A day-column action must include that day, even when resuming a draft.
    return draft.copyWith(
      schedule: TaskSchedule.day,
      plannedDate: day,
      reminderAt: moveTaskReminder(
        draft.reminderAt,
        from: draft.plannedDate,
        to: day,
      ),
      recurrence: RecurrenceRule(
        frequency: rule.frequency,
        weekdays: rule.frequency == RepeatFrequency.weekly
            ? {...rule.weekdays, day.weekday}
            : rule.weekdays,
        until: rule.until != null && rule.until!.isBefore(day)
            ? day
            : rule.until,
      ),
    );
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
          () => _draftError = 'Черновик не сохранён. Не закрывайте приложение, попробуйте ещё раз.',
        );
      }
    }
  }

  Future<void> _close() async {
    if (_saving || _closing) return;
    setState(() => _closing = true);
    if (_creating) {
      try {
        await widget.workspace.flushPendingWrites();
      } catch (error) {
        if (mounted) {
          setState(() => _closing = false);
          showFailure(context, error);
        }
        return;
      }
    }
    _finish();
  }

  void _finish([PlanivroTask? result]) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    Navigator.pop(context, result);
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final PlanivroTask saved;
    try {
      if (_creating) {
        await widget.workspace.saveTaskDraft(_draft);
        saved = await widget.workspace.submitTaskDraft(
          widget.workspace.taskDraft!,
        );
      } else {
        final task = widget.task!.copyWith(
          title: _draft.title.trim(),
          schedule: _draft.schedule,
          plannedDate: _draft.plannedDate,
          clearDate: _draft.schedule == TaskSchedule.unscheduled,
          listId: _draft.listId,
          clearList: _draft.listId == null,
          noteId: _draft.noteId,
          clearNote: _draft.noteId == null,
          priority: _draft.priority,
          recurrence: _draft.recurrence,
          scheduledTime: _draft.scheduledTime,
          clearTime: _draft.scheduledTime == null,
          subtasks: _draft.subtasks,
          reminderAt: _draft.reminderAt,
          clearReminder: _draft.reminderAt == null,
        );
        await widget.workspace.saveTask(task, preserveCompletion: true);
        saved = widget.workspace.tasks.firstWhere(
          (value) => value.id == task.id,
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showFailure(context, error);
        _titleFocus.requestFocus();
      }
      return;
    }
    if (!mounted) return;
    final reminders = _changedReminder(saved.reminderAt)
        ? ReminderScope.maybeOf(context)
        : null;
    final messenger = ScaffoldMessenger.of(context);
    _finish(saved);
    if (reminders != null) {
      await _showReminderWarning(
        messenger,
        reminders,
        () => reminders.enableOnDevice(
          requestPermission:
              !saved.completed &&
              saved.reminderAt?.isAfter(DateTime.now()) == true,
        ),
      );
    }
  }

  Future<void> _showReminderWarning(
    ScaffoldMessengerState messenger,
    ReminderController reminders,
    Future<String?> Function() operation,
  ) async {
    String? warning;
    try {
      warning = await operation();
    } catch (_) {
      warning = 'Задача сохранена. Не удалось обновить напоминания на этом устройстве.';
    }
    if (warning != null && messenger.mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(warning),
          action: reminders.canRetry
              ? SnackBarAction(
                  label: 'Повторить',
                  onPressed: () => unawaited(
                    _showReminderWarning(messenger, reminders, reminders.retry),
                  ),
                )
              : reminders.hasPermissionIssue
              ? SnackBarAction(
                  label: 'Настройки',
                  onPressed: () => unawaited(
                    _showReminderWarning(
                      messenger,
                      reminders,
                      reminders.openDeviceSettings,
                    ),
                  ),
                )
              : null,
        ),
      );
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _titleFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) unawaited(_close());
    },
    child: AlertDialog(
      scrollable: true,
      insetPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      title: Row(
        children: [
          Expanded(
            child: Text(_creating ? 'Добавить задачу' : 'Изменить задачу'),
          ),
          IconButton(
            tooltip: 'Закрыть',
            onPressed: _saving ? null : _close,
            icon: Icon(Icons.close, size: 20),
          ),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  key: ValueKey('task-dialog-title'),
                  controller: _title,
                  focusNode: _titleFocus,
                  scrollPadding: const EdgeInsets.fromLTRB(20, 64, 20, 24),
                  enabled: !_saving,
                  autofocus: !widget.focusSubtask,
                  maxLength: 300,
                  buildCounter: (
                    _, {
                    required currentLength,
                    required isFocused,
                    maxLength,
                  }) => null,
                  minLines: 1,
                  maxLines: 3,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _save(),
                  textCapitalization: TextCapitalization.sentences,
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Что нужно сделать',
                    hintText: 'Название задачи',
                  ),
                  onChanged: (value) => _change(_draft.copyWith(title: value)),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Введите название задачи'
                      : null,
                ),
                SizedBox(height: 16),
                TaskScheduleFields(
                  draft: _draft,
                  requireFutureReminder: _changedReminder(_draft.reminderAt),
                  fixedDay: widget.fixedDay,
                  onChanged: _saving ? null : _change,
                ),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Divider(height: 1),
                ),
                TaskPriorityPicker(
                  value: _draft.priority,
                  onChanged: _saving
                      ? null
                      : (value) => _change(_draft.copyWith(priority: value)),
                ),
                SizedBox(height: 20),
                DropdownButtonFormField<String>(
                  initialValue: _draft.listId ?? '',
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Список',
                    prefixIcon: Icon(Icons.list_alt_outlined, size: 20),
                  ),
                  items: [
                    DropdownMenuItem(value: '', child: Text('Без списка')),
                    for (final list in widget.workspace.lists)
                      DropdownMenuItem(
                        value: list.id,
                        child: Text(list.name, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: _saving
                      ? null
                      : (value) => _change(
                          _draft.copyWith(
                            listId: value,
                            clearList: value == '',
                          ),
                        ),
                ),
                if (widget.workspace.notes.isNotEmpty) ...[
                  SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: _draft.noteId ?? '',
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Связанная заметка',
                      prefixIcon: Icon(Icons.description_outlined, size: 20),
                    ),
                    items: [
                      DropdownMenuItem(value: '', child: Text('Без заметки')),
                      for (final note in widget.workspace.notes)
                        DropdownMenuItem(
                          value: note.id,
                          child: Text(
                            note.title,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: _saving
                        ? null
                        : (value) => _change(
                            _draft.copyWith(
                              noteId: value,
                              clearNote: value == '',
                            ),
                          ),
                  ),
                ],
                const SizedBox(height: 20),
                TaskSubtasksEditor(
                  subtasks: _draft.subtasks,
                  allowCompletion:
                      _draft.recurrence.frequency == RepeatFrequency.none,
                  onChanged: _saving
                      ? null
                      : (items) => _change(_draft.copyWith(subtasks: items)),
                ),
                if (widget.task?.repeats ?? false)
                  Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text(
                      'Изменения применятся ко всей серии задач.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                if (_draftError != null)
                  Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text(
                      _draftError!,
                      style: TextStyle(color: PlanivroColors.coral),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : _close, child: Text('Отмена')),
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: Icon(Icons.check, size: 18),
          label: Text(
            _saving
                ? 'Сохранение…'
                : _creating
                ? 'Добавить задачу'
                : 'Сохранить',
          ),
        ),
      ],
    ),
  );
}
