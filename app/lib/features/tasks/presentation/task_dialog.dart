import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/workspace/workspace_controller.dart';
import '../../../shared/ui/empty_state.dart';
import '../../../shared/ui/planivro_colors.dart';
import 'task_priority_ui.dart';
import 'task_schedule_fields.dart';

Future<PlanivroTask?> showTaskDialog(
  BuildContext context,
  WorkspaceController workspace, {
  PlanivroTask? task,
  DateTime? date,
  TaskSchedule? schedule,
  String? listId,
}) => showDialog<PlanivroTask>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _TaskDialog(
    workspace: workspace,
    task: task,
    date: date,
    schedule: schedule,
    listId: listId,
  ),
);

class _TaskDialog extends StatefulWidget {
  const _TaskDialog({
    required this.workspace,
    this.task,
    this.date,
    this.schedule,
    this.listId,
  });
  final WorkspaceController workspace;
  final PlanivroTask? task;
  final DateTime? date;
  final TaskSchedule? schedule;
  final String? listId;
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
            priority: task.priority,
            recurrence: task.recurrence,
          )
        : existing != null && (existing.userEdited || existing.title.isNotEmpty)
        ? existing
        : TaskDraft(
            schedule:
                widget.schedule ??
                (widget.date == null
                    ? TaskSchedule.unscheduled
                    : TaskSchedule.day),
            plannedDate: widget.date ?? dateOnly(DateTime.now()),
            listId: widget.listId,
            userEdited: false,
          );
    _title = TextEditingController(text: _draft.title);
  }

  void _change(TaskDraft draft) {
    if (!mounted || _saving) return;
    setState(() => _draft = draft.copyWith(userEdited: true));
    if (_creating) unawaited(_persist(_draft));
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
    try {
      final PlanivroTask saved;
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
          clearReminder:
              _draft.schedule != TaskSchedule.day ||
              _draft.recurrence.frequency != RepeatFrequency.none,
        );
        await widget.workspace.saveTask(task);
        saved = widget.workspace.tasks.firstWhere(
          (value) => value.id == task.id,
        );
      }
      _finish(saved);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showFailure(context, error);
        _titleFocus.requestFocus();
      }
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
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: PlanivroColors.blueSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.task_alt_rounded,
              color: PlanivroColors.blue,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(_creating ? 'Добавить задачу' : 'Изменить задачу'),
          ),
          IconButton(
            tooltip: 'Закрыть',
            onPressed: _saving ? null : _close,
            icon: const Icon(Icons.close, size: 20),
          ),
        ],
      ),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  key: const ValueKey('task-dialog-title'),
                  controller: _title,
                  focusNode: _titleFocus,
                  enabled: !_saving,
                  autofocus: true,
                  maxLength: 300,
                  minLines: 1,
                  maxLines: 3,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _save(),
                  textCapitalization: TextCapitalization.sentences,
                  style: const TextStyle(
                    fontSize: 19,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Что нужно сделать',
                    hintText: 'Название задачи',
                  ),
                  onChanged: (value) => _change(_draft.copyWith(title: value)),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Введите название задачи'
                      : null,
                ),
                const SizedBox(height: 16),
                TaskScheduleFields(
                  draft: _draft,
                  onChanged: _saving ? null : _change,
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Divider(height: 1),
                ),
                TaskPriorityPicker(
                  value: _draft.priority,
                  onChanged: _saving
                      ? null
                      : (value) => _change(_draft.copyWith(priority: value)),
                ),
                const SizedBox(height: 20),
                DropdownButtonFormField<String>(
                  initialValue: _draft.listId ?? '',
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Список',
                    prefixIcon: Icon(Icons.list_alt_outlined, size: 20),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('Без списка'),
                    ),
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
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: _draft.noteId ?? '',
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Связанная заметка',
                      prefixIcon: Icon(Icons.description_outlined, size: 20),
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('Без заметки'),
                      ),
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
                const SizedBox(height: 16),
                const Row(
                  children: [
                    Icon(
                      Icons.notifications_none,
                      size: 18,
                      color: PlanivroColors.muted,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Системные напоминания ещё не подключены',
                        style: TextStyle(
                          fontSize: 12,
                          color: PlanivroColors.muted,
                        ),
                      ),
                    ),
                  ],
                ),
                if (widget.task?.repeats ?? false)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text(
                      'Изменения применятся ко всей серии задач.',
                      style: TextStyle(
                        fontSize: 12,
                        color: PlanivroColors.muted,
                      ),
                    ),
                  ),
                if (_draftError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      _draftError!,
                      style: const TextStyle(color: PlanivroColors.coral),
                    ),
                  ),
                if (_creating)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text(
                      'Незавершённая задача сохранится как черновик на этом устройстве',
                      style: TextStyle(
                        fontSize: 12,
                        color: PlanivroColors.muted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : _close,
          child: const Text('Отмена'),
        ),
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: const Icon(Icons.check, size: 18),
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
