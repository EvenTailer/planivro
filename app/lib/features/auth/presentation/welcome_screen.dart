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
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      backgroundColor: const Color(0xFF0B2A3B),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const Image(
            image: AssetImage('assets/themes/summer_coast.png'),
            fit: BoxFit.cover,
            alignment: Alignment(0.12, 0),
            excludeFromSemantics: true,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xEC0B2535),
                  Color(0x480B2535),
                  Color(0xD4092331),
                ],
                stops: [0, .53, 1],
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, bounds) {
                final wide = bounds.maxWidth >= 960 && bounds.maxHeight >= 540;
                final form = AccountPanel(
                  key: _formKey,
                  embedded: true,
                  account: widget.account,
                  beforeIdentityChange: () async => true,
                );
                final signIn = Column(
                  children: [
                    if (!wide && !keyboard && bounds.maxHeight >= 500)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(24, 32, 68, 4),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: _WelcomeBrand(),
                        ),
                      ),
                    Expanded(child: Center(child: form)),
                    if (!keyboard && widget.onUpdates != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: const Color(0xEB102E3D),
                            minimumSize: const Size(0, 44),
                          ),
                          onPressed: () => widget.onUpdates!(context),
                          icon: const Icon(
                            Icons.system_update_outlined,
                            size: 18,
                          ),
                          label: const Text('Обновления приложения'),
                        ),
                      ),
                  ],
                );
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    if (wide)
                      Row(
                        children: [
                          const Expanded(child: _WelcomeStory()),
                          Expanded(child: signIn),
                        ],
                      )
                    else
                      signIn,
                    if (!keyboard && widget.updateAction != null)
                      Positioned(
                        top: 8,
                        right: 12,
                        child: Material(
                          color: Theme.of(context).colorScheme.surface,
                          shape: const CircleBorder(),
                          child: widget.updateAction!,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _WelcomeBrand extends StatelessWidget {
  const _WelcomeBrand();

  @override
  Widget build(BuildContext context) => const DefaultTextStyle(
    style: TextStyle(color: Colors.white, fontFamily: 'Manrope'),
    child: SizedBox(width: 180, child: PlanivroBrand()),
  );
}

class _WelcomeStory extends StatelessWidget {
  const _WelcomeStory();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(48),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _WelcomeBrand(),
        const Spacer(),
        Flexible(
          flex: 3,
          child: Align(
            alignment: Alignment.bottomLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.bottomLeft,
              child: Text(
                'Своя неделя.\nСвой ритм.',
                style: Theme.of(context).textTheme.displayMedium!.copyWith(
                  color: Colors.white,
                  height: 1.1,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
