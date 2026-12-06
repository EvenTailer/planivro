import 'package:material_ui/material_ui.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;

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
    builder: (context, _) => Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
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
          const SizedBox(width: 4),
          Expanded(child: _advanced(context)),
        ],
      ),
    ),
  );

  Widget _advanced(BuildContext context) => quill.QuillSimpleToolbar(
    controller: controller,
    config: quill.QuillSimpleToolbarConfig(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      buttonOptions: quill.QuillSimpleToolbarButtonOptions(
        selectHeaderStyleDropdownButton:
            quill.QuillToolbarSelectHeaderStyleDropdownButtonOptions(
              textStyle: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
        base: quill.QuillToolbarBaseButtonOptions(
          iconSize: 18,
          iconTheme: quill.QuillIconTheme(
            iconButtonUnselectedData: quill.IconButtonData(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              disabledColor: Theme.of(context).colorScheme.onSurfaceVariant
                  .withValues(alpha: .45),
            ),
            iconButtonSelectedData: quill.IconButtonData(
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
        fontSize: quill.QuillToolbarFontSizeButtonOptions(
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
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
      multiRowsDisplay: false,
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
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      child: IconButton(
        tooltip: label,
        onPressed: () {
          controller.formatSelection(
            quill.Attribute.clone(attribute, selected ? null : true),
          );
          editorFocus.requestFocus();
        },
        style: IconButton.styleFrom(
          fixedSize: const Size(48, 48),
          foregroundColor: selected ? scheme.primary : scheme.onSurfaceVariant,
          backgroundColor: selected ? scheme.primaryContainer : null,
        ),
        icon: Icon(icon, size: 20),
      ),
    );
  }
}
