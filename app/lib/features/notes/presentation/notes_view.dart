import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;

import '../../../app/planivro_theme.dart';
import '../../../core/database/workspace_controller.dart';
import '../../../shared/ui/empty_state.dart';

class NotesView extends StatefulWidget {
  const NotesView({
    super.key,
    required this.workspace,
    this.selectedId,
    required this.onSelected,
    required this.onCreate,
    this.search = '',
  });
  final WorkspaceController workspace;
  final String? selectedId;
  final ValueChanged<String?> onSelected;
  final VoidCallback onCreate;
  final String search;
  @override
  NotesViewState createState() => NotesViewState();
}

class NotesViewState extends State<NotesView> {
  quill.QuillController? _editor;
  final _title = TextEditingController();
  final _editorFocus = FocusNode();
  final _editorScroll = ScrollController();
  Timer? _debounce;
  PlanivroNote? _draft;
  PlanivroNote? _note;
  String? _loadError;
  String? _saveError;
  int _pending = 0;
  String _lastSnapshot = '';
  Future<void> _tail = Future.value();

  @override
  void initState() {
    super.initState();
    _load();
    _title.addListener(_changed);
  }

  @override
  void didUpdateWidget(NotesView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedId != widget.selectedId) {
      _queueDraft();
      _load();
    }
  }

  void _load() {
    _editor?.removeListener(_changed);
    _editor?.dispose();
    _editor = null;
    _note = widget.workspace.notes
        .where((n) => n.id == widget.selectedId)
        .firstOrNull;
    _loadError = null;
    _saveError = null;
    _title.text = _note?.title ?? '';
    if (_note == null) return;
    try {
      _editor = quill.QuillController(
        document: quill.Document.fromJson(jsonDecode(_note!.deltaJson) as List),
        selection: const TextSelection.collapsed(offset: 0),
      );
      _lastSnapshot = '${_title.text}|${_note!.deltaJson}';
      _editor!.addListener(_changed);
    } catch (_) {
      _loadError = 'Не удалось открыть форматирование. Исходная заметка сохранена без изменений.';
    }
  }

  void _changed() {
    final note = _note;
    if (note == null || _editor == null) return;
    final json = jsonEncode(_editor!.document.toDelta().toJson());
    final snapshot = '${_title.text}|$json';
    if (snapshot == _lastSnapshot) return;
    _lastSnapshot = snapshot;
    final draft = note.copyWith(
      title: _title.text.trim().isEmpty ? 'Без названия' : _title.text.trim(),
      deltaJson: json,
      plainText: _editor!.document.toPlainText(),
    );
    _note = draft;
    _draft = draft;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), () {
      _queueDraft();
      if (mounted) setState(() {});
    });
    setState(() {});
  }

  void _queueDraft() {
    _debounce?.cancel();
    _debounce = null;
    final draft = _draft;
    if (draft == null) return;
    _draft = null;
    final workspace = widget.workspace;
    _pending++;
    // WorkspaceController serializes writes; enqueue now so dispose/close cannot
    // overtake a draft that is still waiting in this widget's microtask queue.
    _tail = () async {
      try {
        await workspace.saveNote(draft);
        if (mounted) setState(() => _saveError = null);
      } catch (error) {
        if (mounted) setState(() => _saveError = '$error');
      } finally {
        if (mounted) setState(() => _pending--);
      }
    }();
  }

  Future<bool> flush() async {
    while (true) {
      _queueDraft();
      final pending = _tail;
      await pending;
      if (identical(pending, _tail) && _draft == null) break;
    }
    if (!mounted) return false;
    if (_saveError != null) {
      showFailure(context, _saveError!);
      return false;
    }
    return true;
  }

  Future<void> _select(String? id) async {
    if (await flush()) widget.onSelected(id);
  }

  @override
  void dispose() {
    _queueDraft();
    _title.removeListener(_changed);
    _title.dispose();
    _editor?.removeListener(_changed);
    _editor?.dispose();
    _editorFocus.dispose();
    _editorScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notes = widget.workspace.notes
        .where(
          (n) => '${n.title} ${n.plainText}'.toLowerCase().contains(
            widget.search.toLowerCase(),
          ),
        )
        .toList();
    if (widget.workspace.notes.isEmpty) {
      return EmptyState(
        icon: Icons.edit_note_outlined,
        title: 'Место для ваших мыслей',
        message: 'Запишите идею, начните сценарий или сохраните важное. Организуйте текст так, как удобно вам.',
        action: FilledButton.icon(
          onPressed: widget.onCreate,
          icon: const Icon(Icons.add),
          label: const Text('Добавить заметку'),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 700;
        final list = ListView.separated(
          padding: const EdgeInsets.only(right: 12, bottom: 16),
          itemCount: notes.length,
          separatorBuilder: (_, _) => const SizedBox(height: 6),
          itemBuilder: (_, index) {
            final note = notes[index];
            return Material(
              color: note.id == widget.selectedId
                  ? const Color(0xFFE5ECFF)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                selected: note.id == widget.selectedId,
                title: Text(
                  note.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  note.plainText.trim().isEmpty
                      ? 'Пустая заметка'
                      : note.plainText.trim(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => _select(note.id),
              ),
            );
          },
        );
        if (narrow && _note == null) return list;
        return Row(
          children: [
            if (!narrow) SizedBox(width: 230, child: list),
            if (!narrow) const VerticalDivider(width: 25),
            Expanded(
              child: _note == null
                  ? const EmptyState(
                      icon: Icons.description_outlined,
                      title: 'Выберите заметку',
                      message: 'Ваши заметки находятся слева.',
                    )
                  : _document(narrow),
            ),
          ],
        );
      },
    );
  }

  Widget _document(bool narrow) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          if (narrow)
            IconButton(
              tooltip: 'Все заметки',
              onPressed: () => _select(null),
              icon: const Icon(Icons.arrow_back),
            ),
          Expanded(
            child: Text(
              _saveError != null
                  ? 'Не сохранено — повторите сохранение'
                  : _pending > 0 || _draft != null
                  ? 'Сохраняем…'
                  : 'Сохранено на устройстве',
              style: TextStyle(
                fontSize: 12,
                color: _saveError != null ? Colors.red : PlanivroColors.muted,
              ),
            ),
          ),
          if (_saveError != null)
            TextButton(
              onPressed: () {
                _lastSnapshot = '';
                _changed();
              },
              child: const Text('Повторить'),
            ),
          IconButton(
            tooltip: 'Удалить заметку',
            onPressed: () async {
              if (!await flush()) return;
              if (!mounted) return;
              if (await confirmDelete(
                context,
                title: 'Удалить заметку?',
                message: 'Заметка будет удалена. Связанные задачи останутся.',
              )) {
                try {
                  await widget.workspace.deleteNote(_note!.id);
                  widget.onSelected(null);
                } catch (error) {
                  if (mounted) showFailure(context, error);
                }
              }
            },
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      const SizedBox(height: 8),
      TextField(
        controller: _title,
        maxLines: 2,
        minLines: 1,
        style: const TextStyle(
          fontSize: 27,
          fontWeight: FontWeight.w600,
          height: 1.25,
        ),
        decoration: const InputDecoration(
          hintText: 'Без названия',
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          filled: false,
          contentPadding: EdgeInsets.symmetric(vertical: 12),
        ),
      ),
      if (_loadError != null)
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_loadError!),
                const SizedBox(height: 16),
                SelectableText(_note!.plainText),
              ],
            ),
          ),
        )
      else ...[
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: PlanivroColors.border),
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.all(6),
          child: quill.QuillSimpleToolbar(
            controller: _editor!,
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
              showBoldButton: true,
              showItalicButton: true,
              showUnderLineButton: true,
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
        const SizedBox(height: 12),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: PlanivroColors.border),
              borderRadius: BorderRadius.circular(12),
            ),
            child: quill.QuillEditor.basic(
              controller: _editor!,
              focusNode: _editorFocus,
              scrollController: _editorScroll,
              config: const quill.QuillEditorConfig(
                expands: true,
                padding: EdgeInsets.all(24),
                placeholder: 'Начните писать…',
              ),
            ),
          ),
        ),
      ],
    ],
  );
}
