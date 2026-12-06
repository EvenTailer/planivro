import 'package:material_ui/material_ui.dart';

import '../features/lists/presentation/list_actions.dart';

class WorkspaceHeader extends StatelessWidget {
  const WorkspaceHeader({
    super.key,
    required this.title,
    required this.desktop,
    required this.compact,
    required this.onMenu,
    this.onRenameList,
    this.onDeleteList,
    this.search,
    this.onToggleTheme,
    this.onProfile,
    this.themeBusy = false,
    this.sidebarVisible = false,
  });
  final String title;
  final bool desktop;
  final bool compact;
  final VoidCallback onMenu;
  final VoidCallback? onRenameList;
  final VoidCallback? onDeleteList;
  final Widget? search;
  final VoidCallback? onToggleTheme;
  final VoidCallback? onProfile;
  final bool themeBusy;
  final bool sidebarVisible;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) => Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 12 : 28,
        vertical: 10,
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                key: const ValueKey('toggle-sidebar'),
                tooltip: desktop
                    ? (sidebarVisible ? 'Скрыть меню' : 'Показать меню')
                    : 'Открыть меню',
                onPressed: onMenu,
                style: IconButton.styleFrom(
                  backgroundColor: Theme.of(context)
                      .colorScheme
                      .surfaceContainerLow
                      .withValues(alpha: .72),
                  side: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant
                        .withValues(alpha: .65),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.menu_rounded, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 18 : 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (search != null) ...[
                SizedBox(
                  width: bounds.maxWidth < 880 ? 240 : 320,
                  child: search!,
                ),
                const SizedBox(width: 16),
              ],
              if (onToggleTheme != null)
                IconButton(
                  tooltip: Theme.of(context).brightness == Brightness.dark
                      ? 'Включить светлую тему'
                      : 'Включить тёмную тему',
                  onPressed: themeBusy ? null : onToggleTheme,
                  icon: Icon(
                    Theme.of(context).brightness == Brightness.dark
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
                    size: 20,
                  ),
                ),
              if (onProfile != null)
                IconButton(
                  tooltip: 'Аккаунт',
                  onPressed: onProfile,
                  icon: const Icon(Icons.account_circle_outlined, size: 24),
                ),
            ],
          ),
          if (onRenameList != null && onDeleteList != null)
            ListActions(onRename: onRenameList!, onDelete: onDeleteList!),
        ],
      ),
    ),
  );
}
