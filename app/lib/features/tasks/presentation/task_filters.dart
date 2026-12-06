import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../lists/domain/task_list.dart';
import '../domain/calendar_bounds.dart';
import '../domain/task_models.dart';
import '../domain/task_query.dart';
import 'task_priority_ui.dart';
import '../../../shared/ui/glass_surface.dart';

const _statusLabels = {
  TaskStatusFilter.active: 'Активные',
  TaskStatusFilter.completed: 'Выполненные',
  TaskStatusFilter.all: 'Все задачи',
};
const _scheduleLabels = {
  TaskSchedule.unscheduled: 'Без даты',
  TaskSchedule.day: 'На определённый день',
  TaskSchedule.week: 'На неделю',
};
const _sortLabels = {
  TaskSort.date: 'По дате',
  TaskSort.title: 'По названию',
  TaskSort.priority: 'По приоритету',
  TaskSort.updated: 'Недавно изменённые',
};

class TaskFilters extends StatelessWidget {
  const TaskFilters({
    super.key,
    required this.query,
    required this.lists,
    required this.resultCount,
    required this.onChanged,
    this.compact = false,
  });
  final TaskQuery query;
  final List<TaskList> lists;
  final int resultCount;
  final ValueChanged<TaskQuery> onChanged;
  final bool compact;

  Future<void> _openFilters(BuildContext context) async {
    final selected = await showDialog<TaskQuery>(
      context: context,
      builder: (_) => _TaskFilterDialog(query: query, lists: lists),
    );
    if (selected != null && context.mounted) onChanged(selected);
  }

  @override
  Widget build(BuildContext context) => compact
      ? Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              label:
                  'Активных фильтров: ${query.activeFilters}. Задач: $resultCount',
              child: OutlinedButton.icon(
                key: const ValueKey('task-filters'),
                onPressed: () => _openFilters(context),
                label: Text(
                  query.activeFilters == 0
                      ? 'Фильтры'
                      : 'Фильтры · ${query.activeFilters}',
                ),
                icon: Icon(
                  Icons.tune,
                  size: 20,
                  color: query.activeFilters == 0
                      ? null
                      : Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
            SizedBox(width: 44, height: 44, child: _sortMenu()),
          ],
        )
      : Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              key: const ValueKey('task-filters'),
              onPressed: () => _openFilters(context),
              icon: const Icon(Icons.tune, size: 18),
              label: Text(
                query.activeFilters == 0
                    ? 'Фильтры'
                    : 'Фильтры · ${query.activeFilters}',
              ),
            ),
            _statusMenu(),
            _sortMenu(),
            Text(
              'Задач: $resultCount',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (query.activeFilters > 0)
              TextButton(
                onPressed: () => onChanged(TaskQuery(sort: query.sort)),
                child: const Text('Сбросить'),
              ),
          ],
        );

  Widget _sortMenu() => PopupMenuButton<TaskSort>(
    tooltip: 'Сортировка задач',
    initialValue: query.sort,
    onSelected: (sort) => onChanged(query.copyWith(sort: sort)),
    itemBuilder: (_) => [
      for (final sort in TaskSort.values)
        CheckedPopupMenuItem(
          value: sort,
          checked: query.sort == sort,
          child: Text(_sortLabels[sort]!),
        ),
    ],
    padding: compact ? EdgeInsets.zero : const EdgeInsets.all(8),
    icon: compact ? const Icon(Icons.sort, size: 20) : null,
    child: compact
        ? null
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.sort, size: 18),
                const SizedBox(width: 8),
                Text(_sortLabels[query.sort]!),
                const Icon(Icons.expand_more, size: 16),
              ],
            ),
          ),
  );

  Widget _statusMenu() => PopupMenuButton<TaskStatusFilter>(
    tooltip: 'Состояние задач',
    initialValue: query.status,
    onSelected: (status) => onChanged(query.copyWith(status: status)),
    itemBuilder: (_) => [
      for (final status in TaskStatusFilter.values)
        CheckedPopupMenuItem(
          value: status,
          checked: query.status == status,
          child: Text(_statusLabels[status]!),
        ),
    ],
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.checklist_rounded, size: 18),
          const SizedBox(width: 8),
          Text(_statusLabels[query.status]!),
          const Icon(Icons.expand_more_rounded, size: 16),
        ],
      ),
    ),
  );
}

