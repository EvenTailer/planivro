import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_failure.dart';
import 'account_controller.dart';
import '../domain/account_models.dart';
import 'account_messages.dart';

enum AccountFormMode { signIn, register, verify, recover, reset }

class AccountForm extends StatefulWidget {
  const AccountForm({
    super.key,
    required this.account,
    required this.mode,
    required this.beforeSignIn,
    required this.beforeAction,
    required this.onSignedIn,
    required this.onWorkingChanged,
    required this.onModeChanged,
  });
  final AccountController account;
  final AccountFormMode mode;
  final Future<bool> Function() beforeSignIn;
  final Future<bool> Function() beforeAction;
  final VoidCallback onSignedIn;
  final ValueChanged<bool> onWorkingChanged;
  final ValueChanged<AccountFormMode> onModeChanged;

  @override
  State<AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<AccountForm> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _token = TextEditingController();
  final _totp = TextEditingController();
  bool _obscure = true;
  bool _working = false;
  bool _offerCode = false;
  bool _showCode = false;
  String? _error;
  String? _success;

  @override
  void initState() {
    super.initState();
    _email.text = widget.account.user?.email ?? '';
  }

  @override
  void dispose() {
    for (final controller in [_email, _name, _password, _token, _totp]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_working || widget.account.busy || !_form.currentState!.validate()) {
      return;
    }
    setState(() {
      _working = true;
      _error = null;
      _success = null;
    });
    widget.onWorkingChanged(true);
    try {
      final account = widget.account;
      if (widget.mode != AccountFormMode.signIn &&
          !await widget.beforeAction()) {
        return;
      }
      switch (widget.mode) {
        case AccountFormMode.signIn:
          if (!await widget.beforeSignIn()) return;
          final code = _totp.text.trim();
          await account.login(
            _email.text,
            _password.text,
            totp: code.isEmpty ? null : code,
          );
          if (mounted) widget.onSignedIn();
        case AccountFormMode.register:
          await account.register(
            _email.text,
            _password.text,
            displayName: _name.text,
          );
          if (mounted) {
            setState(
              () => _success = 'Проверьте почту: если адрес можно зарегистрировать, на него придёт письмо. Подтвердите почту и войдите.',
            );
          }
        case AccountFormMode.verify:
          await account.verifyEmail(_token.text);
          if (mounted) {
            setState(
              () => _success =
                  'Почта подтверждена. Теперь можно войти в аккаунт.',
            );
          }
        case AccountFormMode.recover:
          await account.forgotPassword(_email.text);
          if (mounted) {
            setState(
              () => _success = 'Если такой аккаунт существует, на его почту придут инструкции.',
            );
          }
        case AccountFormMode.reset:
          await account.resetPassword(_token.text, _password.text);
          if (mounted) {
            setState(
              () => _success = 'Пароль изменён. Войдите с новым паролем.',
            );
          }
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          if (widget.mode == AccountFormMode.signIn &&
              error is ApiFailure &&
              error.code == 'invalid_credentials') {
            _offerCode = true;
            _error = _showCode
                ? 'Проверьте почту, пароль и код из приложения.'
                : 'Проверьте почту и пароль.';
          } else {
            _error = accountFailureMessage(error);
          }
        });
      }
    } finally {
      if (mounted) {
        setState(() => _working = false);
        widget.onWorkingChanged(false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final mode = widget.mode;
    final hasEmail = {
      AccountFormMode.signIn,
      AccountFormMode.register,
      AccountFormMode.recover,
    }.contains(mode);
    final hasPassword = {
      AccountFormMode.signIn,
      AccountFormMode.register,
      AccountFormMode.reset,
    }.contains(mode);
    final hasLink = {
      AccountFormMode.verify,
      AccountFormMode.reset,
    }.contains(mode);
    final title = switch (mode) {
      AccountFormMode.signIn => 'Войти в аккаунт',
      AccountFormMode.register => 'Создать аккаунт',
      AccountFormMode.verify => 'Подтвердить почту',
      AccountFormMode.recover => 'Восстановить доступ',
      AccountFormMode.reset => 'Новый пароль',
    };
    final busy = widget.account.busy || _working;
    final mailActions = widget.account.mailActionsEnabled;
    final recovery = mailActions || widget.account.passwordRecoveryEnabled;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(switch (mode) {
            AccountFormMode.signIn =>
              'Продолжите свои планы на любом устройстве.',
            AccountFormMode.register =>
              'Создайте личное пространство для задач и заметок.',
            AccountFormMode.verify => 'Подтвердите адрес по ссылке из письма.',
            AccountFormMode.recover =>
              'Отправим инструкции на почту вашего аккаунта.',
            AccountFormMode.reset => 'Задайте новый пароль для входа.',
          }),
          const SizedBox(height: 24),
          if (hasEmail) ...[
            TextFormField(
              controller: _email,
              enabled: !busy,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              onChanged: mode == AccountFormMode.signIn
                  ? (_) {
                      if (!_offerCode) return;
                      _totp.clear();
                      setState(() {
                        _offerCode = false;
                        _showCode = false;
                        _error = null;
                      });
                    }
                  : null,
              decoration: const InputDecoration(labelText: 'Электронная почта'),
              validator: (value) => value == null || !value.trim().contains('@')
                  ? 'Укажите электронную почту'
                  : null,
            ),
            const SizedBox(height: 16),
          ],
          if (mode == AccountFormMode.register) ...[
            TextFormField(
              key: const ValueKey('registration-display-name'),
              controller: _name,
              enabled: !busy,
              autofillHints: const [AutofillHints.nickname],
              decoration: const InputDecoration(
                labelText: 'Имя или никнейм',
                helperText: 'Так вы будете отображаться в Planivro',
              ),
              validator: (value) => value != null && validDisplayName(value)
                  ? null
                  : 'Введите имя или никнейм: от 1 до 60 символов',
            ),
            const SizedBox(height: 16),
          ],
          if (hasLink) ...[
            TextFormField(
              controller: _token,
              enabled: !busy,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Ссылка из письма',
                hintText: 'Можно вставить полную ссылку',
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Вставьте ссылку из письма'
                  : null,
            ),
            const SizedBox(height: 16),
          ],
          if (hasPassword) ...[
            TextFormField(
              controller: _password,
              enabled: !busy,
              obscureText: _obscure,
              autofillHints: [
                mode == AccountFormMode.signIn
                    ? AutofillHints.password
                    : AutofillHints.newPassword,
              ],
              decoration: InputDecoration(
                labelText: mode == AccountFormMode.reset
                    ? 'Новый пароль'
                    : 'Пароль',
                helperText: mode == AccountFormMode.signIn
                    ? null
                    : 'От 8 до 128 символов',
                suffixIcon: IconButton(
                  tooltip: _obscure ? 'Показать пароль' : 'Скрыть пароль',
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) return 'Введите пароль';
                if (mode != AccountFormMode.signIn &&
                    (value.runes.length < 8 || value.runes.length > 128)) {
                  return 'Нужно от 8 до 128 символов';
                }
                return null;
              },
              onFieldSubmitted: (_) => busy ? null : _submit(),
            ),
            const SizedBox(height: 16),
          ],
          if (mode == AccountFormMode.signIn && _showCode) ...[
            TextFormField(
              controller: _totp,
              enabled: !busy,
              keyboardType: TextInputType.number,
              maxLength: 6,
              autofillHints: const [AutofillHints.oneTimeCode],
              decoration: const InputDecoration(labelText: 'Код из 6 цифр'),
              validator: (value) =>
                  value != null &&
                      value.isNotEmpty &&
                      !RegExp(r'^\d{6}$').hasMatch(value)
                  ? 'Введите 6 цифр'
                  : null,
              onFieldSubmitted: (_) => busy ? null : _submit(),
            ),
            const SizedBox(height: 16),
          ],
          if (_error != null) ...[
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            const SizedBox(height: 16),
          ],
          if (mode == AccountFormMode.signIn && _offerCode && !_showCode)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: busy ? null : () => setState(() => _showCode = true),
                child: const Text('Ввести код из приложения'),
              ),
            ),
          if (_success != null) ...[
            Text(_success!, style: const TextStyle(color: Color(0xFF236548))),
            const SizedBox(height: 16),
          ],
          FilledButton(
            onPressed: busy ? null : _submit,
            child: Text(
              busy
                  ? 'Подождите…'
                  : switch (mode) {
                      AccountFormMode.signIn => 'Войти',
                      AccountFormMode.register => 'Зарегистрироваться',
                      AccountFormMode.verify => 'Подтвердить почту',
                      AccountFormMode.recover => 'Отправить инструкции',
                      AccountFormMode.reset => 'Сохранить новый пароль',
                    },
            ),
          ),
          if (recovery || mode != AccountFormMode.signIn) ...[
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                if (mode != AccountFormMode.signIn)
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => widget.onModeChanged(AccountFormMode.signIn),
                    child: const Text('Назад ко входу'),
                  ),
                if (mailActions && mode == AccountFormMode.signIn)
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => widget.onModeChanged(AccountFormMode.register),
                    child: const Text('Создать аккаунт'),
                  ),
                if (recovery && mode == AccountFormMode.signIn)
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => widget.onModeChanged(AccountFormMode.recover),
                    child: const Text('Забыли пароль?'),
                  ),
                if (mailActions &&
                    (mode == AccountFormMode.register ||
                        mode == AccountFormMode.signIn))
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => widget.onModeChanged(AccountFormMode.verify),
                    child: const Text('Подтвердить почту'),
                  ),
                if (mode == AccountFormMode.recover)
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => widget.onModeChanged(AccountFormMode.reset),
                    child: const Text('Уже есть письмо'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
