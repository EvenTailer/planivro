import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:intl/intl.dart';

import '../../../app/planivro_theme.dart';
import '../../../core/database/workspace_controller.dart';

/// Stays outside the task scroll area, including when the keyboard is open.
class QuickTaskComposer extends StatefulWidget {
  const QuickTaskComposer({
    super.key,
    required this.workspace,
    required this.week,
    this.date,
    this.listId,
    required this.defaultSchedule,
  });
  final WorkspaceController workspace;
  final DateTime week;
  final DateTime? date;
  final String? listId;
  final TaskSchedule defaultSchedule;

  @override
  State<QuickTaskComposer> createState() => _QuickTaskComposerState();
}

class _QuickTaskComposerState extends State<QuickTaskComposer> {
  final _title = TextEditingController();
  final _focus = FocusNode();
  final _optionsScroll = ScrollController();
  late TaskSchedule _schedule = widget.defaultSchedule;
  late DateTime _date = widget.date ?? widget.week;
  late String? _listId = widget.listId;
  String? _time;
  RecurrenceRule _repeat = const RecurrenceRule();
  bool _saving = false;
  String? _error;

  @override
  void didUpdateWidget(QuickTaskComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Moving to another week must not silently discard a drafted task.
    if (_title.text.isEmpty && oldWidget.week != widget.week) {
      if (_schedule == TaskSchedule.week) {
        _date = widget.week;
      } else if (_schedule == TaskSchedule.day &&
          weekStart(_date) == oldWidget.week) {
        _date = addCalendarDays(widget.week, _date.weekday - 1);
      }
    }
    if (_title.text.isEmpty &&
        oldWidget.defaultSchedule != widget.defaultSchedule) {
      _schedule = widget.defaultSchedule;
      _date = widget.date ?? widget.week;
      _time = null;
      _repeat = const RecurrenceRule();
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _focus.dispose();
    _optionsScroll.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Введите название задачи');
      _focus.requestFocus();
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.workspace.saveTask(
        PlanivroTask(
          title: title,
          listId: _listId,
          schedule: _schedule,
          plannedDate: _schedule == TaskSchedule.unscheduled ? null : _date,
          scheduledTime: _schedule == TaskSchedule.day ? _time : null,
          recurrence: _repeat,
        ),
      );
      if (!mounted) return;
      _title.clear();
      setState(() {
        _saving = false;
        _time = null;
        _repeat = const RecurrenceRule();
      });
      _focus.requestFocus();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Задача добавлена · $_dateLabel'),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Не удалось добавить задачу. Текст остался в строке — попробуйте ещё раз.';
        });
        _focus.requestFocus();
      }
    }
  }

  void _setSchedule(TaskSchedule schedule, DateTime date) {
    setState(() {
      _schedule = schedule;
      _date = date;
      if (schedule != TaskSchedule.day) {
        _time = null;
        _repeat = const RecurrenceRule();
      }
      if (_repeat.until != null && _repeat.until!.isBefore(date)) {
        _repeat = RecurrenceRule(
          frequency: _repeat.frequency,
          weekdays: _repeat.weekdays,
          until: addCalendarDays(date, 30),
        );
      }
    });
  }

  Future<void> _dateAction(String action) async {
    final today = dateOnly(DateTime.now());
    switch (action) {
      case 'none':
        _setSchedule(TaskSchedule.unscheduled, today);
      case 'today':
        _setSchedule(TaskSchedule.day, today);
      case 'tomorrow':
        _setSchedule(TaskSchedule.day, addCalendarDays(today, 1));
      case 'week':
        _setSchedule(TaskSchedule.week, widget.week);
      case 'pick':
        final selected = await showDatePicker(
          context: context,
          initialDate: _date,
          firstDate: DateTime(2020),
          lastDate: DateTime(2100),
        );
        if (selected != null && mounted) {
          _setSchedule(TaskSchedule.day, selected);
        }
    }
  }

  Future<void> _pickTime() async {
    if (_schedule != TaskSchedule.day) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Сначала выберите конкретный день в параметре даты.'),
        ),
      );
      return;
    }
    _focus.unfocus();
    final parts = _time?.split(':');
    final result = await showTimePicker(
      context: context,
      initialEntryMode: TimePickerEntryMode.input,
      initialTime: parts == null
          ? TimeOfDay.now()
          : TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])),
    );
    if (result != null && mounted) {
      setState(
        () => _time =
            '${result.hour.toString().padLeft(2, '0')}:${result.minute.toString().padLeft(2, '0')}',
      );
    }
  }

  Future<void> _pickRepeat() async {
    if (_schedule != TaskSchedule.day) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Для повторений выберите конкретный день в параметре даты.',
          ),
        ),
      );
      return;
    }
    _focus.unfocus();
    final result = await showDialog<RecurrenceRule>(
      context: context,
      builder: (_) => _RepeatDialog(start: _date, rule: _repeat),
    );
    if (result != null && mounted) setState(() => _repeat = result);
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
                  constraints: const BoxConstraints(minHeight: 40),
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

  String get _dateLabel => switch (_schedule) {
    TaskSchedule.unscheduled => 'Без даты',
    TaskSchedule.day => DateFormat(
      _date.year == DateTime.now().year ? 'd MMM' : 'd MMM yyyy',
      'ru',
    ).format(_date),
    TaskSchedule.week =>
      'На неделю с ${DateFormat('d MMM', 'ru').format(weekStart(_date))}',
  };

  @override
  Widget build(BuildContext context) {
    final list = widget.workspace.lists
        .where((l) => l.id == _listId)
        .firstOrNull;
    return Container(
      key: const ValueKey('quick-task-composer'),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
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
              const Padding(
                padding: EdgeInsets.only(right: 8),
                child: Icon(Icons.add, size: 22, color: PlanivroColors.blue),
              ),
              Expanded(
                child: TextField(
                  key: const ValueKey('quick-task-title'),
                  controller: _title,
                  focusNode: _focus,
                  enabled: !_saving,
                  maxLength: 300,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _save(),
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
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
          ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(
              dragDevices: {
                PointerDeviceKind.touch,
                PointerDeviceKind.mouse,
                PointerDeviceKind.trackpad,
              },
            ),
            child: Scrollbar(
              controller: _optionsScroll,
              thumbVisibility: true,
              scrollbarOrientation: ScrollbarOrientation.bottom,
              child: SingleChildScrollView(
                controller: _optionsScroll,
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Tooltip(
                      message: 'Выбрать список задачи',
                      child: TextButton(
                        onPressed: _saving
                            ? null
                            : () async {
                                final id = await _choose('Список задачи', [
                                  ('', 'Без списка'),
                                  ...widget.workspace.lists.map(
                                    (l) => (l.id, l.name),
                                  ),
                                ]);
                                if (id != null && mounted) {
                                  setState(
                                    () => _listId = id.isEmpty ? null : id,
                                  );
                                }
                              },
                        child: _option(
                          Icons.list_alt_outlined,
                          list?.name ?? 'Без списка',
                        ),
                      ),
                    ),
                    Tooltip(
                      message: 'Выбрать дату задачи',
                      child: TextButton(
                        onPressed: _saving
                            ? null
                            : () async {
                                final action = await _choose('Когда сделать', [
                                  ('none', 'Без даты'),
                                  ('today', 'Сегодня'),
                                  ('tomorrow', 'Завтра'),
                                  (
                                    'week',
                                    'На выбранную неделю с ${DateFormat('d MMM', 'ru').format(widget.week)}',
                                  ),
                                  ('pick', 'Выбрать день…'),
                                ]);
                                if (action != null && mounted) {
                                  await _dateAction(action);
                                }
                              },
                        child: _option(
                          Icons.calendar_today_outlined,
                          _dateLabel,
                          selected: _schedule != TaskSchedule.unscheduled,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _saving ? null : _pickTime,
                      child: _option(Icons.schedule, _time ?? 'Время'),
                    ),
                    if (_time != null)
                      IconButton(
                        tooltip: 'Убрать время задачи',
                        onPressed: _saving
                            ? null
                            : () => setState(() => _time = null),
                        icon: const Icon(Icons.close, size: 16),
                      ),
                    Tooltip(
                      message: 'Системные уведомления ещё не подключены',
                      child: _option(
                        Icons.notifications_none,
                        'Напомнить · скоро',
                        disabled: true,
                      ),
                    ),
                    TextButton(
                      onPressed: _saving ? null : _pickRepeat,
                      child: _option(
                        Icons.repeat,
                        _repeat.frequency == RepeatFrequency.none
                            ? 'Повтор'
                            : _repeat.frequency == RepeatFrequency.daily
                            ? 'Каждый день'
                            : 'По дням недели',
                        selected: _repeat.frequency != RepeatFrequency.none,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_schedule == TaskSchedule.week)
            const Text(
              'Одна задача на неделю, без привязки к дню',
              style: TextStyle(fontSize: 11, color: PlanivroColors.muted),
            ),
          if (_error != null)
            Text(
              _error!,
              style: const TextStyle(color: Colors.red, fontSize: 12),
            ),
        ],
      ),
    );
  }

  Widget _option(
    IconData icon,
    String text, {
    bool selected = false,
    bool disabled = false,
  }) => Container(
    constraints: const BoxConstraints(minHeight: 44, maxWidth: 255),
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 17,
          color: selected ? PlanivroColors.blue : PlanivroColors.muted,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: disabled
                  ? PlanivroColors.muted
                  : selected
                  ? PlanivroColors.blue
                  : PlanivroColors.ink,
            ),
          ),
        ),
      ],
    ),
  );
}

