import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../shared/ui/empty_state.dart';
import '../../../shared/ui/planivro_theme_tokens.dart';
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
    final scheme = Theme.of(context).colorScheme;
    final tokens = PlanivroThemeTokens.of(context);
    if (notes.isEmpty) {
      return EmptyState(
        icon: Icons.search,
        title: 'Нет совпадений',
        message: 'Измените фильтры или поисковый запрос.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 88),
      itemCount: notes.length,
      separatorBuilder: (_, _) => SizedBox(height: 6),
      itemBuilder: (_, index) {
        final note = notes[index];
        final selected = note.id == selectedId;
        final colorIndex = note.id.codeUnits.fold(
          0,
          (int hash, int code) => (hash * 31 + code) & 0x7fffffff,
        );
        return Material(
          color: selected ? tokens.selection : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            selected: selected,
            selectedColor: tokens.selectionInk,
            minLeadingWidth: 18,
            horizontalTitleGap: 10,
            leading: Container(
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: tokens.cardSurface(colorIndex),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                Icons.description_outlined,
                size: 16,
                color: tokens.cardInk(colorIndex),
              ),
            ),
            title: Text(
              note.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 6),
                Text(
                  note.plainText.trim().isEmpty
                      ? 'Пустая заметка'
                      : note.plainText.trim(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected
                        ? tokens.selectionInk
                        : scheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  DateFormat(
                    'd MMM yyyy, HH:mm',
                    'ru',
                  ).format(note.updatedAt.toLocal()),
                  style: TextStyle(
                    color: selected
                        ? tokens.selectionInk
                        : scheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            onTap: () => onSelected(note.id),
          ),
        );
      },
    );
  }
}
