import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;

import 'dart:ui' show AppExitResponse;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    as localization;
import 'package:flutter_quill/flutter_quill.dart';

import 'workspace/workspace_controller.dart';
import '../features/lists/presentation/list_dialog.dart';
import '../features/lists/presentation/list_actions.dart';
import '../features/tasks/presentation/task_dialog.dart';
import '../features/tasks/presentation/tasks_view.dart';
import '../features/notes/presentation/notes_view.dart';
import '../shared/ui/empty_state.dart';
import '../shared/ui/planivro_colors.dart';
import 'planivro_theme.dart';
import 'workspace_sidebar.dart';

const _applicationVersion = String.fromEnvironment(
  'FLUTTER_BUILD_NAME',
  defaultValue: 'development',
);

class PlanivroApp extends StatelessWidget {
  const PlanivroApp({
    super.key,
    required this.controller,
    this.onProfile,
    this.onWorkspaceFlushChanged,
    this.accountLabel = 'Профиль',
    this.accountStatus = 'Локальное пространство',
  });
  final WorkspaceController controller;
  final Future<void> Function(BuildContext, Future<bool> Function())? onProfile;
  final void Function(WorkspaceController, Future<bool> Function()?)?
  onWorkspaceFlushChanged;
  final String accountLabel;
  final String accountStatus;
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
    home: _WorkspaceShell(
      workspace: controller,
      onProfile: onProfile,
      onWorkspaceFlushChanged: onWorkspaceFlushChanged,
      accountLabel: accountLabel,
      accountStatus: accountStatus,
    ),
  );
}

class _WorkspaceShell extends StatefulWidget {
  const _WorkspaceShell({
    required this.workspace,
    this.onProfile,
    this.onWorkspaceFlushChanged,
    required this.accountLabel,
    required this.accountStatus,
  });
  final WorkspaceController workspace;
  final Future<void> Function(BuildContext, Future<bool> Function())? onProfile;
  final void Function(WorkspaceController, Future<bool> Function()?)?
  onWorkspaceFlushChanged;
  final String accountLabel;
  final String accountStatus;
  @override
  State<_WorkspaceShell> createState() => _WorkspaceShellState();
}

