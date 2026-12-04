import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;

import 'dart:ui' show AppExitResponse;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    as localization;
import 'package:flutter_quill/flutter_quill.dart';

import '../core/database/workspace_controller.dart';
import '../features/lists/presentation/list_dialog.dart';
import '../features/tasks/presentation/task_dialog.dart';
import '../features/tasks/presentation/tasks_view.dart';
import '../features/notes/presentation/notes_view.dart';
import '../shared/ui/empty_state.dart';
import 'planivro_theme.dart';

class PlanivroApp extends StatelessWidget {
  const PlanivroApp({super.key, required this.controller});
  final WorkspaceController controller;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Planivro',
    debugShowCheckedModeBanner: false,
    theme: planivroTheme(),
    locale: const Locale('ru'),
    supportedLocales: const [Locale('ru'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      localization.GlobalWidgetsLocalizations.delegate,
      cupertino.GlobalCupertinoLocalizations.delegate,
      FlutterQuillLocalizations.delegate,
    ],
    home: _WorkspaceShell(workspace: controller),
  );
}

class _WorkspaceShell extends StatefulWidget {
  const _WorkspaceShell({required this.workspace});
  final WorkspaceController workspace;
  @override
  State<_WorkspaceShell> createState() => _WorkspaceShellState();
}

