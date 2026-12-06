import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../../app/workspace/workspace_controller.dart';
import '../../../shared/ui/empty_state.dart';
import '../domain/calendar_bounds.dart';

Future<PlanivroTask?> showTaskDialog(
  BuildContext context,
  WorkspaceController workspace, {
  PlanivroTask? task,
  DateTime? date,
  TaskSchedule? schedule,
  String? listId,
}) => showDialog<PlanivroTask>(
  context: context,
  builder: (context) => _TaskDialog(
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
  late final TextEditingController _title = TextEditingController(
    text: widget.task?.title ?? '',
  );
  late TaskSchedule _schedule =
      widget.task?.schedule ??
      widget.schedule ??
      (widget.date == null ? TaskSchedule.unscheduled : TaskSchedule.day);
  late DateTime _date =
      widget.task?.plannedDate ?? widget.date ?? DateTime.now();
  late String? _listId = widget.task?.listId ?? widget.listId;
  late String? _noteId = widget.task?.noteId;
  late RepeatFrequency _frequency =
      widget.task?.recurrence.frequency ?? RepeatFrequency.none;
  late Set<int> _weekdays = {...?widget.task?.recurrence.weekdays};
  late DateTime _until =
      widget.task?.recurrence.until ??
      clampToSupportedDate(addCalendarDays(_date, 30));
  late String? _time = widget.task?.scheduledTime;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickDate({bool until = false}) async {
    final initial = until ? (_until.isBefore(_date) ? _date : _until) : _date;
    final picked = await showDatePicker(
      context: context,
      initialDate: clampToSupportedDate(initial),
      firstDate: until ? clampToSupportedDate(_date) : firstSupportedDate,
      lastDate: lastSupportedDate,
    );
    if (picked != null && mounted) {
      setState(() {
        if (until) {
          _until = picked;
        } else {
          _date = picked;
          if (_until.isBefore(_date)) _until = _date;
        }
      });
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_form.currentState!.validate()) return;
    if (_frequency == RepeatFrequency.weekly && _weekdays.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Выберите хотя бы один день повторения')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final task = PlanivroTask(
        id: widget.task?.id,
        title: _title.text.trim(),
        listId: _listId,
        schedule: _schedule,
        plannedDate: _schedule == TaskSchedule.unscheduled ? null : _date,
        recurrence: RecurrenceRule(
          frequency: _frequency,
          weekdays: _weekdays,
          until: _frequency == RepeatFrequency.none ? null : _until,
        ),
        completed: widget.task?.completed ?? false,
        noteId: _noteId,
        scheduledTime: _schedule == TaskSchedule.day ? _time : null,
        reminderAt:
            _schedule == TaskSchedule.day && _frequency == RepeatFrequency.none
            ? widget.task?.reminderAt
            : null,
      );
      await widget.workspace.saveTask(task);
      if (mounted) Navigator.pop(context, task);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showFailure(context, error);
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Row(
      children: [
        Expanded(
          child: Text(
            widget.task == null ? 'Добавить задачу' : 'Изменить задачу',
          ),
        ),
        IconButton(
          tooltip: 'Закрыть',
          onPressed: _saving ? null : () => Navigator.pop(context),
          icon: const Icon(Icons.close),
        ),
      ],
    ),
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _title,
                autofocus: true,
                maxLength: 300,
                minLines: 1,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Что нужно сделать',
                  hintText: 'Название задачи',
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Введите название задачи'
                    : null,
              ),
              const SizedBox(height: 16),
              const Text(
                'Когда сделать',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _scheduleChip(
                    TaskSchedule.unscheduled,
                    'Без даты',
                    Icons.inbox_outlined,
                  ),
                  _scheduleChip(
                    TaskSchedule.day,
                    'В определённый день',
                    Icons.today_outlined,
                  ),
                  _scheduleChip(
                    TaskSchedule.week,
                    'На всю неделю',
                    Icons.date_range_outlined,
                  ),
                ],
              ),
              if (_schedule != TaskSchedule.day)
                Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: OutlinedButton.icon(
                    onPressed: null,
                    icon: Icon(Icons.schedule, size: 18),
                    label: Text('Время · выберите день'),
                  ),
                ),
              if (_schedule != TaskSchedule.unscheduled) ...[
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () => _pickDate(),
                  icon: const Icon(Icons.calendar_today_outlined, size: 18),
                  label: Text(
                    _schedule == TaskSchedule.week
                        ? 'Неделя ${_weekLabel(_date)}'
                        : DateFormat('d MMMM yyyy', 'ru').format(_date),
                  ),
                ),
                if (_schedule == TaskSchedule.day)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () async {
                            final parts = _time?.split(':');
                            final picked = await showTimePicker(
                              context: context,
                              initialEntryMode:
                                  defaultTargetPlatform ==
                                      TargetPlatform.windows
                                  ? TimePickerEntryMode.input
                                  : TimePickerEntryMode.dial,
                              initialTime: parts == null
                                  ? TimeOfDay.now()
                                  : TimeOfDay(
                                      hour: int.parse(parts[0]),
                                      minute: int.parse(parts[1]),
                                    ),
                            );
                            if (picked != null && mounted) {
                              setState(
                                () => _time =
                                    '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}',
                              );
                            }
                          },
                          icon: const Icon(Icons.schedule, size: 18),
                          label: Text(_time ?? 'Добавить время'),
                        ),
                        if (_time != null)
                          IconButton(
                            tooltip: 'Убрать время',
                            onPressed: () => setState(() => _time = null),
                            icon: const Icon(Icons.close, size: 18),
                          ),
                      ],
                    ),
                  ),
                if (_schedule == TaskSchedule.week)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Одна задача на неделю — выберите день выполнения позже.',
                      style: TextStyle(fontSize: 13, color: Color(0xFF667287)),
                    ),
                  ),
              ],
              const SizedBox(height: 20),
              DropdownButtonFormField<String>(
                initialValue: _listId ?? '',
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Список'),
                items: [
                  const DropdownMenuItem<String>(
                    value: '',
                    child: Text('Без списка'),
                  ),
                  ...widget.workspace.lists.map(
                    (list) => DropdownMenuItem(
                      value: list.id,
                      child: Text(list.name, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
                onChanged: (value) =>
                    setState(() => _listId = value == '' ? null : value),
              ),
              const SizedBox(height: 16),
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.notifications_none,
                  color: Color(0xFF667287),
                ),
                title: Text('Напомнить', style: TextStyle(fontSize: 14)),
                subtitle: Text(
                  'Системные уведомления ещё не подключены.',
                  style: TextStyle(fontSize: 12),
                ),
                enabled: false,
              ),
              DropdownButtonFormField<RepeatFrequency>(
                key: ValueKey(_frequency),
                initialValue: _frequency,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Повторение'),
                items: const [
                  DropdownMenuItem(
                    value: RepeatFrequency.none,
                    child: Text('Не повторять'),
                  ),
                  DropdownMenuItem(
                    value: RepeatFrequency.daily,
                    child: Text('Каждый день'),
                  ),
                  DropdownMenuItem(
                    value: RepeatFrequency.weekly,
                    child: Text('По дням недели'),
                  ),
                ],
                onChanged: _schedule != TaskSchedule.day
                    ? null
                    : (value) => setState(() {
                        _frequency = value!;
                        if (_frequency == RepeatFrequency.weekly &&
                            _weekdays.isEmpty) {
                          _weekdays = {_date.weekday};
                        }
                      }),
              ),
              if (_schedule != TaskSchedule.day)
                Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Для повторений выберите «В определённый день».',
                    style: TextStyle(fontSize: 13, color: Color(0xFF667287)),
                  ),
                ),
              if (_frequency == RepeatFrequency.weekly) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: List.generate(
                    7,
                    (index) => FilterChip(
                      label: Text(
                        const ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'][index],
                      ),
                      selected: _weekdays.contains(index + 1),
                      onSelected: (value) => setState(() {
                        if (value) {
                          _weekdays.add(index + 1);
                        } else {
                          _weekdays.remove(index + 1);
                        }
                      }),
                    ),
                  ),
                ),
              ],
              if (_frequency != RepeatFrequency.none) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => _pickDate(until: true),
                  icon: const Icon(Icons.event_available_outlined, size: 18),
                  label: Text(
                    'Повторять до ${DateFormat('d MMMM yyyy', 'ru').format(_until)}',
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'Включая указанную дату. Каждый повтор отмечается отдельно.',
                    style: TextStyle(fontSize: 13, color: Color(0xFF667287)),
                  ),
                ),
              ],
              if (widget.workspace.notes.isNotEmpty) ...[
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _noteId ?? '',
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Связанная заметка',
                  ),
                  items: [
                    const DropdownMenuItem<String>(
                      value: '',
                      child: Text('Без заметки'),
                    ),
                    ...widget.workspace.notes.map(
                      (note) => DropdownMenuItem(
                        value: note.id,
                        child: Text(
                          note.title.isEmpty ? 'Без названия' : note.title,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) =>
                      setState(() => _noteId = value == '' ? null : value),
                ),
              ],
              if (widget.task?.recurrence.frequency != null &&
                  widget.task!.recurrence.frequency != RepeatFrequency.none)
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: Text(
                    'Изменения применятся ко всей серии задач.',
                    style: TextStyle(fontSize: 13, color: Color(0xFF667287)),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      FilledButton.icon(
        onPressed: _saving ? null : _save,
        icon: const Icon(Icons.check, size: 18),
        label: Text(
          _saving
              ? 'Сохранение…'
              : widget.task == null
              ? 'Добавить задачу'
              : 'Сохранить',
        ),
      ),
    ],
  );

  Widget _scheduleChip(TaskSchedule value, String label, IconData icon) =>
      ChoiceChip(
        label: Text(label),
        avatar: Icon(icon, size: 17),
        selected: _schedule == value,
        onSelected: (_) => setState(() {
          _schedule = value;
          if (value != TaskSchedule.day) _frequency = RepeatFrequency.none;
        }),
      );

  String _weekLabel(DateTime day) {
    final monday = weekStart(day);
    final end = addCalendarDays(monday, 6);
    return '${DateFormat('d MMM', 'ru').format(monday)} — ${DateFormat('d MMM', 'ru').format(end)}';
  }
}
