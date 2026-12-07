import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    as localization;
import 'package:flutter_quill/flutter_quill.dart';

import 'workspace/workspace_controller.dart';
import 'planivro_theme.dart';
import 'workspace_shell.dart';
import '../features/settings/presentation/settings_controller.dart';

class PlanivroApp extends StatefulWidget {
  const PlanivroApp({
    super.key,
    required this.controller,
    this.onProfile,
    this.syncAction,
    this.updateAction,
    this.settings,
    this.onAdministration,
    this.onUpdates,
    this.onWorkspaceFlushChanged,
    this.accountLabel = 'Профиль',
    this.accountStatus = 'Локальное пространство',
  });

  final WorkspaceController controller;
  final Widget? syncAction;
  final Widget? updateAction;
  final Future<void> Function(BuildContext, Future<bool> Function())? onProfile;
  final void Function(WorkspaceController, Future<bool> Function()?)?
  onWorkspaceFlushChanged;
  final SettingsController? settings;
  final Future<void> Function(BuildContext)? onAdministration;
  final Future<void> Function(BuildContext)? onUpdates;
  final String accountLabel;
  final String accountStatus;

  @override
  State<PlanivroApp> createState() => _PlanivroAppState();
}

class _PlanivroAppState extends State<PlanivroApp> {
  SettingsController? _ownedSettings;
  SettingsController get _settings => widget.settings ?? _ownedSettings!;

  @override
  void initState() {
    super.initState();
    if (widget.settings == null) _ownedSettings = SettingsController();
  }

  @override
  void didUpdateWidget(PlanivroApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings != widget.settings) {
      _ownedSettings?.dispose();
      _ownedSettings = widget.settings == null ? SettingsController() : null;
    }
  }

  @override
  void dispose() {
    _ownedSettings?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _settings,
    builder: (context, _) => MaterialApp(
      title: 'Planivro',
      debugShowCheckedModeBanner: false,
      theme: planivroTheme(
        appearanceId: _settings.appearanceId,
        motionEnabled: _settings.motionEnabled,
      ),
      darkTheme: planivroTheme(
        dark: true,
        appearanceId: _settings.appearanceId,
        motionEnabled: _settings.motionEnabled,
      ),
      themeMode: _settings.mode,
      themeAnimationDuration: _settings.motionEnabled
          ? const Duration(milliseconds: 220)
          : Duration.zero,
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        // Quill 11 still opens legacy Flutter Material menus.
        // ignore: deprecated_member_use
        localization.GlobalMaterialLocalizations.delegate,
        localization.GlobalWidgetsLocalizations.delegate,
        cupertino.GlobalCupertinoLocalizations.delegate,
        FlutterQuillLocalizations.delegate,
      ],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations:
              !_settings.motionEnabled ||
              MediaQuery.disableAnimationsOf(context),
        ),
        child: child!,
      ),
      home: WorkspaceShell(
        workspace: widget.controller,
        syncAction: widget.syncAction,
        updateAction: widget.updateAction,
        onProfile: widget.onProfile,
        settings: _settings,
        onAdministration: widget.onAdministration,
        onUpdates: widget.onUpdates,
        onWorkspaceFlushChanged: widget.onWorkspaceFlushChanged,
        accountLabel: widget.accountLabel,
        accountStatus: widget.accountStatus,
      ),
    ),
  );
}
