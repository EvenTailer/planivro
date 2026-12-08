import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/client_configuration.dart';
import '../../../shared/ui/planivro_theme_tokens.dart';

import 'account_controller.dart';
import 'account_form.dart';
import 'account_messages.dart';
import 'account_sessions.dart';
import 'mfa_enrollment.dart';
import 'profile_identity.dart';

Future<void> showAccountDialog(
  BuildContext context,
  AccountController account, {
  required Future<bool> Function() beforeIdentityChange,
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => AccountPanel(
    account: account,
    beforeIdentityChange: beforeIdentityChange,
  ),
);

class AccountPanel extends StatefulWidget {
  const AccountPanel({
    super.key,
    this.embedded = false,
    required this.account,
    required this.beforeIdentityChange,
  });
  final bool embedded;
  final AccountController account;
  final Future<bool> Function() beforeIdentityChange;

  @override
  State<AccountPanel> createState() => _AccountPanelState();
}

class _AccountPanelState extends State<AccountPanel> {
  final _server = TextEditingController();
  AccountFormMode _mode = AccountFormMode.signIn;
  bool _switchAccount = false;
  bool _working = false;
  String? _serverError;

  @override
  void initState() {
    super.initState();
    _server.text = widget.account.server?.toString() ?? '';
  }

  @override
  void dispose() {
    _server.dispose();
    super.dispose();
  }

  Future<bool> _configure() async {
    if (!developerToolsEnabled) return true;
    if (widget.account.user != null ||
        widget.account.server?.toString() == _server.text.trim()) {
      return true;
    }
    try {
      await widget.account.configureServer(_server.text);
      if (mounted) setState(() => _serverError = null);
      return true;
    } catch (error) {
      if (mounted) setState(() => _serverError = accountFailureMessage(error));
      return false;
    }
  }

  Future<bool> _beforeSignIn() async {
    if (!await _configure()) return false;
    return widget.beforeIdentityChange();
  }

  Future<void> _logout() async {
    setState(() => _working = true);
    try {
      if (!await widget.beforeIdentityChange()) return;
      await widget.account.logout();
      if (mounted) setState(() => _switchAccount = false);
    } catch (error) {
      if (mounted) setState(() => _serverError = accountFailureMessage(error));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.account,
    builder: (context, _) {
      final account = widget.account;
      final user = account.user;
      final busy = account.busy || _working;
      final profile = user != null && !_switchAccount;
      final dimensions = MediaQuery.sizeOf(context);
      final motion =
          widget.embedded &&
          !MediaQuery.disableAnimationsOf(context) &&
          PlanivroThemeTokens.of(context).motionEnabled;
      return PopScope(
        canPop: !busy && !widget.embedded,
        child: Dialog(
          insetPadding: const EdgeInsets.all(16),
          backgroundColor: widget.embedded
              ? Theme.of(context).colorScheme.surface
              : null,
          shape: widget.embedded
              ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))
              : null,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 520,
              maxHeight: dimensions.height - 32,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!widget.embedded || profile)
                    Row(
                      children: [
                        const Icon(Icons.person_outline, size: 24),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Аккаунт Planivro',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        if (!widget.embedded)
                          IconButton(
                            tooltip: 'Закрыть',
                            onPressed: busy
                                ? null
                                : () => Navigator.pop(context),
                            icon: const Icon(Icons.close),
                          ),
                      ],
                    ),
                  if (!widget.embedded || profile) const SizedBox(height: 20),
                  if (widget.embedded &&
                      account.mailActionsEnabled &&
                      !profile &&
                      (_mode == AccountFormMode.signIn ||
                          _mode == AccountFormMode.register)) ...[
                    SegmentedButton<AccountFormMode>(
                      showSelectedIcon: false,
                      style: SegmentedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        selectedBackgroundColor: Theme.of(context)
                            .colorScheme
                            .primaryContainer,
                        selectedForegroundColor: Theme.of(context)
                            .colorScheme
                            .onPrimaryContainer,
                      ),
                      segments: const [
                        ButtonSegment(
                          value: AccountFormMode.signIn,
                          label: Text('Вход'),
                        ),
                        ButtonSegment(
                          value: AccountFormMode.register,
                          label: Text('Регистрация'),
                        ),
                      ],
                      selected: {_mode},
                      onSelectionChanged: busy
                          ? null
                          : (value) => setState(() => _mode = value.single),
                    ),
                    const SizedBox(height: 24),
                  ],
                  if (account.notice != null) ...[
                    Text(account.notice!),
                    const SizedBox(height: 16),
                  ],
                  if (profile) ...[
                    ProfileIdentity(
                      key: ValueKey('profile-${user.id}'),
                      account: account,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      user.role == 'owner'
                          ? 'Владелец системы'
                          : 'Личный аккаунт',
                    ),
                    const SizedBox(height: 20),
                    if (account.requiresMfaEnrollment)
                      MfaEnrollment(
                        account: account,
                        beforeIdentityChange: widget.beforeIdentityChange,
                        onWorkingChanged: (value) =>
                            setState(() => _working = value),
                      )
                    else if (account.requiresSignIn)
                      FilledButton(
                        onPressed: () => setState(() => _switchAccount = true),
                        child: const Text('Подтвердить вход'),
                      )
                    else ...[
                      const Text(
                        'Задачи и заметки этого аккаунта хранятся отдельно на этом устройстве.',
                      ),
                      const SizedBox(height: 20),
                      AccountSessions(
                        account: account,
                        beforeIdentityChange: widget.beforeIdentityChange,
                        onWorkingChanged: (value) =>
                            setState(() => _working = value),
                      ),
                    ],
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: busy
                          ? null
                          : () => setState(() => _switchAccount = true),
                      child: const Text('Войти в другой аккаунт'),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: busy ? null : _logout,
                      icon: const Icon(Icons.logout),
                      label: const Text('Выйти из аккаунта'),
                    ),
                  ] else
                    TweenAnimationBuilder<double>(
                      key: ValueKey(_mode),
                      tween: Tween(begin: motion ? 0 : 1, end: 1),
                      duration: motion
                          ? const Duration(milliseconds: 240)
                          : Duration.zero,
                      curve: Curves.easeOutCubic,
                      builder: (context, progress, form) => Transform.translate(
                        offset: Offset(0, 8 * (1 - progress)),
                        child: Opacity(
                          opacity: .65 + .35 * progress,
                          child: form,
                        ),
                      ),
                      child: AccountForm(
                        account: account,
                        mode: _mode,
                        beforeSignIn: _beforeSignIn,
                        beforeAction: _configure,
                        onSignedIn: () =>
                            setState(() => _switchAccount = false),
                        onWorkingChanged: (value) =>
                            setState(() => _working = value),
                        onModeChanged: (mode) => setState(() => _mode = mode),
                      ),
                    ),
                  if (developerToolsEnabled) ...[
                    const SizedBox(height: 20),
                    const Divider(),
                    ExpansionTile(
                      key: ValueKey(account.server == null),
                      tilePadding: EdgeInsets.zero,
                      initiallyExpanded: account.server == null,
                      title: const Text('Настройки подключения'),
                      subtitle: Text(
                        account.server?.host ?? 'Укажите сервер для входа',
                      ),
                      children: [
                        const SizedBox(height: 8),
                        TextField(
                          controller: _server,
                          enabled: user == null && !busy,
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          decoration: const InputDecoration(
                            labelText: 'Адрес API',
                            hintText: 'https://example.com/v1',
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (user == null)
                          Align(
                            alignment: Alignment.centerRight,
                            child: OutlinedButton(
                              onPressed: busy ? null : _configure,
                              child: const Text('Сохранить адрес'),
                            ),
                          ),
                        if (account.server?.host == '127.0.0.1' ||
                            account.server?.host == 'localhost') ...[
                          const SizedBox(height: 12),
                          const Text(
                            'Локальная проверка: сервер запущен на этом компьютере. Данные никуда не публикуются.',
                          ),
                          if (const String.fromEnvironment(
                                'PLANIVRO_MAIL_VIEWER_URL',
                              ) !=
                              '') ...[
                            const SizedBox(height: 8),
                            TextButton.icon(
                              onPressed: () => Clipboard.setData(
                                const ClipboardData(
                                  text: String.fromEnvironment(
                                    'PLANIVRO_MAIL_VIEWER_URL',
                                  ),
                                ),
                              ),
                              icon: const Icon(Icons.copy_outlined, size: 18),
                              label: const Text(
                                'Скопировать адрес тестовой почты',
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ],
                  if (_serverError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        _serverError!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