class _RepeatDialog extends StatefulWidget {
  const _RepeatDialog({required this.start, required this.rule});
  final DateTime start;
  final RecurrenceRule rule;
  @override
  State<_RepeatDialog> createState() => _RepeatDialogState();
}

class _RepeatDialogState extends State<_RepeatDialog> {
  late RepeatFrequency _frequency = widget.rule.frequency;
  late final Set<int> _days = widget.rule.weekdays.isEmpty
      ? {widget.start.weekday}
      : {...widget.rule.weekdays};
  late DateTime _until = widget.rule.until ?? addCalendarDays(widget.start, 30);
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Повторение задачи'),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<RepeatFrequency>(
              initialValue: _frequency,
              isExpanded: true,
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
              onChanged: (v) => setState(() => _frequency = v!),
            ),
            if (_frequency == RepeatFrequency.weekly) ...[
              const SizedBox(height: 16),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: List.generate(
                  7,
                  (i) => SizedBox(
                    width: 80,
                    child: FilterChip(
                      label: Text(
                        const ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'][i],
                      ),
                      selected: _days.contains(i + 1),
                      onSelected: (selected) => setState(() {
                        if (selected) {
                          _days.add(i + 1);
                        } else {
                          _days.remove(i + 1);
                        }
                      }),
                    ),
                  ),
                ),
              ),
            ],
            if (_frequency != RepeatFrequency.none) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                icon: const Icon(Icons.event, size: 18),
                label: Text(
                  'Повторять до ${DateFormat('d MMM yyyy', 'ru').format(_until)}',
                ),
                onPressed: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: _until,
                    firstDate: widget.start,
                    lastDate: DateTime(2100),
                  );
                  if (date != null && mounted) setState(() => _until = date);
                },
              ),
              const Text(
                'Включая указанную дату. Каждый повтор отмечается отдельно.',
                style: TextStyle(fontSize: 12, color: PlanivroColors.muted),
              ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      FilledButton(
        onPressed: _frequency == RepeatFrequency.weekly && _days.isEmpty
            ? null
            : () => Navigator.pop(
                context,
                RecurrenceRule(
                  frequency: _frequency,
                  weekdays: _days,
                  until: _frequency == RepeatFrequency.none ? null : _until,
                ),
              ),
        child: const Text('Применить'),
      ),
    ],
  );
}
