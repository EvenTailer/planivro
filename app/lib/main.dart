import 'dart:io' show Platform;

import 'package:material_ui/material_ui.dart';

import 'app/planivro_app.dart';
import 'app/startup_transition.dart';
import 'app/planivro_theme.dart';
import 'features/settings/presentation/settings_controller.dart';
import 'features/settings/data/native_theme_settings_store.dart';
import 'features/administration/presentation/administration_dialog.dart';
import 'app/workspace/account_workspace_controller.dart';
import 'app/workspace/reminder_workspace_binding.dart';
import 'app/workspace/workspace_sync_controller.dart';
import 'app/workspace/sync_status_button.dart';
import 'app/workspace/workspace_factory.dart';
import 'core/network/json_api.dart';
import 'core/network/client_configuration.dart';
import 'core/security/native_secure_session_store.dart';
import 'features/auth/data/auth_api.dart';
import 'features/auth/data/secure_account_vault.dart';
import 'features/auth/presentation/account_controller.dart';
import 'features/auth/presentation/account_dialog.dart';
import 'features/auth/presentation/workspace_access_gate.dart';
import 'features/updates/data/android_update_gateway.dart';
import 'features/updates/data/native_android_updates.dart';
import 'features/updates/presentation/android_updates_controller.dart';
import 'features/updates/presentation/android_updates_dialog.dart';
import 'features/updates/presentation/android_update_button.dart';
import 'features/updates/presentation/android_update_monitor.dart';
import 'features/reminders/application/reminder_controller.dart';
import 'features/reminders/data/reminder_platform.dart';
import 'features/reminders/presentation/reminder_scope.dart';

void main(List<String> arguments) {
  WidgetsFlutterBinding.ensureInitialized();
  // Usability checks use a separate file and never change the owner's workspace.
  final reviewPath = arguments
      .where((argument) => argument.startsWith('--review-database='))
      .map((argument) => argument.substring('--review-database='.length))
      .firstOrNull;
  runApp(_PlanivroBootstrap(databasePath: reviewPath));
}

class _PlanivroBootstrap extends StatefulWidget {
  const _PlanivroBootstrap({this.databasePath});
  final String? databasePath;

  @override
  State<_PlanivroBootstrap> createState() => _PlanivroBootstrapState();
}

class _PlanivroBootstrapState extends State<_PlanivroBootstrap> {
  late final _settings = SettingsController(store: NativeThemeSettingsStore());
  late final _transport = NativeJsonApi();
  late final _account = AccountController(
    api: AuthApi(_transport),
    vault: SecureAccountVault(
      NativeSecureSessionStore(),
      requiredServer: developerToolsEnabled
          ? null
          : Uri.parse(productionApiUrl),
    ),
    initialServerUrl: clientApiUrl,
    mailActionsEnabled: accountMailActionsEnabled,
    passwordRecoveryEnabled: accountPasswordRecoveryEnabled,
  );
  late final _workspaces = AccountWorkspaceController(
    account: _account,
    allowLocalWorkspace: localReviewEnabled,
    openWorkspace: (id) => WorkspaceFactory.open(
      accountId: id,
      databasePath: widget.databasePath == null
          ? null
          : id == 'local'
          ? widget.databasePath
          : '${widget.databasePath}.$id.sqlite',
    ),
  );
  late final _sync = WorkspaceSyncController(_account, _workspaces);
  late final _reminders = ReminderController(NativeReminderPlatform());
  ReminderWorkspaceBinding? _reminderBinding;
  late final AndroidUpdatesController? _updates = Platform.isAndroid
      ? AndroidUpdatesController(
          gateway: HttpAndroidUpdateGateway(),
          platform: NativeAndroidUpdates(),
        )
      : null;

  late final _updateMonitor = _updates == null
      ? null
      : AndroidUpdateMonitor(_updates);
  Widget? get _updateAction => _updates == null
      ? null
      : AndroidUpdateButton(
          controller: _updates,
          beforeInstall: _workspaces.flushForSync,
        );

  @override
  void initState() {
    super.initState();
    if (Platform.isWindows || Platform.isAndroid) {
      _reminderBinding = ReminderWorkspaceBinding(_workspaces, _reminders);
    }
    _updateMonitor?.start();
  }

