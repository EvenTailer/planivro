import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;

import '../../../app/workspace/workspace_controller.dart';
import '../../../shared/ui/empty_state.dart';
import 'note_document_pane.dart';
import '../domain/note_query.dart';
import 'notes_browser_controls.dart';
import 'notes_list_pane.dart';

class NotesView extends StatefulWidget {
  const NotesView({
    super.key,
    required this.workspace,
    this.selectedId,
    required this.onSelected,
    required this.onCreate,
    this.search = '',
    this.keyboardVisible = false,
  });
  final WorkspaceController workspace;
  final String? selectedId;
  final ValueChanged<String?> onSelected;
  final VoidCallback onCreate;
  final String search;
  final bool keyboardVisible;
  @override
  NotesViewState createState() => NotesViewState();
}

class NotesViewState extends State<NotesView> {
  quill.QuillController? _editor;
  final _title = TextEditingController();
  final _editorFocus = FocusNode();
  final _editorScroll = ScrollController();
  late final TextEditingController _search;
  String? _automaticSelectionId;
  Timer? _debounce;
  PlanivroNote? _draft;
  PlanivroNote? _note;
  String? _loadError;
  String? _saveError;
  int _pending = 0;
  String _lastSnapshot = '';
  Future<void> _tail = Future.value();
  NoteQuery _query = NoteQuery();

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: widget.search);
    _load();
    _title.addListener(_changed);
  }

  @override
  void didUpdateWidget(NotesView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedId != widget.selectedId) {
      _automaticSelectionId = null;
      _queueDraft();
      _load();
    } else if (_draft == null && _pending == 0) {
      final incoming = widget.workspace.notes
          .where((note) => note.id == widget.selectedId)
          .firstOrNull;
      if (incoming?.deltaJson != _note?.deltaJson ||
          incoming?.title != _note?.title) {
        _load();
      }
    }
    if (oldWidget.search != widget.search && _search.text != widget.search) {
      _search.value = TextEditingValue(
        text: widget.search,
        selection: TextSelection.collapsed(offset: widget.search.length),
      );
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
        selection: TextSelection.collapsed(offset: 0),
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
    _debounce = Timer(Duration(milliseconds: 600), () {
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
        if (mounted && identical(_note, draft)) {
          setState(() {
            // Keep the failed snapshot retryable without replacing newer input.
            _draft ??= draft;
            _saveError = '$error';
          });
        }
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
      if (identical(pending, _tail) && _saveError != null) break;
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
    _search.dispose();
    super.dispose();
  }

  void _selectFirstOnWide(List<PlanivroNote> notes) {
    if (widget.selectedId != null || notes.isEmpty) return;
    final id = notes.first.id;
    if (_automaticSelectionId == id) return;
    _automaticSelectionId = id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.selectedId == null) widget.onSelected(id);
    });
  }

  Future<void> _deleteNote() async {
    final noteId = _note?.id;
    if (noteId == null) return;
    if (!await flush() || !mounted) return;
    final confirmed = await confirmDelete(
      context,
      title: 'Удалить заметку?',
      message: 'Заметка будет удалена. Связанные задачи останутся.',
    );
    if (!confirmed || !mounted) return;
    try {
      await widget.workspace.deleteNote(noteId);
      if (mounted) widget.onSelected(null);
    } catch (error) {
      if (mounted) showFailure(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.workspace.notes.isEmpty) {
      return const EmptyState(
        icon: Icons.edit_note_outlined,
        title: 'Место для ваших мыслей',
        message:
            'Чтобы записать идею или начать сценарий, нажмите «+» '
            'справа внизу и выберите «Заметка».',
      );
    }
    final notes = _query.apply(widget.workspace.notes, search: _search.text);
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 760;
        if (!narrow) _selectFirstOnWide(notes);
        final controls = NotesBrowserControls(
          search: _search,
          query: _query,
          resultCount: notes.length,
          onSearchChanged: () => setState(() {}),
          onQueryChanged: (query) => setState(() => _query = query),
        );
        final list = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            controls,
            Expanded(
              child: NotesListPane(
                notes: notes,
                selectedId: widget.selectedId,
                onSelected: _select,
              ),
            ),
          ],
        );
        if (narrow && _note == null) return list;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!narrow)
              SizedBox(
                width: constraints.maxWidth < 1000 ? 264 : 288,
                child: list,
              ),
            if (!narrow) const SizedBox(width: 24),
            Expanded(
              child: _note == null
                  ? const EmptyState(
                      icon: Icons.description_outlined,
                      title: 'Выберите заметку',
                      message: 'Найдите нужный текст в списке слева.',
                    )
                  : NoteDocumentPane(
                      title: _title,
                      editor: _editor,
                      editorFocus: _editorFocus,
                      editorScroll: _editorScroll,
                      narrow: narrow,
                      keyboardVisible: widget.keyboardVisible,
                      saving: _pending > 0 || _draft != null,
                      saveFailed: _saveError != null,
                      loadError: _loadError,
                      plainText: _note!.plainText,
                      onBack: () => _select(null),
                      onRetry: () {
                        _lastSnapshot = '';
                        _changed();
                      },
                      onDelete: _deleteNote,
                    ),
            ),
          ],
        );
      },
    );
  }
}
