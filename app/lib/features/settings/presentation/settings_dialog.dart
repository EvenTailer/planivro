import 'package:material_ui/material_ui.dart';

import 'settings_controller.dart';

Future<void> showSettingsDialog(
  BuildContext context,
  SettingsController settings, {
  VoidCallback? onProfile,
  VoidCallback? onAdministration,
}) => showDialog<void>(
  context: context,
  builder: (context) => AnimatedBuilder(
    animation: settings,
    builder: (context, _) => AlertDialog(
      title: Row(
        children: [
          const Expanded(child: Text('Настройки')),
          IconButton(
            tooltip: 'Закрыть настройки',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Оформление',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in [
                  (ThemeMode.light, 'Светлая', Icons.light_mode_outlined),
                  (ThemeMode.dark, 'Тёмная', Icons.dark_mode_outlined),
                  (
                    ThemeMode.system,
                    'Системная',
                    Icons.settings_brightness_outlined,
                  ),
                ])
                  ChoiceChip(
                    label: Text(item.$2),
                    avatar: Icon(item.$3, size: 16),
                    selected: settings.mode == item.$1,
                    showCheckmark: false,
                    onSelected: settings.saving
                        ? null
                        : (_) async {
                            try {
                              await settings.setTheme(item.$1);
                            } catch (_) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Тему не удалось сохранить. Попробуйте снова.',
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                  ),
              ],
            ),
            const SizedBox(height: 20),
            if (settings.notice != null) Text(settings.notice!),
            if (onProfile != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.person_outline, size: 20),
                title: const Text('Аккаунт и безопасность'),
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () {
                  Navigator.pop(context);
                  onProfile();
                },
              ),
            if (onAdministration != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.admin_panel_settings_outlined,
                  size: 20,
                ),
                title: const Text('Управление приложением'),
                subtitle: const Text('Пользователи и журнал действий'),
                onTap: () {
                  Navigator.pop(context);
                  onAdministration();
                },
              ),
          ],
        ),
      ),
    ),
  ),
);
