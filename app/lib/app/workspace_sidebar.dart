import 'package:material_ui/material_ui.dart';

import '../features/lists/domain/task_list.dart';
import '../shared/ui/planivro_colors.dart';

class WorkspaceSidebar extends StatelessWidget {
  const WorkspaceSidebar({
    super.key,
    required this.section,
    required this.listId,
    required this.lists,
    required this.onNavigate,
    required this.onCreateList,
    required this.onRenameList,
    required this.onDeleteList,
    required this.onAbout,
    this.onProfile,
    this.accountLabel = 'Профиль',
    this.accountStatus = 'Локальное пространство',
  });
  final String section;
  final String? listId;
  final List<TaskList> lists;
  final void Function(String section, {String? listId}) onNavigate;
  final VoidCallback onCreateList;
  final ValueChanged<TaskList> onRenameList;
  final ValueChanged<TaskList> onDeleteList;
  final VoidCallback onAbout;
  final VoidCallback? onProfile;
  final String accountLabel;
  final String accountStatus;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: PlanivroColors.sidebar,
      border: Border(right: BorderSide(color: PlanivroColors.border)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 28, 16, 28),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: PlanivroColors.blue,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.view_week_rounded,
                  color: Colors.white,
                  size: 21,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Planivro',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.7,
                  ),
                ),
              ),
            ],
          ),
        ),
        _navigation('all', 'Все задачи', Icons.checklist_outlined),
        _navigation('today', 'Сегодня', Icons.wb_sunny_outlined),
        _navigation('week', 'Неделя', Icons.view_week_outlined),
        _navigation('notes', 'Заметки', Icons.description_outlined),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Tooltip(
            message: 'Создать список',
            child: TextButton.icon(
              onPressed: onCreateList,
              icon: const Icon(Icons.add, size: 20),
              label: const Text('Создать список'),
              style: TextButton.styleFrom(
                alignment: Alignment.centerLeft,
                minimumSize: const Size(44, 48),
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            children: [
              if (lists.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    'Списки для личных дел и проектов',
                    style: TextStyle(fontSize: 13, color: PlanivroColors.muted),
                  ),
                ),
              ...lists.map(
                (list) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Material(
                    color: listId == list.id
                        ? PlanivroColors.blueSoft
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    child: ListTile(
                      contentPadding: const EdgeInsets.only(left: 14, right: 0),
                      minLeadingWidth: 12,
                      leading: Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: Color(list.color),
                          shape: BoxShape.circle,
                        ),
                      ),
                      title: Text(
                        list.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14),
                      ),
                      onTap: () => onNavigate('list', listId: list.id),
                      trailing: PopupMenuButton<String>(
                        tooltip: 'Действия со списком',
                        icon: const Icon(Icons.more_horiz, size: 18),
                        onSelected: (action) => action == 'rename'
                            ? onRenameList(list)
                            : onDeleteList(list),
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'rename',
                            child: Text('Переименовать'),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Удалить список'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const Divider(indent: 20, endIndent: 20),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            child: ListTile(
              onTap: onProfile,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 4,
              ),
              leading: const CircleAvatar(
                backgroundColor: PlanivroColors.blueSoft,
                foregroundColor: PlanivroColors.blue,
                child: Icon(Icons.person_outline_rounded),
              ),
              title: Text(
                accountLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                accountStatus,
                maxLines: 2,
                style: const TextStyle(
                  fontSize: 12,
                  color: PlanivroColors.muted,
                ),
              ),
              trailing: onProfile == null
                  ? null
                  : const Icon(Icons.chevron_right, size: 20),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextButton.icon(
                onPressed: onAbout,
                icon: const Icon(Icons.info_outline, size: 17),
                label: const Text('О приложении'),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _navigation(String id, String title, IconData icon) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    child: Material(
      color: section == id ? PlanivroColors.blue : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: ListTile(
        minTileHeight: 48,
        leading: Icon(
          icon,
          size: 21,
          color: section == id ? Colors.white : PlanivroColors.muted,
        ),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: section == id ? FontWeight.w600 : FontWeight.w400,
            color: section == id ? Colors.white : PlanivroColors.ink,
          ),
        ),
        onTap: () => onNavigate(id),
      ),
    ),
  );
}
