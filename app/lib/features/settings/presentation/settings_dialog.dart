import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/appearance_catalog.dart';
import '../../reminders/presentation/reminder_scope.dart';
import 'appearance_gallery.dart';
import 'settings_controller.dart';

Future<void> showSettingsDialog(
  BuildContext context,
  SettingsController settings, {
  VoidCallback? onProfile,
  VoidCallback? onAdministration,
  VoidCallback? onUpdates,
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
                    ExpansionTile(
                      key: const ValueKey('appearance-accordion'),
                      tilePadding: EdgeInsets.zero,
                      initiallyExpanded: false,
                      leading: const Icon(Icons.palette_outlined),
                      title: const Text('Коллекция настроений'),
                      subtitle: Text(
                        PlanivroAppearance.find(settings.appearanceId).name,
                      ),
                      children: [
                        SizedBox(
                          height: (MediaQuery.sizeOf(context).height * .44)
                              .clamp(220.0, 380.0),
                          child: SingleChildScrollView(
                            key: const ValueKey('appearance-gallery-scroll'),
                            padding: const EdgeInsets.only(top: 12, bottom: 16),
                            child: AppearanceGallery(
                              selectedId: settings.appearanceId,
                              onSelected: settings.saving
                                  ? null
                                  : (id) => _save(
                                      context,
                                      () => settings.setAppearance(id),
                                    ),
                            ),
                          ),
                        ),
                      ],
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
                    if (onProfile != null ||
                        onAdministration != null ||
                        ReminderScope.maybeOf(context) != null)
                      const Divider(height: 40),
                    if (ReminderScope.maybeOf(context) case final reminders?)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.notifications_none_outlined),
                        title: const Text('Уведомления на этом устройстве'),
                        trailing: const Icon(
                          Icons.open_in_new_rounded,
                          size: 20,
                        ),
                        onTap: () => _openNotificationSettings(
                          context,
                          reminders.openDeviceSettings,
                        ),
                      ),
                    if (onUpdates != null)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.system_update_outlined),
                        title: const Text('Обновления приложения'),
                        subtitle: const Text(
                          'Проверить и скачать новую версию',
                        ),
                        onTap: onUpdates,
                      ),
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

Future<void> _openNotificationSettings(
  BuildContext context,
  Future<String?> Function() open,
) async {
  final warning = await open();
  if (warning != null && context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(warning)));
  }
}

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
