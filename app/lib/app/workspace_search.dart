import 'package:material_ui/material_ui.dart';

class WorkspaceSearch extends StatelessWidget {
  const WorkspaceSearch({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.notes,
    required this.onChanged,
    required this.onClear,
  });
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool notes;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    focusNode: focusNode,
    onChanged: onChanged,
    decoration: InputDecoration(
      hintText: notes ? 'Найти заметку' : 'Найти задачу',
      prefixIcon: const Icon(Icons.search, size: 20),
      suffixIcon: controller.text.isEmpty
          ? null
          : IconButton(
              tooltip: 'Очистить поиск',
              onPressed: onClear,
              icon: const Icon(Icons.close, size: 18),
            ),
      fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    ),
  );
}
