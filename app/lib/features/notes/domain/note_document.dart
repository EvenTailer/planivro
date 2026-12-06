import 'dart:convert';

import 'planivro_note.dart';

/// Validates the persisted document subset that the current editor can render.
PlanivroNote validateNoteDocument(PlanivroNote note) {
  final decoded = jsonDecode(note.deltaJson);
  if (decoded is! List || decoded.isEmpty) {
    throw const FormatException('Некорректный документ заметки');
  }
  final text = StringBuffer();
  for (final op in decoded) {
    // Embeds require editor builders which Planivro does not provide yet.
    if (op is! Map ||
        op['insert'] is! String ||
        op.keys.any((key) => key != 'insert' && key != 'attributes')) {
      throw const FormatException('Некорректная операция документа');
    }
    final attributes = op['attributes'];
    if (attributes != null &&
        (attributes is! Map ||
            attributes.entries.any(
              (entry) => !_validAttribute(entry.key, entry.value),
            ))) {
      throw const FormatException('Некорректное форматирование документа');
    }
    text.write(op['insert']);
  }
  if (!text.toString().endsWith('\n')) {
    throw const FormatException('Документ должен заканчиваться новой строкой');
  }
  return note.copyWith(
    title: note.title.trim().isEmpty ? 'Без названия' : note.title.trim(),
    plainText: text.toString(),
  );
}

bool _validAttribute(Object? key, Object? value) {
  if (key is! String) return false;
  if (const {
    'bold',
    'italic',
    'underline',
    'strike',
    'inline-code',
    'blockquote',
  }.contains(key)) {
    return value == null || value is bool;
  }
  return switch (key) {
    'size' => value == null || _validFontSize(value),
    'header' => value == null || value is int && value >= 1 && value <= 6,
    'indent' => value == null || value is int && value >= 0 && value <= 8,
    'list' =>
      value == null ||
          const {'ordered', 'bullet', 'checked', 'unchecked'}.contains(value),
    'align' =>
      value == null ||
          const {'left', 'center', 'right', 'justify'}.contains(value),
    'direction' => value == null || value == 'rtl',
    'script' => value == null || const {'sub', 'super'}.contains(value),
    'color' || 'background' => value == null || _validColor(value),
    'font' || 'link' => value == null || value is String,
    'code-block' => value == null || value is bool || value is String,
    _ => false,
  };
}

bool _validFontSize(Object? value) {
  if (const {'small', 'large', 'huge'}.contains(value)) return true;
  final numeric = value is num
      ? value.toDouble()
      : value is String
      ? double.tryParse(value)
      : null;
  return numeric != null && numeric >= 1 && numeric <= 512;
}

bool _validColor(Object? value) {
  if (value is! String) return false;
  if (RegExp(r'^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$')
      .hasMatch(value)) {
    return true;
  }
  if (_namedColors.contains(value)) return true;
  final rgba = RegExp(
    r'^rgba\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(0(?:\.\d+)?|1(?:\.0+)?)\s*\)$',
  ).firstMatch(value);
  return rgba != null &&
      [1, 2, 3].every((index) => int.parse(rgba.group(index)!) <= 255);
}

// Quill's built-in palette; custom palette names are not configured in Planivro.
const _namedColors = {
  'transparent',
  'black',
  'black12',
  'black26',
  'black38',
  'black45',
  'black54',
  'black87',
  'white',
  'white10',
  'white12',
  'white24',
  'white30',
  'white38',
  'white54',
  'white60',
  'white70',
  'red',
  'redAccent',
  'amber',
  'amberAccent',
  'yellow',
  'yellowAccent',
  'teal',
  'tealAccent',
  'purple',
  'purpleAccent',
  'pink',
  'pinkAccent',
  'orange',
  'orangeAccent',
  'deepOrange',
  'deepOrangeAccent',
  'indigo',
  'indigoAccent',
  'lime',
  'limeAccent',
  'grey',
  'blueGrey',
  'green',
  'greenAccent',
  'lightGreen',
  'lightGreenAccent',
  'blue',
  'blueAccent',
  'lightBlue',
  'lightBlueAccent',
  'cyan',
  'cyanAccent',
  'brown',
};
