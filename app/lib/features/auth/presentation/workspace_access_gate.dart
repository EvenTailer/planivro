import 'package:material_ui/material_ui.dart';

import '../../../app/planivro_theme.dart';
import '../../settings/presentation/settings_controller.dart';
import 'account_controller.dart';
import 'welcome_screen.dart';

/// Production access is authenticated; local review is an explicit build option.
class WorkspaceAccessGate extends StatelessWidget {
  const WorkspaceAccessGate({
    super.key,
    required this.account,
    required this.settings,
    required this.child,
    this.ready = true,
    this.allowLocalReview = false,
    this.onUpdates,
    this.updateAction,
  });
  final AccountController account;
  final SettingsController settings;
  final Widget child;
  final bool ready;
  final bool allowLocalReview;
  final Future<void> Function(BuildContext)? onUpdates;
  final Widget? updateAction;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([account, settings]),
    builder: (context, _) {
      if (!ready || account.hasWorkspaceAccess || allowLocalReview) {
        return child;
      }
      return MaterialApp(
        title: 'Planivro',
        debugShowCheckedModeBanner: false,
        themeMode: settings.mode,
        theme: planivroTheme(appearanceId: settings.appearanceId),
        darkTheme: planivroTheme(
          dark: true,
          appearanceId: settings.appearanceId,
        ),
        home: WelcomeScreen(
          account: account,
          onUpdates: onUpdates,
          updateAction: updateAction,
        ),
      );
    },
  );
}
