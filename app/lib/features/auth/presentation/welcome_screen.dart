import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/planivro_brand.dart';
import 'account_controller.dart';
import 'account_dialog.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({
    super.key,
    required this.account,
    this.onUpdates,
    this.updateAction,
  });
  final AccountController account;
  final Future<void> Function(BuildContext)? onUpdates;
  final Widget? updateAction;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _formKey = GlobalKey(debugLabel: 'Welcome account form');

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Stack(
        fit: StackFit.expand,
        children: [
          LayoutBuilder(
            builder: (context, bounds) {
              final wide = bounds.maxWidth >= 1000 && bounds.maxHeight >= 650;
              final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
              final form = AccountPanel(
                key: _formKey,
                embedded: true,
                account: widget.account,
                beforeIdentityChange: () async => true,
              );
              if (wide) {
                return Row(
                  children: [
                    const Expanded(child: _WelcomeStory()),
                    Expanded(
                      child: Column(
                        children: [
                          Expanded(child: Center(child: form)),
                          if (widget.onUpdates != null)
                            TextButton.icon(
                              onPressed: () => widget.onUpdates!(context),
                              icon: const Icon(
                                Icons.system_update_outlined,
                                size: 18,
                              ),
                              label: const Text('Обновления приложения'),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              }
              return Column(
                children: [
                  if (!keyboard)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 28, 24, 8),
                      child: Column(
                        children: [
                          const SizedBox(width: 220, child: PlanivroBrand()),
                          const SizedBox(height: 16),
                          Text(
                            'Своя неделя. Свой ритм.',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                    ),
                  Expanded(child: Center(child: form)),
                  if (!keyboard && widget.onUpdates != null)
                    TextButton.icon(
                      onPressed: () => widget.onUpdates!(context),
                      icon: const Icon(Icons.system_update_outlined, size: 18),
                      label: const Text('Обновления приложения'),
                    ),
                ],
              );
            },
          ),
          if (widget.updateAction != null &&
              MediaQuery.viewInsetsOf(context).bottom == 0)
            Positioned(top: 8, right: 12, child: widget.updateAction!),
        ],
      ),
    ),
  );
}

class _WelcomeStory extends StatelessWidget {
  const _WelcomeStory();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(32, 32, 16, 32),
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(28),
      ),
      child: DefaultTextStyle(
        style: Theme.of(context).textTheme.bodyMedium!
            .copyWith(color: scheme.onSurface),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(width: 220, child: PlanivroBrand()),
            const Spacer(),
            const Text(
              'Своя неделя.\nСвой ритм.',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 44,
                height: 1.15,
                fontWeight: FontWeight.w500,
                letterSpacing: -1,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Соберите задачи, мысли и планы\nв одном месте.',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 18,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 36),
            Row(
              children: [
                for (final day in ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'])
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.only(right: 4),
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      decoration: BoxDecoration(
                        color: day == 'Вт'
                            ? scheme.surface
                            : scheme.surface.withValues(alpha: .3),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          day,
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            color: scheme.onSurface,
                            fontWeight: day == 'Вт'
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const Spacer(),
            const Text(
              'Работайте без сети. Продолжайте на другом устройстве.',
              style: TextStyle(fontFamily: 'Manrope', height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}