  Future<void> _showUpdates(BuildContext context) => showAndroidUpdatesDialog(
    context,
    _updates!,
    beforeInstall: _workspaces.flushForSync,
  );
  late Future<void> _initialization = _initialize();

  Future<void> _initialize() async {
    await Future.wait([_workspaces.initialize(), _settings.load()]);
    if (mounted) _sync.start();
  }

  @override
  void dispose() {
    _reminderBinding?.dispose();
    _sync.dispose();
    _updateMonitor?.dispose();
    _updates?.dispose();
    _workspaces.dispose();
    _account.dispose();
    _transport.close();
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ReminderScope(
    controller: _reminders,
    child: StartupTransition(
      settings: _settings,
      child: FutureBuilder<void>(
        future: _initialization,
        builder: (context, snapshot) => AnimatedBuilder(
          animation: Listenable.merge([_workspaces, _account, _settings]),
          builder: (context, _) {
            final workspace = _workspaces.workspace;
            final blocked =
                snapshot.connectionState != ConnectionState.done ||
                snapshot.hasError ||
                _workspaces.error != null ||
                _workspaces.switching ||
                workspace == null;
            return WorkspaceAccessGate(
              account: _account,
              settings: _settings,
              ready:
                  snapshot.connectionState == ConnectionState.done &&
                  !snapshot.hasError,
              allowLocalReview: localReviewEnabled,
              onUpdates: _updates == null ? null : _showUpdates,
              updateAction: _updateAction,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (workspace != null)
                      ExcludeFocus(
                        excluding: blocked,
                        child: IgnorePointer(
                          ignoring: blocked,
                          child: PlanivroApp(
                            key: ValueKey(workspace),
                            controller: workspace,
                            settings: _settings,
                            syncAction: SyncStatusButton(controller: _sync),
                            updateAction: _updateAction,
                            onUpdates: _updates == null ? null : _showUpdates,
                            onAdministration:
                                _account.isAuthenticated &&
                                    _account.user?.role == 'owner'
                                ? (adminContext) => showAdministrationDialog(
                                    adminContext,
                                    _account,
                                  )
                                : null,
                            onWorkspaceFlushChanged:
                                _workspaces.setFlushHandler,
                            accountLabel: _account.requiresMfaEnrollment
                                ? 'Завершить вход'
                                : _account.hasWorkspaceAccess
                                ? _account.user!.name
                                : 'Войти в аккаунт',
                            accountStatus: _account.requiresMfaEnrollment
                                ? 'Завершите настройку защиты'
                                : _account.hasWorkspaceAccess
                                ? 'Аккаунт · данные на устройстве'
                                : 'Локальная проверка · без аккаунта',
                            onProfile: (profileContext, flushWorkspace) async {
                              if (!await flushWorkspace() ||
                                  !profileContext.mounted) {
                                return;
                              }
                              await showAccountDialog(
                                profileContext,
                                _account,
                                beforeIdentityChange: flushWorkspace,
                              );
                            },
                          ),
                        ),
                      ),
                    if (blocked)
                      MaterialApp(
                        title: 'Planivro',
                        debugShowCheckedModeBanner: false,
                        theme: planivroTheme(),
                        home: Scaffold(
                          body: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 440),
                              child: Padding(
                                padding: const EdgeInsets.all(32),
                                child:
                                    snapshot.hasError ||
                                        _workspaces.error != null
                                    ? Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.folder_off_outlined,
                                            size: 40,
                                          ),
                                          const SizedBox(height: 20),
                                          const Text(
                                            'Не удалось открыть данные Planivro',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(fontSize: 22),
                                          ),
                                          const SizedBox(height: 12),
                                          const Text(
                                            'Проверьте свободное место и доступ к папке '
                                            'приложения, затем повторите попытку.',
                                            textAlign: TextAlign.center,
                                          ),
                                          const SizedBox(height: 20),
                                          FilledButton(
                                            onPressed: () => setState(() {
                                              if (snapshot.hasError) {
                                                _initialization = _initialize();
                                              } else {
                                                _workspaces.retry();
                                              }
                                            }),
                                            child: const Text('Повторить'),
                                          ),
                                        ],
                                      )
                                    : const Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          CircularProgressIndicator(),
                                          SizedBox(height: 20),
                                          Text('Открываем ваше пространство…'),
                                        ],
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}