class _TaskFilterDialog extends StatefulWidget {
  const _TaskFilterDialog({required this.query, required this.lists});
  final TaskQuery query;
  final List<TaskList> lists;
  @override
  State<_TaskFilterDialog> createState() => _TaskFilterDialogState();
}

class _TaskFilterDialogState extends State<_TaskFilterDialog> {
  late TaskQuery _query = widget.query;
  String get _periodLabel {
    final from = _query.from;
    final until = _query.until;
    String label(DateTime date) => DateFormat('d MMM yyyy', 'ru').format(date);
    if (from == null && until == null) return 'Выбрать период';
    if (from == null) return 'До ${label(until!)}';
    if (until == null) return 'С ${label(from)}';
    return '${label(from)} — ${label(until)}';
  }

  Future<void> _dates() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: firstSupportedDate,
      lastDate: lastSupportedDate,
      initialDateRange: _query.from == null || _query.until == null
          ? null
          : DateTimeRange(start: _query.from!, end: _query.until!),
      helpText: 'Период выполнения',
      saveText: 'Выбрать',
    );
    if (range != null && mounted) {
      setState(
        () => _query = _query.copyWith(from: range.start, until: range.end),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 460,
          maxHeight: MediaQuery.sizeOf(context).height * .86,
        ),
        child: GlassSurface(
          radius: 24,
          child: ColoredBox(
            color: scheme.surface.withValues(alpha: .92),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.tune_rounded,
                          color: scheme.primary,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'Фильтры задач',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Закрыть фильтры',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Оставьте в фокусе то, что нужно сейчас',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 24),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _field(
                            'Статус',
                            _query.status.name,
                            {
                              for (final item in _statusLabels.entries)
                                item.key.name: item.value,
                            },
                            (value) => _query = _query.copyWith(
                              status: TaskStatusFilter.values.byName(value),
                            ),
                          ),
                          _field(
                            'Приоритет',
                            _query.priority?.name ?? '*',
                            {
                              '*': 'Любой приоритет',
                              for (final value in TaskPriority.values)
                                value.name: priorityLabel(value),
                            },
                            (value) => _query = _query.copyWith(
                              priority: value == '*'
                                  ? null
                                  : TaskPriority.values.byName(value),
                              clearPriority: value == '*',
                            ),
                          ),
                          _field(
                            'Список',
                            _query.withoutList ? '' : _query.listId ?? '*',
                            {
                              '*': 'Все списки',
                              '': 'Без списка',
                              for (final list in widget.lists)
                                list.id: list.name,
                            },
                            (value) => _query = _query.copyWith(
                              listId: value == '*' || value == ''
                                  ? null
                                  : value,
                              clearList: value == '*' || value == '',
                              withoutList: value == '',
                            ),
                          ),
                          _field(
                            'Планирование',
                            _query.schedule?.name ?? '*',
                            {
                              '*': 'Любое планирование',
                              for (final item in _scheduleLabels.entries)
                                item.key.name: item.value,
                            },
                            (value) => _query = _query.copyWith(
                              schedule: value == '*'
                                  ? null
                                  : TaskSchedule.values.byName(value),
                              clearSchedule: value == '*',
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _dates,
                            icon: const Icon(Icons.date_range, size: 18),
                            label: Text(_periodLabel),
                          ),
                          if (_query.from != null || _query.until != null)
                            TextButton(
                              onPressed: () => setState(
                                () =>
                                    _query = _query.copyWith(clearDates: true),
                              ),
                              child: const Text('Убрать период'),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (_query.activeFilters > 0)
                        TextButton(
                          onPressed: () => setState(
                            () => _query = TaskQuery(sort: _query.sort),
                          ),
                          child: const Text('Сбросить'),
                        ),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Отмена'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(context, _query),
                        child: const Text('Применить'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(
    String label,
    String value,
    Map<String, String> choices,
    ValueChanged<String> changed,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 6),
        Semantics(
          label: label,
          child: DropdownButtonFormField<String>(
            key: ValueKey('filter-$label-$value'),
            initialValue: choices.containsKey(value) ? value : '*',
            decoration: InputDecoration(
              fillColor: Theme.of(context).colorScheme.surfaceContainerLow
                  .withValues(alpha: .72),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
            ),
            isExpanded: true,
            items: [
              for (final item in choices.entries)
                DropdownMenuItem(
                  value: item.key,
                  child: Text(item.value, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => changed(value));
            },
          ),
        ),
      ],
    ),
  );
}
