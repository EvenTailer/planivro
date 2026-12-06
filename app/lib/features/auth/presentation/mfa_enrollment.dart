import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'account_controller.dart';
import 'account_messages.dart';

class MfaEnrollment extends StatefulWidget {
  const MfaEnrollment({
    super.key,
    required this.account,
    required this.beforeIdentityChange,
    required this.onWorkingChanged,
  });
  final AccountController account;
  final Future<bool> Function() beforeIdentityChange;
  final ValueChanged<bool> onWorkingChanged;

  @override
  State<MfaEnrollment> createState() => _MfaEnrollmentState();
}

class _MfaEnrollmentState extends State<MfaEnrollment> {
  final _password = TextEditingController();
  final _code = TextEditingController();
  String? _secret;
  String? _error;
  bool _working = false;

  @override
  void dispose() {
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _setup() async {
    setState(() => _error = null);
    try {
      final result = await widget.account.setupMfa(_password.text);
      _password.clear();
      if (mounted) setState(() => _secret = result['secret'] as String);
    } catch (error) {
      if (mounted) setState(() => _error = accountFailureMessage(error));
    }
  }

  Future<void> _confirm() async {
    if (_working) return;
    setState(() {
      _error = null;
      _working = true;
    });
    widget.onWorkingChanged(true);
    try {
      if (!await widget.beforeIdentityChange()) return;
      await widget.account.confirmMfa(_code.text);
      _code.clear();
    } catch (error) {
      if (mounted) setState(() => _error = accountFailureMessage(error));
    } finally {
      if (mounted) {
        setState(() => _working = false);
        widget.onWorkingChanged(false);
      }
    }
  }

  Future<void> _refresh() async {
    if (_working) return;
    setState(() {
      _working = true;
      _error = null;
    });
    widget.onWorkingChanged(true);
    try {
      if (!await widget.beforeIdentityChange()) return;
      await widget.account.refreshProfile();
    } catch (error) {
      if (mounted) setState(() => _error = accountFailureMessage(error));
    } finally {
      if (mounted) {
        setState(() => _working = false);
        widget.onWorkingChanged(false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Защитите аккаунт владельца',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 8),
      const Text(
        'Подключите приложение-аутентификатор. После подтверждения откроется личное пространство аккаунта.',
      ),
      const SizedBox(height: 20),
      if (_secret == null) ...[
        TextField(
          controller: _password,
          obscureText: true,
          enabled: !widget.account.busy && !_working,
          decoration: const InputDecoration(labelText: 'Подтвердите пароль'),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: widget.account.busy || _working ? null : _setup,
          child: const Text('Подключить аутентификатор'),
        ),
      ] else ...[
        const Text(
          'Добавьте аккаунт вручную в приложении-аутентификаторе. Сохраните этот ключ только в надёжном месте.',
        ),
        const SizedBox(height: 12),
        SelectableText(
          _secret!,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 16),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => Clipboard.setData(ClipboardData(text: _secret!)),
            icon: const Icon(Icons.copy_outlined, size: 18),
            label: const Text('Скопировать ключ'),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _code,
          enabled: !widget.account.busy && !_working,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: const InputDecoration(
            labelText: 'Код из аутентификатора',
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: widget.account.busy || _working ? null : _confirm,
          child: const Text('Подтвердить защиту'),
        ),
      ],
      const SizedBox(height: 8),
      TextButton(
        onPressed: widget.account.busy || _working ? null : _refresh,
        child: const Text('Уже подключили? Проверить состояние'),
      ),
      if (_error != null) ...[
        const SizedBox(height: 12),
        Text(
          _error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ],
    ],
  );
}
