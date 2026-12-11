import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../tasks/domain/calendar_bounds.dart';
import '../../tasks/domain/task_models.dart';
import '../domain/task_summary.dart';
import 'summary_chart.dart';

Future<TaskOccurrence?> showStatisticsDialog(
  BuildContext context, {
  required DateTime initialDate,
  required TaskSummary Function(SummaryPeriod) readSummary,
  Listenable? updates,
}) => showDialog<TaskOccurrence>(
  context: context,
  builder: (_) => _StatisticsDialog(
    initialDate: initialDate,
    readSummary: readSummary,
    updates: updates,
  ),
);

class _StatisticsDialog extends StatefulWidget {
  const _StatisticsDialog({
    required this.initialDate,
    required this.readSummary,
    required this.updates,
  });

  final DateTime initialDate;
  final TaskSummary Function(SummaryPeriod) readSummary;
  final Listenable? updates;

  @override
  State<_StatisticsDialog> createState() => _StatisticsDialogState();
}

class _StatisticsDialogState extends State<_StatisticsDialog> {
  late DateTime _anchor = dateOnly(widget.initialDate);
  SummaryKind _kind = SummaryKind.week;

  void _select(DateTime anchor, SummaryKind kind) => setState(() {
    _anchor = anchor;
    _kind = kind;
  });

  @override
  Widget build(BuildContext context) {
    final period = SummaryPeriod(_kind, _anchor);
    final now = dateOnly(DateTime.now());
    final update = widget.updates;
    final theme = Theme.of(context);
    final compact = MediaQuery.sizeOf(context).width < 600;
    final content = update == null
        ? _SummaryBody(summary: widget.readSummary(period), period: period)
        : ListenableBuilder(
            listenable: update,
            builder: (context, child) => _SummaryBody(
              summary: widget.readSummary(period),
              period: period,
            ),
          );

    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: compact ? 12 : 32,
        vertical: compact ? 16 : 32,
      ),
      child: SizedBox(
        width: 920,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(compact ? 16 : 24, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Итоги', style: theme.textTheme.headlineSmall),
                  ),
                  IconButton(
                    tooltip: 'Закрыть итоги',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  compact ? 16 : 24,
                  0,
                  compact ? 16 : 24,
                  24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _PeriodControls(
                      period: period,
                      now: now,
                      onKind: (kind) => _select(_anchor, kind),
                      onMove: (delta) =>
                          _select(period.shift(delta).start, _kind),
                      onCurrent: () => _select(now, _kind),
                    ),
                    const SizedBox(height: 16),
                    content,
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PeriodControls extends StatelessWidget {
  const _PeriodControls({
    required this.period,
    required this.now,
    required this.onKind,
    required this.onMove,
    required this.onCurrent,
  });

  final SummaryPeriod period;
  final DateTime now;
  final ValueChanged<SummaryKind> onKind;
  final ValueChanged<int> onMove;
  final VoidCallback onCurrent;

  String get _title {
    if (period.kind == SummaryKind.month) {
      final month = DateFormat('LLLL yyyy', 'ru').format(period.start);
      return '${month[0].toUpperCase()}${month.substring(1)}';
    }
    final last = addCalendarDays(period.endExclusive, -1);
    final begin = period.start.year != last.year
        ? DateFormat('d MMM yyyy', 'ru').format(period.start)
        : period.start.month != last.month
        ? DateFormat('d MMM', 'ru').format(period.start)
        : '${period.start.day}';
    final separator = period.start.month == last.month ? '–' : ' – ';
    return '$begin$separator${DateFormat('d MMM yyyy', 'ru').format(last)}';
  }

  @override
  Widget build(BuildContext context) {
    final week = period.kind == SummaryKind.week;
    final currentLabel = week ? 'Эта неделя' : 'Этот месяц';
    final theme = Theme.of(context);
    final selector = SegmentedButton<SummaryKind>(
      segments: const [
        ButtonSegment(value: SummaryKind.week, label: Text('Неделя')),
        ButtonSegment(value: SummaryKind.month, label: Text('Месяц')),
      ],
      selected: {period.kind},
      onSelectionChanged: (values) => onKind(values.single),
    );
    final pager = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: week ? 'Предыдущая неделя' : 'Предыдущий месяц',
            onPressed: period.start.isAfter(firstSupportedDate)
                ? () => onMove(-1)
                : null,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Flexible(
            child: Semantics(
              liveRegion: true,
              child: Text(
                _title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
          IconButton(
            tooltip: week ? 'Следующая неделя' : 'Следующий месяц',
            onPressed: isSupportedDate(period.endExclusive)
                ? () => onMove(1)
                : null,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        selector,
        pager,
        if (!period.contains(now))
          TextButton(onPressed: onCurrent, child: Text(currentLabel)),
      ],
    );
  }
}

class _SummaryBody extends StatelessWidget {
  const _SummaryBody({required this.summary, required this.period});

  final TaskSummary summary;
  final SummaryPeriod period;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final previous = summary.previousCompletedCount;
    final month = period.kind == SummaryKind.month;
    final progress = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SummaryChart(buckets: summary.buckets, monthly: month),
        if (month && summary.byList.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('Выполнено по спискам', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final list in summary.byList)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(child: Text(list.name)),
                  const SizedBox(width: 16),
                  Text('${list.count}', style: theme.textTheme.titleSmall),
                ],
              ),
            ),
        ],
        if (summary.hasUndatedCompletions) ...[
          const SizedBox(height: 16),
          Text(
            'У некоторых задач дата выполнения недоступна. В итогах учитываются записанные даты.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
    final openTasks = _OpenTasks(tasks: summary.openTasks);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 32,
          runSpacing: 16,
          children: [
            _Metric(label: 'Выполнено', count: summary.completedCount),
            _Metric(
              label: 'Осталось по плану',
              count: summary.openTasks.length,
            ),
            if (month && previous != null)
              _Metric(
                label: 'Выполнено месяцем ранее',
                count: previous,
                detail: 'По записанным датам',
              ),
          ],
        ),
        const Divider(height: 40),
        LayoutBuilder(
          builder: (context, bounds) => bounds.maxWidth >= 720
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: progress),
                    const SizedBox(width: 32),
                    Expanded(flex: 2, child: openTasks),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [progress, const Divider(height: 40), openTasks],
                ),
        ),
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.count, this.detail});

  final String label;
  final int count;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$count', style: theme.textTheme.headlineMedium),
        Text(label, style: theme.textTheme.bodyMedium),
        if (detail case final text?)
          Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

class _OpenTasks extends StatelessWidget {
  const _OpenTasks({required this.tasks});

  final List<TaskOccurrence> tasks;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Незавершённые задачи', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (tasks.isEmpty)
          Text(
            'Открытых задач на этот период нет',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        for (final row in tasks)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(row.task.title),
            subtitle: Text(_description(row)),
            trailing: Icon(
              row.task.repeats
                  ? Icons.calendar_month_outlined
                  : Icons.chevron_right_rounded,
              size: 20,
            ),
            onTap: () => Navigator.pop(context, row),
          ),
      ],
    );
  }

  String _description(TaskOccurrence occurrence) {
    final date = _date(occurrence);
    return occurrence.task.repeats ? '$date · Перенести повтор' : date;
  }

  String _date(TaskOccurrence occurrence) {
    final date = occurrence.date;
    if (date == null) return 'Без даты';
    if (occurrence.task.schedule == TaskSchedule.week) {
      return 'На неделю с ${DateFormat('d MMM', 'ru').format(date)}';
    }
    return DateFormat('d MMMM', 'ru').format(date);
  }
}
