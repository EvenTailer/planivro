import 'planivro_note.dart';

enum NoteContentFilter { all, nonempty, empty }

enum NoteSort { updated, title }

class NoteQuery {
  const NoteQuery({
    this.content = NoteContentFilter.all,
    this.sort = NoteSort.updated,
    this.updatedFrom,
    this.updatedUntil,
  });
  final NoteContentFilter content;
  final NoteSort sort;
  final DateTime? updatedFrom;
  final DateTime? updatedUntil;
  bool get hasFilters =>
      content != NoteContentFilter.all ||
      updatedFrom != null ||
      updatedUntil != null;

  NoteQuery copyWith({
    NoteContentFilter? content,
    NoteSort? sort,
    DateTime? updatedFrom,
    DateTime? updatedUntil,
    bool clearDates = false,
  }) => NoteQuery(
    content: content ?? this.content,
    sort: sort ?? this.sort,
    updatedFrom: clearDates ? null : updatedFrom ?? this.updatedFrom,
    updatedUntil: clearDates ? null : updatedUntil ?? this.updatedUntil,
  );

  List<PlanivroNote> apply(Iterable<PlanivroNote> notes, {String search = ''}) {
    final term = search.trim().toLowerCase();
    DateTime day(DateTime value) =>
        DateTime(value.year, value.month, value.day);
    if (updatedFrom != null &&
        updatedUntil != null &&
        day(updatedUntil!).isBefore(day(updatedFrom!))) {
      throw ArgumentError('Конец периода раньше начала');
    }
    final result = notes.where((note) {
      final empty = note.plainText.trim().isEmpty;
      final updated = day(note.updatedAt.toLocal());
      return (content != NoteContentFilter.empty || empty) &&
          (content != NoteContentFilter.nonempty || !empty) &&
          '${note.title} ${note.plainText}'.toLowerCase().contains(term) &&
          (updatedFrom == null || !updated.isBefore(day(updatedFrom!))) &&
          (updatedUntil == null || !updated.isAfter(day(updatedUntil!)));
    }).toList();
    result.sort((a, b) {
      final order = sort == NoteSort.updated
          ? b.updatedAt.compareTo(a.updatedAt)
          : a.title.toLowerCase().compareTo(b.title.toLowerCase());
      return order == 0 ? a.id.compareTo(b.id) : order;
    });
    return result;
  }
}
