import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../tasks/domain/calendar_bounds.dart';
import '../domain/note_query.dart';

class NoteFilters extends StatelessWidget {
  const NoteFilters({
    super.key,
    required this.query,
    required this.resultCount,
    required this.onChanged,
    this.dense = false,
  });
  final NoteQuery query;
  final int resultCount;
  final ValueChanged<NoteQuery> onChanged;
  final bool dense;

  Future<void> _period(BuildContext context) async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: firstSupportedDate,
      lastDate: lastSupportedDate,
      initialDateRange: query.updatedFrom == null || query.updatedUntil == null
          ? null
          : DateTimeRange(start: query.updatedFrom!, end: query.updatedUntil!),
      helpText: 'Когда заметка была изменена',
      saveText: 'Выбрать',
    );
    if (range != null) {
      onChanged(
        query.copyWith(updatedFrom: range.start, updatedUntil: range.end),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = dense || MediaQuery.sizeOf(context).width < 700;
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        PopupMenuButton<NoteContentFilter>(
          tooltip: 'Фильтр заметок',
          initialValue: query.content,
          onSelected: (value) => onChanged(query.copyWith(content: value)),
          itemBuilder: (_) => [
            for (final value in NoteContentFilter.values)
              CheckedPopupMenuItem(
                value: value,
                checked: query.content == value,
                child: Text(_contentLabel(value)),
              ),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.filter_list_rounded,
                  size: 18,
                  color: query.content == NoteContentFilter.all
                      ? null
                      : Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(compact ? 'Фильтры' : _contentLabel(query.content)),
                if (!compact) ...[const Icon(Icons.expand_more, size: 16)],
              ],
            ),
          ),
        ),
        PopupMenuButton<NoteSort>(
          tooltip: 'Сортировка заметок',
          initialValue: query.sort,
          onSelected: (sort) => onChanged(query.copyWith(sort: sort)),
          itemBuilder: (_) => [
            for (final sort in NoteSort.values)
              CheckedPopupMenuItem(
                value: sort,
                checked: query.sort == sort,
                child: Text(_sortLabel(sort)),
              ),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.sort_rounded, size: 18),
                if (!compact) ...[
                  const SizedBox(width: 8),
                  Text(_sortLabel(query.sort)),
                  const Icon(Icons.expand_more, size: 16),
                ],
              ],
            ),
          ),
        ),
        if (compact)
          IconButton(
            tooltip: 'Период изменения',
            onPressed: () => _period(context),
            icon: Icon(
              Icons.date_range_outlined,
              size: 20,
              color: query.hasFilters
                  ? Theme.of(context).colorScheme.primary
                  : null,
            ),
          )
        else
          TextButton.icon(
            onPressed: () => _period(context),
            icon: const Icon(Icons.date_range_outlined, size: 18),
            label: Text(_periodLabel),
          ),
        Text(
          'Заметок: $resultCount',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (query.hasFilters)
          TextButton(
            onPressed: () => onChanged(NoteQuery(sort: query.sort)),
            child: const Text('Сбросить'),
          ),
      ],
    );
  }

  String get _periodLabel {
    final from = query.updatedFrom;
    final until = query.updatedUntil;
    String label(DateTime date) => DateFormat('d MMM yyyy', 'ru').format(date);
    if (from == null && until == null) return 'Период изменения';
    if (from == null) return 'До ${label(until!)}';
    if (until == null) return 'С ${label(from)}';
    return '${label(from)} — ${label(until)}';
  }

  String _contentLabel(NoteContentFilter value) => switch (value) {
    NoteContentFilter.all => 'Все заметки',
    NoteContentFilter.nonempty => 'С текстом',
    NoteContentFilter.empty => 'Пустые',
  };
  String _sortLabel(NoteSort value) => switch (value) {
    NoteSort.updated => 'Недавно изменённые',
    NoteSort.title => 'По названию',
  };
}
