import 'package:material_ui/material_ui.dart';

import '../../auth/presentation/account_controller.dart';
import '../../auth/presentation/account_messages.dart';

Future<bool> confirmOwnerAccess(
  BuildContext context,
  AccountController account,
) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _OwnerConfirmation(account: account),
    ) ??
    false;

class _OwnerConfirmation extends StatefulWidget {
  const _OwnerConfirmation({required this.account});
  final AccountController account;
  @override
  State<_OwnerConfirmation> createState() => _OwnerConfirmationState();
}

class _OwnerConfirmationState extends State<_OwnerConfirmation> {
  final _password = TextEditingController();
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_password.text.isEmpty) {
      setState(() => _error = 'Введите пароль.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.account.reauthenticate(
        _password.text,
        totp: _code.text.trim().isEmpty ? null : _code.text.trim(),
      );
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = accountFailureMessage(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: const Text('Подтвердить доступ владельца'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Для управления аккаунтами подтвердите пароль.'),
            const SizedBox(height: 16),
            TextField(
              controller: _password,
              obscureText: true,
              enabled: !_busy,
              decoration: const InputDecoration(labelText: 'Пароль'),
            ),
            const SizedBox(height: 12),
            ExpansionTile(
              title: const Text('Аутентификатор, если подключён'),
              children: [
                TextField(
                  controller: _code,
                  enabled: !_busy,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Код аутентификатора',
                  ),
                  onSubmitted: (_) {
                    if (!_busy) _confirm();
                  },
                ),
              ],
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: _busy ? null : _confirm,
          child: Text(_busy ? 'Проверяем…' : 'Подтвердить'),
        ),
      ],
    ),
  );
}
