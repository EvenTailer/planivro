import 'package:material_ui/material_ui.dart';

import '../features/lists/presentation/list_actions.dart';

class WorkspaceHeader extends StatelessWidget {
  const WorkspaceHeader({
    super.key,
    required this.title,
    required this.desktop,
    required this.compact,
    required this.onMenu,
    required this.onAddNote,
    this.onRenameList,
    this.onDeleteList,
  });
  final String title;
  final bool desktop;
  final bool compact;
  final VoidCallback onMenu;
  final VoidCallback? onAddNote;
  final VoidCallback? onRenameList;
  final VoidCallback? onDeleteList;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      border: Border(
        bottom: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
    ),
    padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 20, vertical: 10),
    child: Column(
      children: [
        Row(
          children: [
            if (!desktop)
              IconButton(
                tooltip: 'Открыть меню',
                onPressed: onMenu,
                icon: const Icon(Icons.menu_rounded, size: 20),
              ),
            Expanded(
              child: Text(
                title,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (onAddNote != null)
              if (compact)
                IconButton(
                  tooltip: 'Добавить заметку',
                  onPressed: onAddNote,
                  icon: const Icon(Icons.note_add_outlined, size: 20),
                )
              else
                Tooltip(
                  message: 'Добавить заметку',
                  child: OutlinedButton.icon(
                    onPressed: onAddNote,
                    icon: const Icon(Icons.note_add_outlined, size: 18),
                    label: const Text('Добавить заметку'),
                  ),
                ),
          ],
        ),
        if (onRenameList != null && onDeleteList != null)
          ListActions(onRename: onRenameList!, onDelete: onDeleteList!),
      ],
    ),
  );
}
