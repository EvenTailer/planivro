import 'package:material_ui/material_ui.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;

import '../../../shared/ui/planivro_colors.dart';

class NoteFormattingToolbar extends StatelessWidget {
  const NoteFormattingToolbar({
    super.key,
    required this.controller,
    required this.editorFocus,
  });
  final quill.QuillController controller;
  final FocusNode editorFocus;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            _toggle(context, quill.Attribute.bold, 'Жирный', Icons.format_bold),
            _toggle(
              context,
              quill.Attribute.italic,
              'Курсив',
              Icons.format_italic,
            ),
            _toggle(
              context,
              quill.Attribute.underline,
              'Подчеркнуть',
              Icons.format_underlined,
            ),
          ],
        ),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: PlanivroColors.border),
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.all(6),
          child: quill.QuillSimpleToolbar(
            controller: controller,
            config: const quill.QuillSimpleToolbarConfig(
              buttonOptions: quill.QuillSimpleToolbarButtonOptions(
                fontSize: quill.QuillToolbarFontSizeButtonOptions(
                  items: {
                    '10': '10',
                    '12': '12',
                    '14': '14',
                    '16': '16',
                    '18': '18',
                    '20': '20',
                    '22': '22',
                    '24': '24',
                    '28': '28',
                    '32': '32',
                    '40': '40',
                    '48': '48',
                    'Сбросить размер': '0',
                  },
                ),
              ),
              showFontFamily: false,
              showFontSize: true,
              showBoldButton: false,
              showItalicButton: false,
              showUnderLineButton: false,
              showStrikeThrough: true,
              showInlineCode: false,
              showColorButton: true,
              showBackgroundColorButton: false,
              showClearFormat: true,
              showAlignmentButtons: false,
              showLeftAlignment: false,
              showCenterAlignment: false,
              showRightAlignment: false,
              showJustifyAlignment: false,
              showHeaderStyle: true,
              showListNumbers: true,
              showListBullets: true,
              showListCheck: false,
              showCodeBlock: false,
              showQuote: true,
              showIndent: false,
              showLink: false,
              showUndo: true,
              showRedo: true,
              showDirection: false,
              showSearchButton: false,
              multiRowsDisplay: true,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _toggle(
    BuildContext context,
    quill.Attribute attribute,
    String label,
    IconData icon,
  ) {
    final selected =
        controller.getSelectionStyle().attributes[attribute.key]?.value == true;
    return TextButton.icon(
      onPressed: () {
        controller.formatSelection(
          quill.Attribute.clone(attribute, selected ? null : true),
        );
        editorFocus.requestFocus();
      },
      style: TextButton.styleFrom(
        backgroundColor: selected
            ? Theme.of(context).colorScheme.primaryContainer
            : null,
      ),
      icon: Icon(icon, size: 18),
      label: Text(label),
    );
  }
}
