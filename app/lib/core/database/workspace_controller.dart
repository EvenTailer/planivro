import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../../features/lists/data/list_repository.dart';
import '../../features/lists/data/task_list.dart';
import '../../features/notes/data/note_repository.dart';
import '../../features/notes/data/planivro_note.dart';
import '../../features/tasks/data/task_repository.dart';
import '../../features/tasks/data/task_draft_repository.dart';
import '../../features/tasks/domain/task_draft.dart';
import '../../features/tasks/domain/recurrence.dart';
import '../../features/tasks/domain/task_models.dart';
import 'planivro_database.dart';

export '../../features/lists/data/task_list.dart';
export '../../features/notes/data/planivro_note.dart';
export '../../features/tasks/domain/task_models.dart';
export '../../features/tasks/domain/task_draft.dart';

/// The initial device-local workspace. It is not an authenticated server account.
class WorkspaceController extends ChangeNotifier {
  WorkspaceController._(this.database, this.accountId)
    : _tasksRepository = TaskRepository(database, accountId),
      _listsRepository = ListRepository(database, accountId),
      _notesRepository = NoteRepository(database, accountId),
      _draftRepository = TaskDraftRepository(database, accountId);

  final PlanivroDatabase database;
  final String accountId;
  final TaskRepository _tasksRepository;
  final ListRepository _listsRepository;
  final NoteRepository _notesRepository;
  final TaskDraftRepository _draftRepository;
  TaskDraft? _taskDraft;
  TaskDraft? get taskDraft => _taskDraft;
  bool taskDraftDirty = false;
  String? taskDraftError;
  List<PlanivroTask> _tasks = [];
  List<TaskList> _lists = [];
  List<PlanivroNote> _notes = [];
  Map<String, OccurrenceOverride> _overrides = {};
  Future<void> _writeTail = Future.value();
  Future<void>? _closeFuture;
  bool _disposed = false;

  List<PlanivroTask> get tasks => List.unmodifiable(_tasks);
  List<TaskList> get lists => List.unmodifiable(_lists);
  List<PlanivroNote> get notes => List.unmodifiable(_notes);
  bool get isLoading => false;
  String? error;
  int pendingChangesCount = 0;

