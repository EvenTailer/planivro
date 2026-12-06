import 'package:material_ui/material_ui.dart';

import 'appearance_gallery.dart';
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
    builder: (context, _) => Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 900,
          maxHeight: MediaQuery.sizeOf(context).height - 48,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 12, 16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Настройки',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Закрыть настройки',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, size: 22),
                  ),
                ],
              ),
            ),
            if (settings.saving) const LinearProgressIndicator(minHeight: 2),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ваше пространство, ваше настроение',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Иллюстрация, колонки и карточки меняются вместе. Текст остаётся читаемым в каждой теме.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Свет и тень',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final item in [
                          (
                            ThemeMode.light,
                            'Светлая',
                            Icons.light_mode_outlined,
                          ),
                          (ThemeMode.dark, 'Тёмная', Icons.dark_mode_outlined),
                          (
                            ThemeMode.system,
                            'Системная',
                            Icons.settings_brightness_outlined,
                          ),
                        ])
                          ChoiceChip(
                            label: Text(item.$2),
                            avatar: Icon(item.$3, size: 17),
                            selected: settings.mode == item.$1,
                            showCheckmark: false,
                            onSelected: settings.saving
                                ? null
                                : (_) => _save(
                                    context,
                                    () => settings.setTheme(item.$1),
                                  ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Плавные переходы'),
                      subtitle: const Text('Раскрытие меню и смена оформления'),
                      secondary: const Icon(Icons.animation_outlined),
                      value: settings.motionEnabled,
                      onChanged: settings.saving
                          ? null
                          : (enabled) => _save(
                              context,
                              () => settings.setMotionEnabled(enabled),
                            ),
                    ),
                    const Divider(height: 32),
                    const Text(
                      'Коллекция настроений',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Базовое оформление и тринадцать иллюстрированных тем',
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 18),
                    AppearanceGallery(
                      selectedId: settings.appearanceId,
                      onSelected: settings.saving
                          ? null
                          : (id) => _save(
                              context,
                              () => settings.setAppearance(id),
                            ),
                    ),
                    if (settings.notice != null) ...[
                      const SizedBox(height: 20),
                      Text(
                        settings.notice!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    if (onProfile != null || onAdministration != null)
                      const Divider(height: 40),
                    if (onProfile != null)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.person_outline_rounded),
                        title: const Text('Аккаунт и безопасность'),
                        trailing: const Icon(Icons.chevron_right_rounded),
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
          ],
        ),
      ),
    ),
  ),
);

Future<void> _save(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Настройки не удалось сохранить. Попробуйте снова.'),
        ),
      );
    }
  }
}
