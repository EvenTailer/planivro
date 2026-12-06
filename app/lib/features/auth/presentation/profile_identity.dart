import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/planivro_theme_tokens.dart';
import '../domain/account_models.dart';
import 'account_controller.dart';
import 'account_messages.dart';

class ProfileIdentity extends StatefulWidget {
  const ProfileIdentity({super.key, required this.account});
  final AccountController account;
  @override
  State<ProfileIdentity> createState() => _ProfileIdentityState();
}

class _ProfileIdentityState extends State<ProfileIdentity> {
  late final _name = TextEditingController(
    text: widget.account.user!.displayName ?? '',
  );
  final _form = GlobalKey<FormState>();
  bool _editing = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _error = null);
    try {
      await widget.account.updateDisplayName(_name.text);
      if (mounted) setState(() => _editing = false);
    } catch (error) {
      if (mounted) setState(() => _error = accountFailureMessage(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.account.user!;
    final tokens = PlanivroThemeTokens.of(context);
    final busy = widget.account.busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: tokens.softAccent,
              foregroundColor: tokens.softAccentInk,
              child: Text(
                user.name.isEmpty
                    ? '?'
                    : String.fromCharCode(user.name.runes.first).toUpperCase(),
                style: const TextStyle(fontSize: 23),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.name,
                    key: const ValueKey('profile-display-name'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    user.email,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (!_editing)
              IconButton(
                tooltip: 'Изменить имя',
                icon: const Icon(Icons.edit_outlined, size: 20),
                onPressed: busy
                    ? null
                    : () => setState(() {
                        _name.text = user.displayName ?? user.name;
                        _error = null;
                        _editing = true;
                      }),
              ),
          ],
        ),
        if (_editing) ...[
          const SizedBox(height: 20),
          Form(
            key: _form,
            child: TextFormField(
              key: const ValueKey('profile-name-input'),
              controller: _name,
              enabled: !busy,
              decoration: const InputDecoration(
                labelText: 'Имя или никнейм',
                helperText: 'Видно в профиле и боковом меню',
              ),
              validator: (value) => value != null && validDisplayName(value)
                  ? null
                  : 'Нужно от 1 до 60 символов',
              onFieldSubmitted: (_) {
                if (!busy) _save();
              },
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              TextButton(
                onPressed: busy ? null : () => setState(() => _editing = false),
                child: const Text('Отмена'),
              ),
              FilledButton(
                onPressed: busy ? null : _save,
                child: Text(busy ? 'Сохраняем…' : 'Сохранить имя'),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
