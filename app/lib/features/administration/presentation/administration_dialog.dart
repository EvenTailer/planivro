import 'package:material_ui/material_ui.dart';

import '../../auth/presentation/account_controller.dart';
import 'administration_controller.dart';
import 'owner_confirmation.dart';

Future<void> showAdministrationDialog(
  BuildContext context,
  AccountController account,
) => showDialog<void>(
  context: context,
  builder: (_) => AdministrationDialog(account: account),
);

class AdministrationDialog extends StatefulWidget {
  const AdministrationDialog({super.key, required this.account});
  final AccountController account;
  @override
  State<AdministrationDialog> createState() => _AdministrationDialogState();
}

class _AdministrationDialogState extends State<AdministrationDialog> {
  late final _controller = AdministrationController(widget.account);
  List<Map<String, dynamic>> get _users => _controller.users;
  List<Map<String, dynamic>> get _audit => _controller.audit;
  bool get _busy => _controller.busy;
  String? get _error => _controller.error;
  int get _offset => _controller.offset;
  bool get _hasNext => _controller.hasNext;
  Future<void> _load() => _controller.load();
  @override
  void initState() {
    super.initState();
    _controller.addListener(_changed);
    _load();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_changed);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _change(Map<String, dynamic> user, String action) async {
    final blocked = user['status'] == 'blocked';
    final label = switch (action) {
      'status' => blocked ? 'Разблокировать аккаунт' : 'Заблокировать аккаунт',
      'sessions' => 'Завершить все сеансы',
      _ => 'Отправить письмо восстановления',
    };
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(label),
        content: Text('${user['email']}\nДействие будет записано в журнал.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Подтвердить'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _controller.change(user, action);
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: AlertDialog(
      title: Row(
        children: [
          const Expanded(child: Text('Управление приложением')),
          IconButton(
            tooltip: 'Обновить',
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh, size: 18),
          ),
          IconButton(
            tooltip: 'Закрыть управление',
            onPressed: _busy ? null : () => Navigator.pop(context),
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
      content: SizedBox(
        width: 680,
        height: 420,
        child: Column(
          children: [
            const TabBar(
              tabs: [
                Tab(text: 'Пользователи'),
                Tab(text: 'Журнал действий'),
              ],
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_controller.needsConfirmation)
              TextButton.icon(
                onPressed: () async {
                  if (await confirmOwnerAccess(context, widget.account) &&
                      mounted) {
                    await _load();
                  }
                },
                icon: const Icon(Icons.lock_outline, size: 18),
                label: const Text('Подтвердить доступ владельца'),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(child: Text(_error!)),
                    TextButton(
                      onPressed: _load,
                      child: const Text('Повторить'),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: TabBarView(
                children: [
                  Column(
                    children: [
                      Expanded(
                        child: ListView.builder(
                          itemCount: _users.length,
                          itemBuilder: (context, index) {
                            final user = _users[index];
                            final own = user['id'] == widget.account.user?.id;
                            return ListTile(
                              dense: true,
                              leading: Icon(
                                user['role'] == 'owner'
                                    ? Icons.shield_outlined
                                    : Icons.person_outline,
                                size: 20,
                              ),
                              title: Text(
                                user['email'] as String,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                '${user['role'] == 'owner' ? 'Владелец' : 'Пользователь'} · ${user['status'] == 'blocked' ? 'Заблокирован' : 'Активен'}',
                              ),
                              trailing: own
                                  ? const Text('Вы')
                                  : PopupMenuButton<String>(
                                      tooltip: 'Действия с пользователем',
                                      enabled: !_busy,
                                      onSelected: (action) =>
                                          _change(user, action),
                                      itemBuilder: (_) => [
                                        PopupMenuItem(
                                          value: 'status',
                                          child: Text(
                                            user['status'] == 'blocked'
                                                ? 'Разблокировать'
                                                : 'Заблокировать',
                                          ),
                                        ),
                                        const PopupMenuItem(
                                          value: 'sessions',
                                          child: Text('Завершить сеансы'),
                                        ),
                                        const PopupMenuItem(
                                          value: 'recovery',
                                          child: Text('Восстановить доступ'),
                                        ),
                                      ],
                                    ),
                            );
                          },
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          IconButton(
                            tooltip: 'Предыдущие пользователи',
                            onPressed: _busy || _offset == 0
                                ? null
                                : () {
                                    _controller.load(_offset - 25);
                                  },
                            icon: const Icon(Icons.chevron_left),
                          ),
                          Text('${_offset + 1}–${_offset + _users.length}'),
                          IconButton(
                            tooltip: 'Следующие пользователи',
                            onPressed: _busy || !_hasNext
                                ? null
                                : () {
                                    _controller.load(_offset + 25);
                                  },
                            icon: const Icon(Icons.chevron_right),
                          ),
                        ],
                      ),
                    ],
                  ),
                  ListView.builder(
                    itemCount: _audit.length,
                    itemBuilder: (_, index) {
                      final event = _audit[index];
                      return ListTile(
                        dense: true,
                        title: Text(
                          '${event['action'] ?? event['event_type'] ?? ''}',
                        ),
                        subtitle: Text(
                          '${event['created_at'] ?? ''} · ${event['outcome'] ?? ''}',
                        ),
                        trailing: Text('#${event['id']}'),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
