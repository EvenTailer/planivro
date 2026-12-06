import 'package:material_ui/material_ui.dart';

import '../domain/note_query.dart';
import 'note_filters.dart';

class NotesBrowserControls extends StatelessWidget {
  const NotesBrowserControls({
    super.key,
    required this.search,
    required this.query,
    required this.resultCount,
    required this.onSearchChanged,
    required this.onQueryChanged,
  });

  final TextEditingController search;
  final NoteQuery query;
  final int resultCount;
  final VoidCallback onSearchChanged;
  final ValueChanged<NoteQuery> onQueryChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        key: const ValueKey('notes-list-search'),
        controller: search,
        textInputAction: TextInputAction.search,
        onChanged: (_) => onSearchChanged(),
        decoration: InputDecoration(
          hintText: 'Найти заметку',
          labelText: 'Поиск заметок',
          floatingLabelBehavior: FloatingLabelBehavior.never,
          prefixIcon: const Icon(Icons.search_rounded, size: 20),
          suffixIcon: search.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Очистить поиск заметок',
                  onPressed: () {
                    search.clear();
                    onSearchChanged();
                  },
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
        ),
      ),
      const SizedBox(height: 8),
      NoteFilters(
        query: query,
        resultCount: resultCount,
        dense: true,
        onChanged: onQueryChanged,
      ),
      const SizedBox(height: 12),
    ],
  );
}
