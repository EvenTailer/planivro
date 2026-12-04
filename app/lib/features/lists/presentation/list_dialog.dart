import 'package:material_ui/material_ui.dart';

import '../../../core/database/workspace_controller.dart';
import '../../../shared/ui/empty_state.dart';

Future<void> showListDialog(
  BuildContext context,
  WorkspaceController workspace, {
  TaskList? list,
}) => showDialog<void>(
  context: context,
  builder: (context) => _ListDialog(workspace: workspace, list: list),
);

class _ListDialog extends StatefulWidget {
  const _ListDialog({required this.workspace, this.list});
  final WorkspaceController workspace;
  final TaskList? list;
  @override
  State<_ListDialog> createState() => _ListDialogState();
}

class _ListDialogState extends State<_ListDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.list?.name ?? '',
  );
  final _form = GlobalKey<FormState>();
  bool _saving = false;
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.workspace.saveList(
        id: widget.list?.id,
        name: _name.text.trim(),
        color: widget.list?.color ?? 0xFF315CE7,
      );
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showFailure(context, error);
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.list == null ? 'Новый список' : 'Переименовать список'),
    content: SizedBox(
      width: 380,
      child: Form(
        key: _form,
        child: TextFormField(
          controller: _name,
          autofocus: true,
          maxLength: 80,
          decoration: const InputDecoration(
            labelText: 'Название списка',
            hintText: 'Например, работа или личное',
          ),
          validator: (value) => value == null || value.trim().isEmpty
              ? 'Введите название списка'
              : null,
          onFieldSubmitted: (_) => _save(),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: Text(_saving ? 'Сохранение…' : 'Сохранить'),
      ),
    ],
  );
}
