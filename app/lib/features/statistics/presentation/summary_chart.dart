import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/planivro_theme_tokens.dart';
import '../../tasks/domain/task_models.dart';
import '../domain/task_summary.dart';

class SummaryChart extends StatelessWidget {
  const SummaryChart({super.key, required this.buckets, required this.monthly});

  final List<SummaryBucket> buckets;
  final bool monthly;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final max = buckets.fold(0, (peak, bucket) => math.max(peak, bucket.count));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          monthly ? 'Выполнено по неделям' : 'Выполнено по дням',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        if (max == 0)
          Text(
            'В этом периоде нет задач с записанной датой выполнения',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          )
        else
          DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              border: Border.all(color: theme.colorScheme.outlineVariant),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
              child: LayoutBuilder(
                builder: (context, bounds) {
                  final scaler = MediaQuery.textScalerOf(context);
                  final horizontal =
                      bounds.maxWidth / buckets.length < scaler.scale(12) * 2.6;
                  if (horizontal) {
                    return Column(
                      children: [
                        for (final bucket in buckets)
                          _BucketRow(
                            label: _label(bucket),
                            semanticLabel: _semanticLabel(bucket),
                            count: bucket.count,
                            fraction: bucket.count / max,
                          ),
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final bucket in buckets)
                        Expanded(
                          child: _BucketBar(
                            label: _label(bucket),
                            semanticLabel: _semanticLabel(bucket),
                            count: bucket.count,
                            fraction: bucket.count / max,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
      ],
    );
  }

  String _label(SummaryBucket bucket) {
    if (!monthly) return DateFormat('EEE', 'ru').format(bucket.start);
    final last = addCalendarDays(bucket.endExclusive, -1);
    return bucket.start.day == last.day
        ? '${last.day}'
        : '${bucket.start.day}–${last.day}';
  }

  String _semanticLabel(SummaryBucket bucket) {
    final start = DateFormat('d MMMM', 'ru').format(bucket.start);
    final last = addCalendarDays(bucket.endExclusive, -1);
    final range = last == bucket.start
        ? start
        : '$start – ${DateFormat('d MMMM', 'ru').format(last)}';
    return '$range, выполнено: ${bucket.count}';
  }
}

class _BucketBar extends StatelessWidget {
  const _BucketBar({
    required this.label,
    required this.semanticLabel,
    required this.count,
    required this.fraction,
  });

  final String label;
  final String semanticLabel;
  final int count;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = count > 0
        ? PlanivroThemeTokens.of(context).softCompletionInk
        : theme.colorScheme.outlineVariant;
    return Semantics(
      label: semanticLabel,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$count', style: theme.textTheme.labelMedium),
          const SizedBox(height: 4),
          Container(
            width: 20,
            height: count == 0 ? 1 : math.max(4.0, 72 * fraction),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _BucketRow extends StatelessWidget {
  const _BucketRow({
    required this.label,
    required this.semanticLabel,
    required this.count,
    required this.fraction,
  });

  final String label;
  final String semanticLabel;
  final int count;
  final double fraction;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    excludeSemantics: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: MediaQuery.textScalerOf(context).scale(44),
            child: Text(label),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                minHeight: 6,
                value: fraction,
                color: PlanivroThemeTokens.of(context).softCompletionInk,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text('$count'),
        ],
      ),
    ),
  );
}