  static Future<WorkspaceController> open({
    String? databasePath,
    String accountId = 'local',
  }) async {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,80}$').hasMatch(accountId)) {
      throw ArgumentError('Недопустимый идентификатор пространства');
    }
    if (databasePath == null) {
      final directory = await getApplicationSupportDirectory();
      databasePath = path.join(
        directory.path,
        'Planivro',
        'workspace_$accountId.sqlite',
      );
    }
    return withDatabase(
      await PlanivroDatabase.openFile(databasePath),
      accountId: accountId,
    );
  }

  static Future<WorkspaceController> withDatabase(
    PlanivroDatabase database, {
    String accountId = 'local',
  }) async {
    final workspace = WorkspaceController._(database, accountId);
    try {
      await workspace.refresh();
      workspace._taskDraft = await workspace._draftRepository.load();
      if (workspace._taskDraft?.listId != null &&
          !workspace._lists.any(
            (list) => list.id == workspace._taskDraft!.listId,
          )) {
        await workspace.saveTaskDraft(
          workspace._taskDraft!.copyWith(clearList: true),
        );
      }
      return workspace;
    } catch (_) {
      await database.close();
      rethrow;
    }
  }

  Future<void> _load() async {
    final tasks = await _tasksRepository.load();
    final lists = await _listsRepository.load();
    final notes = await _notesRepository.load();
    final overrides = await _tasksRepository.loadOverrides();
    final count = await database.pendingCount(accountId);
    _tasks = tasks;
    _lists = lists;
    _notes = notes..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    _overrides = overrides;
    pendingChangesCount = count;
  }

  Future<void> refresh() => _commit(() async {});

  Future<void> saveTaskDraft(TaskDraft draft) {
    if (_disposed || _closeFuture != null) {
      return Future.error(StateError('Пространство закрыто'));
    }
    _taskDraft = draft;
    taskDraftDirty = true;
    return _commit(() async {
      try {
        final stored =
            draft.listId != null &&
                !_lists.any((list) => list.id == draft.listId)
            ? draft.copyWith(clearList: true)
            : draft;
        await _draftRepository.save(stored);
        if (identical(_taskDraft, draft)) {
          _taskDraft = stored;
          taskDraftDirty = false;
          taskDraftError = null;
        }
      } catch (_) {
        if (identical(_taskDraft, draft)) {
          taskDraftError = 'Черновик не сохранён на устройстве';
        }
        rethrow;
      }
    }, reload: false);
  }

  Future<void> flushPendingWrites() async {
    while (true) {
      final observed = _writeTail;
      await observed;
      if (taskDraftDirty && _taskDraft != null) {
        await saveTaskDraft(_taskDraft!);
      }
      if (identical(observed, _writeTail) && !taskDraftDirty) return;
    }
  }

  Future<PlanivroTask> submitTaskDraft(TaskDraft draft) async {
    final task = draft.toTask();
    late PlanivroTask saved;
    await _commit(() async {
      final cleared = draft.afterSubmission();
      late int pending;
      await database.transaction(() async {
        saved = await _saveTask(task);
        await _draftRepository.save(
          identical(_taskDraft, draft) ? cleared : _taskDraft ?? cleared,
        );
        pending = await database.pendingCount(accountId);
      });
      // After commit, refresh failure must not turn a durable submission into
      // a retryable failure that creates a second task.
      _tasks = [..._tasks.where((value) => value.id != saved.id), saved];
      pendingChangesCount = pending;
      if (identical(_taskDraft, draft) || _taskDraft == null) {
        _taskDraft = cleared;
        taskDraftDirty = false;
        taskDraftError = null;
      }
    }, reload: false);
    return saved;
  }

  Future<void> _commit(Future<void> Function() action, {bool reload = true}) {
    if (_disposed || _closeFuture != null) {
      return Future.error(StateError('Пространство закрыто'));
    }
    final result = Completer<void>();
    _writeTail = _writeTail.then((_) async {
      try {
        await action();
        if (reload) await _load();
        error = null;
        if (!_disposed) notifyListeners();
        result.complete();
      } catch (exception, stack) {
        error = 'Не удалось сохранить изменения: $exception';
        if (!_disposed) notifyListeners();
        result.completeError(exception, stack);
      }
    });
    return result.future;
  }

  Future<void> saveList({
    String? id,
    required String name,
    int color = 0xFF527565,
  }) => _commit(() async {
    final title = name.trim();
    if (title.isEmpty) throw ArgumentError('Введите название списка');
    if (_lists.any(
      (list) => list.id != id && list.name.toLowerCase() == title.toLowerCase(),
    )) {
      throw ArgumentError('Список с таким названием уже существует');
    }
    if (id != null && !_lists.any((list) => list.id == id)) {
      throw StateError('Список не найден');
    }
    await _listsRepository.save(TaskList(id: id, name: title, color: color));
  });

  Future<void> deleteList(String id) => _commit(() async {
    final list = _lists.where((value) => value.id == id).firstOrNull;
    if (list == null) throw StateError('Список не найден');
    final before = _taskDraft;
    final cleared = before?.listId == id
        ? before!.copyWith(clearList: true)
        : null;
    await database.transaction(() async {
      await _listsRepository.delete(list);
      if (cleared != null) await _draftRepository.save(cleared);
    });
    if (cleared != null && identical(_taskDraft, before)) _taskDraft = cleared;
  });

  Future<void> saveTask(PlanivroTask task) => _commit(() async {
    await _saveTask(task);
  });

  Future<PlanivroTask> _saveTask(PlanivroTask task) async {
    if (task.title.trim().isEmpty) {
      throw ArgumentError('Введите название задачи');
    }
    if (task.listId != null && !_lists.any((list) => list.id == task.listId)) {
      throw ArgumentError('Выбранный список не существует');
    }
    if (task.noteId != null && !_notes.any((note) => note.id == task.noteId)) {
      throw ArgumentError('Выбранная заметка не существует');
    }
    if (task.schedule != TaskSchedule.unscheduled && task.plannedDate == null) {
      throw ArgumentError('Выберите день или неделю');
    }
    if (task.repeats && task.schedule != TaskSchedule.day) {
      throw ArgumentError('Повторение доступно для задач на определённые дни');
    }
    if (task.recurrence.weekdays.any((day) => day < 1 || day > 7)) {
      throw ArgumentError('Недопустимый день повторения');
    }
    if (task.schedule == TaskSchedule.day &&
        task.scheduledTime != null &&
        !RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(task.scheduledTime!)) {
      throw ArgumentError('Укажите время в формате ЧЧ:ММ');
    }
    if (task.repeats && task.reminderAt != null) {
      throw ArgumentError(
        'Напоминания для повторяющихся задач пока недоступны',
      );
    }
    if (task.repeats &&
        task.recurrence.until != null &&
        dateOnly(task.recurrence.until!).isBefore(task.plannedDate!)) {
      throw ArgumentError('Окончание повторения не может быть раньше начала');
    }
    final normalized = task.copyWith(
      title: task.title.trim(),
      clearDate: task.schedule == TaskSchedule.unscheduled,
      plannedDate: task.schedule == TaskSchedule.week
          ? weekStart(task.plannedDate!)
          : task.plannedDate,
      completed: task.repeats ? false : task.completed,
      clearTime: task.schedule != TaskSchedule.day,
      clearReminder: task.schedule != TaskSchedule.day,
    );
    await _tasksRepository.save(normalized);
    return normalized;
  }

  Future<void> deleteTask(String id) => _commit(() async {
    final task = _tasks.where((value) => value.id == id).firstOrNull;
    if (task == null) throw StateError('Задача не найдена');
    await _tasksRepository.delete(task);
  });

  List<TaskOccurrence> occurrences(DateTime start, DateTime end) =>
      expandOccurrences(_tasks, _overrides, start, end);

  Future<void> toggleOccurrence(TaskOccurrence occurrence) => _commit(() async {
    final task = _tasks
        .where((value) => value.id == occurrence.task.id)
        .firstOrNull;
    if (task == null) throw StateError('Задача не найдена');
    if (!task.repeats) {
      await _tasksRepository.save(task.copyWith(completed: !task.completed));
    } else {
      final original = occurrence.originalDate;
      if (original == null || !isRecurrenceDate(task, original)) {
        throw StateError('Повторение изменено');
      }
      final current =
          _overrides[occurrence.key] ??
          OccurrenceOverride(taskId: task.id, originalDate: original);
      await _tasksRepository.saveOverride(
        current.copyWith(completed: !(current.completed ?? false)),
      );
    }
  });

  Future<void> moveOccurrence(TaskOccurrence occurrence, DateTime? date) =>
      _commit(() async {
        final task = _tasks
            .where((value) => value.id == occurrence.task.id)
            .firstOrNull;
        if (task == null) throw StateError('Задача не найдена');
        if (!task.repeats) {
          await _tasksRepository.save(
            task.copyWith(
              schedule: date == null
                  ? TaskSchedule.unscheduled
                  : task.schedule == TaskSchedule.week
                  ? TaskSchedule.week
                  : TaskSchedule.day,
              plannedDate: date == null
                  ? null
                  : task.schedule == TaskSchedule.week
                  ? weekStart(date)
                  : date,
              clearDate: date == null,
              clearTime: date == null,
              clearReminder: date == null,
            ),
          );
        } else {
          final original = occurrence.originalDate;
          if (date == null) {
            throw ArgumentError('Для отдельного повторения выберите день');
          }
          if (original == null || !isRecurrenceDate(task, original)) {
            throw StateError('Повторение изменено');
          }
          final current =
              _overrides[occurrence.key] ??
              OccurrenceOverride(taskId: task.id, originalDate: original);
          await _tasksRepository.saveOverride(
            current.copyWith(movedDate: dateOnly(date), hasMoved: true),
          );
        }
      });

  Future<void> saveNote(PlanivroNote note) => _commit(() async {
    final decoded = jsonDecode(note.deltaJson);
    if (decoded is! List || decoded.isEmpty) {
      throw const FormatException('Некорректный документ заметки');
    }
    final text = StringBuffer();
    for (final op in decoded) {
      if (op is! Map ||
          !op.containsKey('insert') ||
          (op['insert'] is! String && op['insert'] is! Map) ||
          (op.containsKey('attributes') && op['attributes'] is! Map)) {
        throw const FormatException('Некорректная операция документа');
      }
      if (op['insert'] is String) text.write(op['insert']);
    }
    if (!text.toString().endsWith('\n')) {
      throw const FormatException(
        'Документ должен заканчиваться новой строкой',
      );
    }
    await _notesRepository.save(
      note.copyWith(
        title: note.title.trim().isEmpty ? 'Без названия' : note.title.trim(),
        plainText: text.toString(),
      ),
    );
  });

  Future<void> deleteNote(String id) => _commit(() async {
    final note = _notes.where((value) => value.id == id).firstOrNull;
    if (note == null) throw StateError('Заметка не найдена');
    await _notesRepository.delete(note);
  });

  Future<void> close() =>
      _closeFuture ??= _writeTail.then((_) => database.close());

  @override
  void dispose() {
    _disposed = true;
    unawaited(close());
    super.dispose();
  }
}