class _WorkspaceShellState extends State<_WorkspaceShell> {
  String _section = 'week';
  String? _listId;
  String? _noteId;
  String _search = '';
  PlanivroTask? _taskToReveal;
  bool _creatingNote = false;
  final _scaffold = GlobalKey<ScaffoldState>();
  final _notesKey = GlobalKey<NotesViewState>();
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(_searchFocusChanged);
    _lifecycle = AppLifecycleListener(
      onPause: () async {
        await _flushWorkspace();
      },
      onExitRequested: () async {
        return await _flushWorkspace()
            ? AppExitResponse.exit
            : AppExitResponse.cancel;
      },
    );
    widget.onWorkspaceFlushChanged?.call(widget.workspace, _flushWorkspace);
  }

  @override
  void dispose() {
    widget.onWorkspaceFlushChanged?.call(widget.workspace, null);
    _lifecycle.dispose();
    _searchController.dispose();
    _searchFocus.removeListener(_searchFocusChanged);
    _searchFocus.dispose();
    super.dispose();
  }

  void _searchFocusChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _navigate(String section, {String? listId}) async {
    if (!await _flushWorkspace() || !mounted) return;
    setState(() {
      _section = section;
      _listId = listId;
      _search = '';
      _taskToReveal = null;
      _searchController.clear();
    });
    if (_scaffold.currentState?.isDrawerOpen ?? false) Navigator.pop(context);
  }

  Future<bool> _flushNotes() async =>
      await _notesKey.currentState?.flush() ?? true;

  Future<bool> _flushWorkspace() async {
    if (!await _flushNotes()) return false;
    try {
      await widget.workspace.flushPendingWrites();
      return mounted;
    } catch (error) {
      if (mounted) showFailure(context, error);
      return false;
    }
  }

  Future<void> _addTask() async {
    if (!await _flushWorkspace() || !mounted) return;
    final task = await showTaskDialog(
      context,
      widget.workspace,
      listId: _listId,
      date: _section == 'today' ? DateTime.now() : null,
      schedule: _section == 'week' ? TaskSchedule.week : null,
    );
    if (task != null && mounted) _showCreatedTask(task);
  }

  void _showCreatedTask(PlanivroTask task) {
    setState(() {
      _search = '';
      _searchController.clear();
      if (_section == 'notes' ||
          (_section == 'today' &&
              (task.schedule != TaskSchedule.day ||
                  !DateUtils.isSameDay(task.plannedDate, DateTime.now())))) {
        _section = task.schedule == TaskSchedule.unscheduled ? 'all' : 'week';
        _listId = null;
      }
      if (_section == 'list' && task.listId != _listId) {
        _section = task.listId == null ? 'all' : 'list';
        _listId = task.listId;
      }
      if (_section == 'week' && task.schedule == TaskSchedule.unscheduled) {
        _section = 'all';
      }
      _taskToReveal = task;
    });
  }

  Future<void> _openNote(String id) async {
    if (!await _flushWorkspace() || !mounted) return;
    setState(() {
      _section = 'notes';
      _noteId = id;
      _listId = null;
      _taskToReveal = null;
      _search = '';
      _searchController.clear();
    });
  }

  Future<void> _addNote() async {
    if (_creatingNote) return;
    _creatingNote = true;
    if (!await _flushWorkspace()) {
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
          _taskToReveal = null;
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
          final selectedList = _selectedList;
          final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
          final showSearch = !keyboardVisible || _searchFocus.hasFocus;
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
                                  if (!compact && !keyboardVisible)
                                    ..._creationButtons(),
                                ],
                              ),
                              if (compact && !keyboardVisible) ...[
                                const SizedBox(height: 12),
                                Row(children: _creationButtons(expand: true)),
                              ],
                              if (selectedList != null &&
                                  MediaQuery.viewInsetsOf(context).bottom == 0)
                                ListActions(
                                  onRename: () => showListDialog(
                                    context,
                                    widget.workspace,
                                    list: selectedList,
                                  ),
                                  onDelete: () => _deleteList(selectedList),
                                ),
                            ],
                          ),
                        ),
                        if (showSearch)
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              compact ? 16 : 28,
                              18,
                              compact ? 16 : 28,
                              16,
                            ),
                            child: TextField(
                              controller: _searchController,
                              focusNode: _searchFocus,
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
                                    taskToReveal: _taskToReveal,
                                    onTaskCreated: _showCreatedTask,
                                    onOpenNote: _openNote,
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
    final note = OutlinedButton.icon(
      onPressed: _addNote,
      icon: const Icon(Icons.note_add_outlined, size: 19),
      label: const Text('Добавить заметку'),
    );
    return [if (expand) Expanded(child: note) else note];
  }

  TaskList? get _selectedList =>
      widget.workspace.lists.where((list) => list.id == _listId).firstOrNull;

  Future<void> _createList() async {
    final id = await showListDialog(context, widget.workspace);
    if (id != null && mounted) await _navigate('list', listId: id);
  }

  Future<void> _deleteList(TaskList list) async {
    if (await deleteListWithConfirmation(context, widget.workspace, list) &&
        mounted &&
        _listId == list.id) {
      await _navigate('all');
    }
  }

  Widget _sidebar() => WorkspaceSidebar(
    section: _section,
    listId: _listId,
    lists: widget.workspace.lists,
    onNavigate: _navigate,
    onCreateList: _createList,
    onRenameList: (list) =>
        showListDialog(context, widget.workspace, list: list),
    onDeleteList: _deleteList,
    accountLabel: widget.accountLabel,
    accountStatus: widget.accountStatus,
    onProfile: widget.onProfile == null
        ? null
        : () => widget.onProfile!(context, _flushWorkspace),
    onAbout: () => showAboutDialog(
      context: context,
      applicationName: 'Planivro',
      applicationVersion: '$_applicationVersion · ранняя версия',
      children: [
        const Text(
          'Задачи и заметки работают без интернета. Вход и профиль доступны при подключении к серверу. Данные пока хранятся на устройстве; синхронизация и обновления через интернет ещё не подключены.',
        ),
      ],
    ),
  );
}