class _WorkspaceShellState extends State<_WorkspaceShell> {
  String _section = 'week';
  String? _listId;
  String? _noteId;
  String _search = '';
  bool _creatingNote = false;
  final _scaffold = GlobalKey<ScaffoldState>();
  final _notesKey = GlobalKey<NotesViewState>();
  final _searchController = TextEditingController();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onExitRequested: () async {
        if (!await _flushNotes()) return AppExitResponse.cancel;
        try {
          await widget.workspace.refresh();
          return AppExitResponse.exit;
        } catch (error) {
          if (mounted) showFailure(context, error);
          return AppExitResponse.cancel;
        }
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _navigate(String section, {String? listId}) async {
    if (!await _flushNotes() || !mounted) return;
    setState(() {
      _section = section;
      _listId = listId;
      _search = '';
      _searchController.clear();
    });
    if (_scaffold.currentState?.isDrawerOpen ?? false) Navigator.pop(context);
  }

  Future<bool> _flushNotes() async =>
      await _notesKey.currentState?.flush() ?? true;
  void _addTask() => showTaskDialog(
    context,
    widget.workspace,
    listId: _listId,
    date: _section == 'today' ? DateTime.now() : null,
  );
  Future<void> _addNote() async {
    if (_creatingNote) return;
    _creatingNote = true;
    if (!await _flushNotes()) {
      _creatingNote = false;
      return;
    }
    final note = PlanivroNote(title: 'Без названия');
    try {
      await widget.workspace.saveNote(note);
      if (mounted) {
        setState(() {
          _section = 'notes';
          _noteId = note.id;
          _listId = null;
          _search = '';
          _searchController.clear();
        });
      }
    } catch (error) {
      if (mounted) showFailure(context, error);
    } finally {
      _creatingNote = false;
    }
  }

  String get _title => switch (_section) {
    'week' => 'Моя неделя',
    'today' => 'Сегодня',
    'notes' => 'Заметки',
    'list' =>
      widget.workspace.lists.where((l) => l.id == _listId).firstOrNull?.name ??
          'Все задачи',
    _ => 'Все задачи',
  };
  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.keyN, control: true): _addTask,
      const SingleActivator(
        LogicalKeyboardKey.keyN,
        control: true,
        shift: true,
      ): _addNote,
    },
    child: AnimatedBuilder(
      animation: widget.workspace,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final desktop = constraints.maxWidth >= 1040;
          final compact = constraints.maxWidth < 650;
          return Scaffold(
            key: _scaffold,
            backgroundColor: PlanivroColors.canvas,
            drawer: desktop
                ? null
                : Drawer(width: 280, child: SafeArea(child: _sidebar())),
            body: SafeArea(
              child: Row(
                children: [
                  if (desktop) SizedBox(width: 232, child: _sidebar()),
                  Expanded(
                    child: Column(
                      children: [
                        Container(
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            border: Border(
                              bottom: BorderSide(color: PlanivroColors.border),
                            ),
                          ),
                          padding: EdgeInsets.fromLTRB(
                            compact ? 12 : 26,
                            17,
                            compact ? 12 : 26,
                            17,
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  if (!desktop)
                                    IconButton(
                                      tooltip: 'Открыть меню',
                                      onPressed: () =>
                                          _scaffold.currentState!.openDrawer(),
                                      icon: const Icon(Icons.menu),
                                    ),
                                  Expanded(
                                    child: Text(
                                      _title,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 25,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -.6,
                                      ),
                                    ),
                                  ),
                                  if (!compact) ..._creationButtons(),
                                ],
                              ),
                              if (compact) ...[
                                const SizedBox(height: 12),
                                Row(children: _creationButtons(expand: true)),
                              ],
                            ],
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            compact ? 16 : 28,
                            18,
                            compact ? 16 : 28,
                            16,
                          ),
                          child: TextField(
                            controller: _searchController,
                            onChanged: (value) =>
                                setState(() => _search = value),
                            decoration: InputDecoration(
                              hintText: _section == 'notes'
                                  ? 'Найти заметку'
                                  : 'Найти задачу',
                              prefixIcon: const Icon(Icons.search, size: 21),
                              suffixIcon: _search.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Очистить поиск',
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _search = '');
                                      },
                                      icon: const Icon(Icons.close, size: 18),
                                    ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 13,
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              compact ? 16 : 28,
                              0,
                              compact ? 16 : 28,
                              compact ? 16 : 24,
                            ),
                            child: _section == 'notes'
                                ? NotesView(
                                    key: _notesKey,
                                    workspace: widget.workspace,
                                    selectedId: _noteId,
                                    onSelected: (id) =>
                                        setState(() => _noteId = id),
                                    onCreate: _addNote,
                                    search: _search,
                                  )
                                : TasksView(
                                    key: ValueKey('$_section/$_listId'),
                                    workspace: widget.workspace,
                                    mode: _section == 'week'
                                        ? TasksViewMode.week
                                        : _section == 'today'
                                        ? TasksViewMode.today
                                        : TasksViewMode.all,
                                    listId: _listId,
                                    search: _search,
                                    onOpenNote: (id) => setState(() {
                                      _section = 'notes';
                                      _noteId = id;
                                      _search = '';
                                      _searchController.clear();
                                    }),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
  List<Widget> _creationButtons({bool expand = false}) {
    final task = FilledButton.icon(
      onPressed: _addTask,
      icon: const Icon(Icons.add, size: 20),
      label: const Text('Добавить задачу'),
    );
    final note = OutlinedButton.icon(
      onPressed: _addNote,
      icon: const Icon(Icons.note_add_outlined, size: 19),
      label: const Text('Добавить заметку'),
    );
    return [
      if (expand) Expanded(child: task) else task,
      const SizedBox(width: 10),
      if (expand) Expanded(child: note) else note,
    ];
  }

  Widget _sidebar() => Container(
    decoration: const BoxDecoration(
      color: PlanivroColors.sidebar,
      border: Border(right: BorderSide(color: PlanivroColors.border)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 28, 16, 28),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: PlanivroColors.blue,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.view_week_rounded,
                  color: Colors.white,
                  size: 21,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Planivro',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.7,
                  ),
                ),
              ),
            ],
          ),
        ),
        _nav('all', 'Все задачи', Icons.checklist_outlined),
        _nav('today', 'Сегодня', Icons.wb_sunny_outlined),
        _nav('week', 'Неделя', Icons.view_week_outlined),
        _nav('notes', 'Заметки', Icons.description_outlined),
        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.only(left: 22, right: 10),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'МОИ СПИСКИ',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                    color: PlanivroColors.muted,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Создать список',
                onPressed: () async {
                  final id = await showListDialog(context, widget.workspace);
                  if (id != null && mounted) {
                    await _navigate('list', listId: id);
                  }
                },
                icon: const Icon(Icons.add, size: 20),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            children: [
              if (widget.workspace.lists.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(12, 6, 12, 10),
                  child: Text(
                    'Создайте список для личных дел или проекта.',
                    style: TextStyle(
                      fontSize: 13,
                      color: PlanivroColors.muted,
                      height: 1.5,
                    ),
                  ),
                ),
              ...widget.workspace.lists.map(
                (list) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Material(
                    color: _listId == list.id
                        ? const Color(0xFFDCE5FF)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    child: ListTile(
                      contentPadding: const EdgeInsets.only(left: 14, right: 0),
                      minLeadingWidth: 12,
                      leading: Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: Color(list.color),
                          shape: BoxShape.circle,
                        ),
                      ),
                      title: Text(
                        list.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14),
                      ),
                      onTap: () => _navigate('list', listId: list.id),
                      trailing: PopupMenuButton<String>(
                        tooltip: 'Действия со списком',
                        icon: const Icon(Icons.more_horiz, size: 18),
                        onSelected: (action) async {
                          if (action == 'rename') {
                            await showListDialog(
                              context,
                              widget.workspace,
                              list: list,
                            );
                          } else if (await confirmDelete(
                            context,
                            title: 'Удалить список «${list.name}»?',
                            message: 'Задачи останутся в «Все задачи», но больше не будут принадлежать этому списку.',
                          )) {
                            try {
                              await widget.workspace.deleteList(list.id);
                              if (_listId == list.id) _navigate('all');
                            } catch (error) {
                              if (mounted) showFailure(context, error);
                            }
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'rename',
                            child: Text('Переименовать'),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Удалить список'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const Divider(indent: 20, endIndent: 20),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.storage_outlined,
                    size: 16,
                    color: PlanivroColors.muted,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Локальное пространство',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              const Text(
                'Данные на этом устройстве',
                style: TextStyle(fontSize: 11, color: PlanivroColors.muted),
              ),
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: () => showAboutDialog(
                  context: context,
                  applicationName: 'Planivro',
                  applicationVersion: '0.1.0 · ранняя версия',
                  children: [
                    const Text(
                      'Задачи, планы на неделю и заметки работают без интернета. Сейчас данные хранятся на этом устройстве. Регистрация, синхронизация и обновления через интернет находятся в разработке.',
                    ),
                  ],
                ),
                icon: const Icon(Icons.info_outline, size: 17),
                label: const Text('О приложении'),
              ),
            ],
          ),
        ),
      ],
    ),
  );
  Widget _nav(String id, String title, IconData icon) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    child: Material(
      color: _section == id ? const Color(0xFFDCE5FF) : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: ListTile(
        minTileHeight: 48,
        leading: Icon(
          icon,
          size: 21,
          color: _section == id ? PlanivroColors.blue : PlanivroColors.muted,
        ),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: _section == id ? FontWeight.w600 : FontWeight.w400,
            color: _section == id ? PlanivroColors.blue : PlanivroColors.ink,
          ),
        ),
        onTap: () => _navigate(id),
      ),
    ),
  );
}
