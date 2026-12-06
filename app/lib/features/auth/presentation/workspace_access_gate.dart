import 'package:material_ui/material_ui.dart';

import '../../../app/planivro_theme.dart';
import '../../../shared/ui/planivro_brand.dart';
import '../../settings/presentation/settings_controller.dart';
import 'account_controller.dart';
import 'account_dialog.dart';

/// Production access is authenticated; local review is an explicit build option.
class WorkspaceAccessGate extends StatelessWidget {
  const WorkspaceAccessGate({
    super.key,
    required this.account,
    required this.settings,
    required this.child,
    this.ready = true,
    this.allowLocalReview = false,
  });
  final AccountController account;
  final SettingsController settings;
  final Widget child;
  final bool ready;
  final bool allowLocalReview;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([account, settings]),
    builder: (context, _) {
      if (!ready || account.isAuthenticated || allowLocalReview) return child;
      return MaterialApp(
        title: 'Planivro',
        debugShowCheckedModeBanner: false,
        themeMode: settings.mode,
        theme: planivroTheme(appearanceId: settings.appearanceId),
        darkTheme: planivroTheme(
          dark: true,
          appearanceId: settings.appearanceId,
        ),
        home: Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 24, bottom: 8),
                  child: SizedBox(width: 200, child: PlanivroBrand()),
                ),
                Expanded(
                  child: Center(
                    child: AccountPanel(
                      embedded: true,
                      account: account,
                      beforeIdentityChange: () async => true,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
