import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../features/lists/domain/task_list.dart';
import '../../features/notes/domain/planivro_note.dart';
import '../../features/notes/domain/note_document.dart';
import '../../features/statistics/domain/task_summary.dart';
import '../../features/tasks/domain/task_draft.dart';
import '../../features/tasks/domain/recurrence.dart';
import '../../features/tasks/domain/task_models.dart';
import '../../features/tasks/domain/task_query.dart';
import '../../features/tasks/domain/task_reminder.dart';
import '../../features/tasks/domain/task_validation.dart';
import '../../features/tasks/domain/calendar_bounds.dart';
import 'workspace_store.dart';

export '../../features/lists/domain/task_list.dart';
export '../../features/notes/domain/planivro_note.dart';
export '../../features/tasks/domain/task_models.dart';
export '../../features/tasks/domain/task_draft.dart';

/// Serializes local workspace commands and publishes committed snapshots.
/// Account authentication and synchronization have separate lifecycles.
class WorkspaceController extends ChangeNotifier {
  WorkspaceController(this.store, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final WorkspaceStore store;
  final DateTime Function() _now;
  String get accountId => store.accountId;
  TaskDraft? _taskDraft;
  TaskDraft? get taskDraft => _taskDraft;
  bool _taskDraftDirty = false;
  String? _taskDraftError;
  List<PlanivroTask> _tasks = [];
  List<TaskList> _lists = [];
  List<PlanivroNote> _notes = [];
  Map<String, OccurrenceOverride> _overrides = {};
  Map<String, List<String>> _boardOrder = {};
  Future<void> _writeTail = Future.value();
  Future<void>? _closeFuture;
  bool _disposed = false;

  List<PlanivroTask> get tasks => List.unmodifiable(_tasks);
  List<TaskList> get lists => List.unmodifiable(_lists);
  List<PlanivroNote> get notes => List.unmodifiable(_notes);
  TaskSummary summary(SummaryPeriod period) => summarizeTasks(
    period,
    tasks: _tasks,
    overrides: _overrides,
    lists: _lists,
  );
  bool get taskDraftDirty => _taskDraftDirty;
  String? get taskDraftError => _taskDraftError;
  int get pendingChangesCount => _pendingChangesCount;
  String? get error => _error;
  String? _error;
  int _pendingChangesCount = 0;

  Future<void> initialize() async {
    await refresh();
    _taskDraft = await store.loadDraft();
    if (_taskDraft != null) {
      final normalized = _normalizeDraftLinks(_taskDraft!);
      if (!identical(normalized, _taskDraft)) await saveTaskDraft(normalized);
    }
  }

  TaskDraft _normalizeDraftLinks(TaskDraft draft) {
    final clearList =
        draft.listId != null && !_lists.any((list) => list.id == draft.listId);
    final clearNote =
        draft.noteId != null && !_notes.any((note) => note.id == draft.noteId);
    return clearList || clearNote
        ? draft.copyWith(clearList: clearList, clearNote: clearNote)
        : draft;
  }

  void _apply(WorkspaceSnapshot snapshot) {
    _tasks = snapshot.tasks;
    _lists = snapshot.lists;
    _notes = [...snapshot.notes]
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    _overrides = snapshot.overrides;
    _boardOrder = snapshot.boardOrder;
    _pendingChangesCount = snapshot.pendingChanges;
  }

  Future<void> refresh() => _commit(() async {});

  Future<void> saveTaskDraft(TaskDraft draft) {
    if (_disposed || _closeFuture != null) {
      return Future.error(StateError('Пространство закрыто'));
    }
    _taskDraft = draft;
    _taskDraftDirty = true;
    return _commit(() async {
      try {
        final stored = _normalizeDraftLinks(draft);
        await store.saveDraft(stored);
        if (identical(_taskDraft, draft)) {
          _taskDraft = stored;
          _taskDraftDirty = false;
          _taskDraftError = null;
        }
      } catch (_) {
        if (identical(_taskDraft, draft)) {
          _taskDraftError = 'Черновик не сохранён на устройстве';
        }
        rethrow;
      }
    }, reload: false);
  }

  Future<void> flushPendingWrites() async {
    while (true) {
      final observed = _writeTail;
      await observed;
      if (_taskDraftDirty && _taskDraft != null) {
        await saveTaskDraft(_taskDraft!);
      }
      if (identical(observed, _writeTail) && !_taskDraftDirty) return;
    }
  }

  Future<PlanivroTask> submitTaskDraft(TaskDraft draft) async {
    final task = draft.toTask();
    late PlanivroTask saved;
    await _commit(() async {
      final cleared = draft.afterSubmission();
      late int pending;
      await store.transaction(() async {
        saved = await _saveTask(task);
        await store.saveDraft(
          identical(_taskDraft, draft) ? cleared : _taskDraft ?? cleared,
        );
        pending = await store.pendingCount();
      });
      // After commit, refresh failure must not turn a durable submission into
      // a retryable failure that creates a second task.
      _tasks = [..._tasks.where((value) => value.id != saved.id), saved];
      _pendingChangesCount = pending;
      if (identical(_taskDraft, draft) || _taskDraft == null) {
        _taskDraft = cleared;
        _taskDraftDirty = false;
        _taskDraftError = null;
      }
    }, reload: false);
    return saved;
  }

  Future<void> _commit(
    Future<void> Function() action, {
    bool reload = true,
    void Function()? onCommitted,
  }) {
    if (_disposed || _closeFuture != null) {
      return Future.error(StateError('Пространство закрыто'));
    }
    final result = Completer<void>();
    _writeTail = _writeTail.then((_) async {
      try {
        if (reload) {
          final snapshot = await store.transaction(() async {
            await action();
            return store.load();
          });
          _apply(snapshot);
        } else {
          await action();
        }
        onCommitted?.call();
        _error = null;
        if (!_disposed) notifyListeners();
        result.complete();
      } catch (exception, stack) {
        _error = 'Не удалось сохранить изменения на устройстве';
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
    await store.saveList(TaskList(id: id, name: title, color: color));
  });

  Future<void> deleteList(String id) {
    TaskDraft? before;
    TaskDraft? cleared;
    return _commit(
      () async {
        final list = _lists.where((value) => value.id == id).firstOrNull;
        if (list == null) throw StateError('Список не найден');
        before = _taskDraft;
        cleared = before?.listId == id
            ? before!.copyWith(clearList: true)
            : null;
        await store.deleteList(list);
        if (cleared != null) await store.saveDraft(cleared!);
      },
      onCommitted: () {
        if (cleared != null && identical(_taskDraft, before)) {
          _taskDraft = cleared;
        }
      },
    );
  }

  Future<void> saveTask(PlanivroTask task, {bool preserveCompletion = false}) =>
      _commit(() async {
        if (preserveCompletion) {
          final existing = _tasks
              .where((item) => item.id == task.id)
              .firstOrNull;
          if (existing == null) throw StateError('Задача не найдена');
          task = task.copyWith(
            completed: existing.completed,
            completedOn: existing.completedOn,
            clearCompletedOn: existing.completedOn == null,
          );
        }
        await _saveTask(task);
      });

  Future<PlanivroTask> _saveTask(PlanivroTask task) async {
    final normalized = validateTask(
      task,
      listIds: _lists.map((list) => list.id),
      noteIds: _notes.map((note) => note.id),
    );
    await store.saveTask(normalized);
    final subtaskIds = normalized.subtasks.map((item) => item.id).toSet();
    for (final current in _overrides.values.where(
      (value) => value.taskId == task.id,
    )) {
      final retained = current.completedSubtaskIds.intersection(subtaskIds);
      if (retained.length != current.completedSubtaskIds.length) {
        await store.saveOverride(
          current.copyWith(completedSubtaskIds: retained),
        );
      }
    }
    return normalized;
  }

  Future<void> toggleSubtask(TaskOccurrence occurrence, String subtaskId) =>
      _commit(() async {
        final task = _tasks
            .where((value) => value.id == occurrence.task.id)
            .firstOrNull;
        if (task == null) throw StateError('Задача не найдена');
        final subtask = task.subtasks
            .where((item) => item.id == subtaskId)
            .firstOrNull;
        if (subtask == null) throw StateError('Подзадача не найдена');
        if (!task.repeats) {
          await _saveTask(
            task.copyWith(
              subtasks: [
                for (final item in task.subtasks)
                  item.id == subtaskId
                      ? item.copyWith(completed: !item.completed)
                      : item,
              ],
            ),
          );
          return;
        }
        final original = occurrence.originalDate;
        if (original == null || !isRecurrenceDate(task, original)) {
          throw StateError('Повторение изменено');
        }
        final key = '${task.id}@${dateKey(original)}';
        final current =
            _overrides[key] ??
            OccurrenceOverride(taskId: task.id, originalDate: original);
        final completed = {...current.completedSubtaskIds};
        if (!completed.remove(subtaskId)) completed.add(subtaskId);
        await store.saveOverride(
          current.copyWith(completedSubtaskIds: completed),
        );
      });

  Future<void> deleteTask(String id) => _commit(() async {
    final task = _tasks.where((value) => value.id == id).firstOrNull;
    if (task == null) throw StateError('Задача не найдена');
    await store.deleteTask(task);
  });

  List<TaskOccurrence> occurrences(DateTime start, DateTime end) =>
      expandOccurrences(_tasks, _overrides, start, end);

  String _boardDayKey(DateTime? date) =>
      date == null ? 'unscheduled' : dateKey(date);

  bool hasBoardPosition(TaskOccurrence item) =>
      _boardOrder[_boardDayKey(item.date)]?.contains(item.key) ?? false;

  List<TaskOccurrence> orderedBoardDay(
    DateTime? date,
    Iterable<TaskOccurrence> items,
  ) {
    final remaining = {for (final item in items) item.key: item};
    final saved = _boardOrder[_boardDayKey(date)] ?? const [];
    return [
      for (final key in saved) ?remaining.remove(key),
      ...remaining.values,
    ];
  }

  Future<void> reorderBoardDay(
    TaskOccurrence moving,
    TaskOccurrence anchor, {
    required bool after,
  }) => _commit(() async {
    final date = moving.date;
    if (date != anchor.date || moving.key == anchor.key) return;
    final day = date ?? dateOnly(DateTime.now());
    final available = occurrences(
      day,
      day,
    ).where((item) => item.date == date && !item.isWeekTask);
    final order = orderedBoardDay(
      date,
      const TaskQuery().apply(available),
    ).map((item) => item.key).toList();
    final from = order.indexOf(moving.key);
    final target = order.indexOf(anchor.key);
    if (from < 0 || target < 0) return;
    final insertion = target + (after ? 1 : 0) - (from < target ? 1 : 0);
    if (insertion == from) return;
    order.insert(insertion, order.removeAt(from));
    await store.saveBoardOrder(_boardDayKey(date), order);
  });

  Future<void> toggleOccurrence(TaskOccurrence occurrence) {
    final completedOn = dateOnly(_now());
    return _commit(() async {
      final task = _tasks
          .where((value) => value.id == occurrence.task.id)
          .firstOrNull;
      if (task == null) throw StateError('Задача не найдена');
      if (!task.repeats) {
        await store.saveTask(
          task.copyWith(completed: !task.completed, completedOn: completedOn),
        );
      } else {
        final original = occurrence.originalDate;
        if (original == null || !isRecurrenceDate(task, original)) {
          throw StateError('Повторение изменено');
        }
        final current =
            _overrides[occurrence.key] ??
            OccurrenceOverride(taskId: task.id, originalDate: original);
        await store.saveOverride(
          current.copyWith(
            completed: !(current.completed ?? false),
            completedOn: completedOn,
          ),
        );
      }
    });
  }

  Future<void> deleteOccurrence(TaskOccurrence occurrence) => _commit(() async {
    final task = _tasks
        .where((value) => value.id == occurrence.task.id)
        .firstOrNull;
    final original = occurrence.originalDate;
    if (task == null || original == null || !isRecurrenceDate(task, original)) {
      throw StateError('Повторение изменено');
    }
    final key = '${task.id}@${dateKey(original)}';
    final current =
        _overrides[key] ??
        OccurrenceOverride(taskId: task.id, originalDate: original);
    if (!current.cancelled) {
      await store.saveOverride(current.copyWith(cancelled: true));
    }
  });

  Future<void> moveOccurrence(
    TaskOccurrence occurrence,
    DateTime? date, {
    bool assignDay = false,
  }) => _commit(() async {
    if (date != null && !isSupportedDate(date)) {
      throw ArgumentError('Дата должна быть между 1 и 9999 годом');
    }
    final task = _tasks
        .where((value) => value.id == occurrence.task.id)
        .firstOrNull;
    if (task == null) throw StateError('Задача не найдена');
    if (!task.repeats) {
      final targetSchedule = date == null
          ? TaskSchedule.unscheduled
          : assignDay || task.schedule != TaskSchedule.week
          ? TaskSchedule.day
          : TaskSchedule.week;
      await _saveTask(
        task.copyWith(
          schedule: targetSchedule,
          plannedDate: date == null
              ? null
              : targetSchedule == TaskSchedule.week
              ? weekStart(date)
              : date,
          clearDate: date == null,
          clearTime: date == null,
          reminderAt: date != null && targetSchedule == TaskSchedule.day
              ? moveTaskReminder(
                  task.reminderAt,
                  from: task.plannedDate,
                  to: date,
                )
              : null,
          clearReminder: targetSchedule != TaskSchedule.day,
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
      if (current.cancelled) throw StateError('Повторение удалено');
      await store.saveOverride(
        current.copyWith(movedDate: dateOnly(date), hasMoved: true),
      );
    }
  });

  Future<void> saveNote(PlanivroNote note) => _commit(() async {
    await store.saveNote(validateNoteDocument(note));
  });

  Future<void> deleteNote(String id) {
    TaskDraft? before;
    TaskDraft? cleared;
    return _commit(
      () async {
        final note = _notes.where((value) => value.id == id).firstOrNull;
        if (note == null) throw StateError('Заметка не найдена');
        before = _taskDraft;
        cleared = before?.noteId == id
            ? before!.copyWith(clearNote: true)
            : null;
        await store.deleteNote(note);
        if (cleared != null) await store.saveDraft(cleared!);
      },
      onCommitted: () {
        if (cleared != null && identical(_taskDraft, before)) {
          _taskDraft = cleared;
        }
      },
    );
  }

  Future<void> close() =>
      _closeFuture ??= _writeTail.then((_) => store.close());

  @override
  void dispose() {
    _disposed = true;
    unawaited(close());
    super.dispose();
  }
}
