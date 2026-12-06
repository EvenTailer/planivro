import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/empty_state.dart';
import '../domain/planivro_note.dart';

class NotesListPane extends StatelessWidget {
  const NotesListPane({
    super.key,
    required this.notes,
    required this.selectedId,
    required this.onSelected,
  });
  final List<PlanivroNote> notes;
  final String? selectedId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    if (notes.isEmpty) {
      return EmptyState(
        icon: Icons.search,
        title: 'Нет совпадений',
        message: 'Измените фильтры или поисковый запрос.',
      );
    }
    return ListView.separated(
      padding: EdgeInsets.only(right: 12, bottom: 16),
      itemCount: notes.length,
      separatorBuilder: (_, _) => SizedBox(height: 6),
      itemBuilder: (_, index) {
        final note = notes[index];
        return Material(
          color: note.id == selectedId
              ? Theme.of(context).colorScheme.primaryContainer
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            selected: note.id == selectedId,
            title: Text(
              note.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              note.plainText.trim().isEmpty
                  ? 'Пустая заметка'
                  : note.plainText.trim(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () => onSelected(note.id),
          ),
        );
      },
    );
  }
}
