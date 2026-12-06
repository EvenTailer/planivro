import 'package:material_ui/material_ui.dart';

class NoteColorDialog extends StatefulWidget {
  const NoteColorDialog({super.key, this.initial});
  final String? initial;
  @override
  State<NoteColorDialog> createState() => _NoteColorDialogState();
}

class _NoteColorDialogState extends State<NoteColorDialog> {
  late final _hex = TextEditingController(
    text: widget.initial?.replaceFirst('#', '') ?? '',
  );
  final _form = GlobalKey<FormState>();
  static const colors = {
    'Графит': '303543',
    'Серый': '687381',
    'Красный': 'C43C46',
    'Терракота': 'A55737',
    'Янтарь': '9B671A',
    'Зелёный': '26745E',
    'Бирюзовый': '17768B',
    'Синий': '3553D8',
    'Индиго': '5851A1',
    'Сиреневый': '8B63B1',
    'Розовый': 'A3447B',
    'Коралловый': 'D77D83',
    'Мята': '8AD6B6',
    'Небо': '95C8EE',
    'Лаванда': 'C8B7EC',
    'Белый': 'FFFFFF',
  };

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const ValueKey('note-color-palette'),
    title: const Text('Цвет текста'),
    content: SizedBox(
      width: 360,
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Для выделенного текста или следующих символов'),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final entry in colors.entries)
                    Tooltip(
                      message: entry.key,
                      child: Semantics(
                        label: entry.key,
                        button: true,
                        child: InkWell(
                          key: ValueKey('note-color-${entry.value}'),
                          borderRadius: BorderRadius.circular(22),
                          onTap: () => setState(() => _hex.text = entry.value),
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(
                                int.parse('FF${entry.value}', radix: 16),
                              ),
                              border: Border.all(
                                color: Theme.of(context)
                                    .colorScheme
                                    .outlineVariant,
                              ),
                            ),
                            child: _hex.text.toUpperCase() == entry.value
                                ? Icon(
                                    Icons.check_rounded,
                                    color:
                                        Color(
                                              int.parse(
                                                'FF${entry.value}',
                                                radix: 16,
                                              ),
                                            ).computeLuminance() >
                                            .4
                                        ? Colors.black
                                        : Colors.white,
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              TextFormField(
                key: const ValueKey('note-color-hex'),
                controller: _hex,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Свой цвет · HEX',
                  prefixText: '#',
                  hintText: 'Например, 3553D8',
                ),
                maxLength: 6,
                validator: (value) =>
                    value!.isEmpty ||
                        RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(value)
                    ? null
                    : 'Нужны 6 символов: 0–9 и A–F',
              ),
              TextButton.icon(
                onPressed: () => setState(_hex.clear),
                icon: const Icon(Icons.format_color_reset_outlined),
                label: const Text('Цвет по теме'),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(
              context,
              _hex.text.isEmpty ? '' : '#${_hex.text.toLowerCase()}',
            );
          }
        },
        child: const Text('Применить'),
      ),
    ],
  );
}
