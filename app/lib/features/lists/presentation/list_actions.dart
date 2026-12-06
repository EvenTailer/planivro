import 'package:material_ui/material_ui.dart';

import '../../../app/workspace/workspace_controller.dart';
import '../../../shared/ui/empty_state.dart';

Future<bool> deleteListWithConfirmation(
  BuildContext context,
  WorkspaceController workspace,
  TaskList list,
) async {
  if (!await confirmDelete(
    context,
    title: 'Удалить список «${list.name}»?',
    message: 'Задачи останутся в «Все задачи», но больше не будут принадлежать этому списку.',
  )) {
    return false;
  }
  try {
    await workspace.deleteList(list.id);
    return true;
  } catch (error) {
    if (context.mounted) showFailure(context, error);
    return false;
  }
}

class ListActions extends StatelessWidget {
  const ListActions({
    super.key,
    required this.onRename,
    required this.onDelete,
  });
  final VoidCallback onRename;
  final VoidCallback onDelete;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      TextButton.icon(
        onPressed: onRename,
        icon: const Icon(Icons.edit_outlined, size: 18),
        label: const Text('Переименовать список'),
      ),
      TextButton.icon(
        onPressed: onDelete,
        icon: const Icon(Icons.delete_outline, size: 18),
        label: const Text('Удалить список'),
      ),
    ],
  );
}
