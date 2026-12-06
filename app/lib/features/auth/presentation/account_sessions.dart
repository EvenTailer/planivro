import 'package:material_ui/material_ui.dart';

import 'account_controller.dart';
import 'account_messages.dart';

class AccountSessions extends StatefulWidget {
  const AccountSessions({
    super.key,
    required this.account,
    required this.beforeIdentityChange,
    required this.onWorkingChanged,
  });
  final AccountController account;
  final Future<bool> Function() beforeIdentityChange;
  final ValueChanged<bool> onWorkingChanged;

  @override
  State<AccountSessions> createState() => _AccountSessionsState();
}

class _AccountSessionsState extends State<AccountSessions> {
  List<Map<String, dynamic>>? _sessions;
  String? _error;
  bool _loading = false;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    widget.onWorkingChanged(true);
    try {
      final sessions = await widget.account.listSessions();
      if (mounted) setState(() => _sessions = sessions);
    } catch (error) {
      if (mounted) setState(() => _error = accountFailureMessage(error));
    } finally {
      if (mounted) {
        setState(() => _loading = false);
        widget.onWorkingChanged(false);
      }
    }
  }

  Future<void> _revoke(String id) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    widget.onWorkingChanged(true);
    try {
      if (id == widget.account.session?.sessionId &&
          !await widget.beforeIdentityChange()) {
        return;
      }
      await widget.account.revokeSession(id);
      if (mounted && widget.account.user != null) await _load();
    } catch (error) {
      if (mounted) setState(() => _error = accountFailureMessage(error));
    } finally {
      if (mounted) {
        setState(() => _loading = false);
        widget.onWorkingChanged(false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      OutlinedButton.icon(
        onPressed: _loading ? null : _load,
        icon: const Icon(Icons.devices_outlined),
        label: Text(_loading ? 'Проверяем устройства…' : 'Устройства и сеансы'),
      ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      if (_sessions != null) ...[
        const SizedBox(height: 12),
        for (final session in _sessions!.where(
          (item) => item['revoked_at'] == null,
        ))
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              session['device_name'] as String,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              session['id'] == widget.account.session?.sessionId
                  ? 'Это устройство'
                  : 'Активный сеанс',
            ),
            trailing: IconButton(
              tooltip: 'Завершить сеанс',
              onPressed: _loading
                  ? null
                  : () => _revoke(session['id'] as String),
              icon: const Icon(Icons.logout),
            ),
          ),
      ],
    ],
  );
}
