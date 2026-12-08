import 'package:material_ui/material_ui.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;

import 'note_formatting_toolbar.dart';

class NoteDocumentPane extends StatelessWidget {
  const NoteDocumentPane({
    super.key,
    required this.title,
    required this.editor,
    required this.editorFocus,
    required this.editorScroll,
    required this.narrow,
    required this.keyboardVisible,
    required this.saving,
    required this.saveFailed,
    required this.loadError,
    required this.plainText,
    required this.onBack,
    required this.onRetry,
    required this.onDelete,
  });

  final TextEditingController title;
  final quill.QuillController? editor;
  final FocusNode editorFocus;
  final ScrollController editorScroll;
  final bool narrow;
  final bool keyboardVisible;
  final bool saving;
  final bool saveFailed;
  final String? loadError;
  final String plainText;
  final VoidCallback onBack;
  final VoidCallback onRetry;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => ListenableBuilder(
      listenable: editorFocus,
      builder: (context, _) => _buildDocument(
        context,
        focusOnText:
            keyboardVisible &&
            editorFocus.hasFocus &&
            constraints.maxHeight < 300 &&
            loadError == null,
      ),
    ),
  );

  Widget _buildDocument(BuildContext context, {required bool focusOnText}) {
    final scheme = Theme.of(context).colorScheme;
    final compact = keyboardVisible;
    final showHeader = !focusOnText || saveFailed;
    final hideKeyboardButton = IconButton(
      tooltip: 'Скрыть клавиатуру',
      onPressed: () => FocusScope.of(context).unfocus(),
      icon: const Icon(Icons.keyboard_hide_outlined),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: EdgeInsets.all(compact ? 8 : (narrow ? 20 : 28)),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showHeader)
                  Row(
                    children: [
                      if (narrow)
                        IconButton(
                          tooltip: 'Все заметки',
                          onPressed: onBack,
                          icon: const Icon(Icons.arrow_back_rounded),
                        )
                      else ...[
                        Icon(
                          saveFailed
                              ? Icons.error_outline_rounded
                              : saving
                              ? Icons.save_outlined
                              : Icons.check_circle_outline_rounded,
                          size: 16,
                          color: saveFailed
                              ? scheme.error
                              : scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: Text(
                          saveFailed
                              ? 'Не сохранено — повторите сохранение'
                              : saving
                              ? 'Сохраняем…'
                              : 'Сохранено на устройстве',
                          style: TextStyle(
                            fontSize: 12,
                            color: saveFailed
                                ? scheme.error
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      if (saveFailed)
                        TextButton(
                          onPressed: onRetry,
                          child: const Text('Повторить'),
                        ),
                      if (keyboardVisible) hideKeyboardButton,
                      IconButton(
                        tooltip: 'Удалить заметку',
                        onPressed: onDelete,
                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
                    ],
                  ),
                if (!focusOnText) ...[
                  SizedBox(height: compact ? 0 : 8),
                  TextField(
                    controller: title,
                    onTapOutside: (_) => FocusScope.of(context).unfocus(),
                    maxLines: compact ? 2 : 3,
                    minLines: 1,
                    style: TextStyle(
                      fontSize: compact
                          ? 22
                          : narrow
                          ? 26
                          : 30,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                      letterSpacing: -.4,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Без названия',
                      labelText: 'Название заметки',
                      floatingLabelBehavior: FloatingLabelBehavior.always,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: EdgeInsets.symmetric(
                        vertical: compact ? 8 : 16,
                      ),
                    ),
                  ),
                ],
                if (loadError != null)
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(loadError!),
                          const SizedBox(height: 16),
                          SelectableText(plainText),
                        ],
                      ),
                    ),
                  )
                else ...[
                  TextFieldTapRegion(
                    child: Row(
                      children: [
                        Expanded(
                          child: NoteFormattingToolbar(
                            controller: editor!,
                            editorFocus: editorFocus,
                          ),
                        ),
                        if (!showHeader) hideKeyboardButton,
                      ],
                    ),
                  ),
                  SizedBox(height: compact ? 4 : 16),
                  Expanded(
                    child: quill.QuillEditor.basic(
                      controller: editor!,
                      focusNode: editorFocus,
                      scrollController: editorScroll,
                      config: quill.QuillEditorConfig(
                        onTapOutside: (_, focus) => focus.unfocus(),
                        expands: true,
                        padding: EdgeInsets.symmetric(
                          vertical: compact ? 8 : 16,
                          horizontal: 4,
                        ),
                        placeholder: 'Начните писать…',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
