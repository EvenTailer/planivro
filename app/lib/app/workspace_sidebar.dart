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
    this.onSettings,
    this.onAdministration,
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
  final VoidCallback? onSettings;
  final VoidCallback? onAdministration;
  final String accountLabel;
  final String accountStatus;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surfaceContainerLow,
    child: Container(
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16, 18, 16, 20),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: PlanivroColors.blue,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.view_week_rounded,
                    color: Theme.of(context).colorScheme.surface,
                    size: 18,
                  ),
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Planivro',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.7,
                    ),
                  ),
                ),
              ],
            ),
          ),
          _navigation(context, 'all', 'Все задачи', Icons.checklist_outlined),
          _navigation(context, 'today', 'Сегодня', Icons.wb_sunny_outlined),
          _navigation(context, 'week', 'Неделя', Icons.view_week_outlined),
          _navigation(context, 'notes', 'Заметки', Icons.description_outlined),
          SizedBox(height: 16),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Tooltip(
              message: 'Создать список',
              child: TextButton.icon(
                onPressed: onCreateList,
                icon: Icon(Icons.add, size: 20),
                label: Text('Создать список'),
                style: TextButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  minimumSize: Size(44, 48),
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.symmetric(horizontal: 10),
              children: [
                if (lists.isEmpty)
                  Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Списки для личных дел и проектов',
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ...lists.map(
                  (list) => Padding(
                    padding: EdgeInsets.only(bottom: 4),
                    child: Material(
                      color: listId == list.id
                          ? Theme.of(context).colorScheme.primaryContainer
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      child: ListTile(
                        contentPadding: EdgeInsets.only(left: 14, right: 0),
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
                          style: TextStyle(fontSize: 14),
                        ),
                        onTap: () => onNavigate('list', listId: list.id),
                        trailing: PopupMenuButton<String>(
                          tooltip: 'Действия со списком',
                          icon: Icon(Icons.more_horiz, size: 18),
                          onSelected: (action) => action == 'rename'
                              ? onRenameList(list)
                              : onDeleteList(list),
                          itemBuilder: (_) => [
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
          Divider(indent: 16, endIndent: 16),
          if (onAdministration != null)
            ListTile(
              dense: true,
              leading: Icon(Icons.admin_panel_settings_outlined, size: 18),
              title: Text('Управление'),
              onTap: onAdministration,
            ),
          ListTile(
            dense: true,
            leading: Icon(Icons.settings_outlined, size: 18),
            title: Text('Настройки'),
            onTap: onSettings,
          ),
          Tooltip(
            message: accountLabel,
            child: ListTile(
              dense: true,
              minLeadingWidth: 20,
              horizontalTitleGap: 10,
              leading: Icon(Icons.person_outline_rounded, size: 20),
              title: Text(
                accountLabel.startsWith('Войти')
                    ? 'Войти в аккаунт'
                    : accountLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13),
              ),
              onTap: onProfile,
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton.icon(
                  onPressed: onAbout,
                  icon: Icon(Icons.info_outline, size: 17),
                  label: Text('О приложении'),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _navigation(
    BuildContext context,
    String id,
    String title,
    IconData icon,
  ) => Padding(
    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    child: Material(
      color: section == id
          ? Theme.of(context).colorScheme.primaryContainer
          : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: ListTile(
        minTileHeight: 36,
        leading: Icon(
          icon,
          size: 18,
          color: section == id
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: section == id ? FontWeight.w600 : FontWeight.w400,
            color: section == id
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.onSurface,
          ),
        ),
        onTap: () => onNavigate(id),
      ),
    ),
  );
}
