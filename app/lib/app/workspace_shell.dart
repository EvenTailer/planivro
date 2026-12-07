import 'dart:ui' show AppExitResponse;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'workspace/workspace_controller.dart';
import '../features/lists/presentation/list_dialog.dart';
import '../features/lists/presentation/list_actions.dart';
import '../features/tasks/presentation/task_dialog.dart';
import '../features/tasks/presentation/tasks_view.dart';
import '../features/notes/presentation/notes_view.dart';
import '../shared/ui/empty_state.dart';
import '../features/settings/presentation/settings_controller.dart';
import '../features/settings/presentation/settings_dialog.dart';
import 'workspace_sidebar.dart';
import 'workspace_header.dart';
import 'workspace_search.dart';
import 'workspace_creation_menu.dart';
import 'sidebar_transition.dart';

final _applicationVersion = String.fromEnvironment(
  'FLUTTER_BUILD_NAME',
  defaultValue: 'development',
);

class WorkspaceShell extends StatefulWidget {
  const WorkspaceShell({
    super.key,
    required this.workspace,
    this.onProfile,
    this.syncAction,
    this.updateAction,
    required this.settings,
    this.onAdministration,
    this.onUpdates,
    this.onWorkspaceFlushChanged,
    required this.accountLabel,
    required this.accountStatus,
  });
  final WorkspaceController workspace;
  final Widget? syncAction;
  final Widget? updateAction;
  final Future<void> Function(BuildContext, Future<bool> Function())? onProfile;
  final void Function(WorkspaceController, Future<bool> Function()?)?
  onWorkspaceFlushChanged;
  final SettingsController settings;
  final Future<void> Function(BuildContext)? onAdministration;
  final Future<void> Function(BuildContext)? onUpdates;
  final String accountLabel;
  final String accountStatus;
  @override
  State<WorkspaceShell> createState() => _WorkspaceShellState();
}

class _WorkspaceShellState extends State<WorkspaceShell> {
  SettingsController get _settings => widget.settings;
  String _section = 'week';
  String? _listId;
  String? _noteId;
  String _search = '';
  PlanivroTask? _taskToReveal;
  bool _creatingNote = false;
  bool? _sidebarVisible;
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
      date: DateTime.now(),
      schedule: TaskSchedule.day,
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

  Future<void> _openAdministration() async {
    if (!await _flushWorkspace() || !mounted) return;
    await widget.onAdministration?.call(context);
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
      SingleActivator(LogicalKeyboardKey.keyN, control: true): _addTask,
      SingleActivator(LogicalKeyboardKey.keyN, control: true, shift: true):
          _addNote,
    },
    child: AnimatedBuilder(
      animation: widget.workspace,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final desktop =
              constraints.maxWidth >= 900 &&
              MediaQuery.viewInsetsOf(context).bottom == 0;
          final pinnedNavigation = constraints.maxWidth >= 650;
          final sidebarVisible = _sidebarVisible ?? constraints.maxWidth >= 900;
          final compact = constraints.maxWidth < 650;
          final selectedList = _selectedList;
          final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
          final showSearch =
              _section != 'notes' &&
              (!keyboardVisible || _searchFocus.hasFocus);
          return Scaffold(
            key: _scaffold,
            floatingActionButton: keyboardVisible
                ? null
                : WorkspaceCreationMenu(
                    key: ValueKey('creation-$_section/$_listId'),
                    onTask: _addTask,
                    onNote: _addNote,
                  ),
            floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
            backgroundColor: Theme.of(context)
                .colorScheme
                .surfaceContainerLowest,
            drawer: pinnedNavigation
                ? null
                : Drawer(
                    width: 280,
                    child: RepaintBoundary(child: SafeArea(child: _sidebar())),
                  ),
            body: SafeArea(
              child: Row(
                children: [
                  if (pinnedNavigation)
                    SidebarTransition(
                      visible: sidebarVisible,
                      child: _sidebar(),
                    ),
                  Expanded(
                    child: Column(
                      children: [
                        WorkspaceHeader(
                          syncAction: widget.syncAction,
                          updateAction: widget.updateAction,
                          title: _title,
                          desktop: pinnedNavigation,
                          compact: compact,
                          sidebarVisible: pinnedNavigation && sidebarVisible,
                          onMenu: () {
                            Tooltip.dismissAllToolTips();
                            FocusScope.of(context).unfocus();
                            if (pinnedNavigation) {
                              setState(() => _sidebarVisible = !sidebarVisible);
                            } else {
                              _scaffold.currentState!.openDrawer();
                            }
                          },
                          onToggleTheme: _toggleTheme,
                          themeBusy: _settings.saving,
                          onProfile: widget.onProfile == null
                              ? null
                              : _openProfile,
                          search: desktop && showSearch ? _searchField() : null,
                          onRenameList: selectedList == null
                              ? null
                              : () => showListDialog(
                                  context,
                                  widget.workspace,
                                  list: selectedList,
                                ),
                          onDeleteList: selectedList == null
                              ? null
                              : () => _deleteList(selectedList),
                        ),
                        if (showSearch && !desktop)
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              compact ? 16 : 28,
                              12,
                              compact ? 16 : 28,
                              12,
                            ),
                            child: _searchField(),
                          ),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              compact ? 16 : 28,
                              desktop ? 24 : 0,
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
                                    keyboardVisible: keyboardVisible,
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
  Widget _searchField() => WorkspaceSearch(
    controller: _searchController,
    focusNode: _searchFocus,
    notes: _section == 'notes',
    onChanged: (value) => setState(() => _search = value),
    onClear: () {
      _searchController.clear();
      setState(() => _search = '');
    },
  );

  Future<void> _toggleTheme() async {
    try {
      await _settings.setTheme(
        Theme.of(context).brightness == Brightness.dark
            ? ThemeMode.light
            : ThemeMode.dark,
      );
    } catch (error) {
      if (mounted) showFailure(context, error);
    }
  }

  Future<void> _openProfile() async {
    if (await _flushWorkspace() && mounted) {
      await widget.onProfile?.call(context, _flushWorkspace);
    }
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
    onSettings: () => showSettingsDialog(
      context,
      _settings,
      onUpdates: widget.onUpdates == null
          ? null
          : () => widget.onUpdates!(context),
      onProfile: widget.onProfile == null
          ? null
          : () => widget.onProfile!(context, _flushWorkspace),
      onAdministration: widget.onAdministration == null
          ? null
          : _openAdministration,
    ),
    onAdministration: widget.onAdministration == null
        ? null
        : _openAdministration,
    onAbout: () => showAboutDialog(
      context: context,
      applicationName: 'Planivro',
      applicationVersion: '$_applicationVersion · ранняя версия',
      children: [
        Text(
          'Задачи и заметки работают без интернета. После входа изменения синхронизируются с тем же аккаунтом на других устройствах. Статус обмена доступен по кнопке облака. Обновления Android доступны в настройках приложения.',
        ),
      ],
    ),
  );
}
