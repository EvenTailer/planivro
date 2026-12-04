import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/features/tasks/domain/recurrence.dart';
import 'package:planivro/features/tasks/domain/task_models.dart';

void main() {
  test('week scope is one item normalized across New Year', () {
    final monday = weekStart(DateTime(2027, 1, 1));
    expect(dateKey(monday), '2026-12-28');
    final task = PlanivroTask(
      title: 'На всю неделю',
      schedule: TaskSchedule.week,
      plannedDate: monday,
    );
    final values = expandOccurrences(
      [task],
      {},
      DateTime(2026, 12, 28),
      DateTime(2027, 1, 3),
    );
    expect(values, hasLength(1));
    expect(values.single.isWeekTask, isTrue);
  });

  test('weekly selected days and recurrence end are inclusive', () {
    final task = PlanivroTask(
      title: 'Повторять',
      schedule: TaskSchedule.day,
      plannedDate: DateTime(2026, 12, 28),
      recurrence: RecurrenceRule(
        frequency: RepeatFrequency.weekly,
        weekdays: {1, 5},
        until: DateTime(2027, 1, 1),
      ),
    );
    final values = expandOccurrences(
      [task],
      {},
      DateTime(2026, 12, 27),
      DateTime(2027, 1, 8),
    );
    expect(values.map((value) => dateKey(value.date!)), [
      '2026-12-28',
      '2027-01-01',
    ]);
  });

  test('moving an occurrence preserves identity and completion without duplicating it', () {
    final task = PlanivroTask(
      id: 'daily',
      title: 'Daily',
      schedule: TaskSchedule.day,
      plannedDate: DateTime(2026, 12, 1),
      recurrence: RecurrenceRule(
        frequency: RepeatFrequency.daily,
        until: DateTime(2026, 12, 5),
      ),
    );
    final exception = OccurrenceOverride(
      taskId: task.id,
      originalDate: DateTime(2026, 12, 1),
      movedDate: DateTime(2026, 12, 10),
      hasMoved: true,
      completed: true,
    );
    final overrides = {exception.key: exception};
    final originalWindow = expandOccurrences(
      [task],
      overrides,
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 5),
    );
    expect(originalWindow, hasLength(4));
    final movedWindow = expandOccurrences(
      [task],
      overrides,
      DateTime(2026, 12, 10),
      DateTime(2026, 12, 10),
    );
    expect(movedWindow, hasLength(1));
    expect(movedWindow.single.key, 'daily@2026-12-01');
    expect(movedWindow.single.completed, isTrue);
  });

  test('recurrence expansion cannot allocate an unbounded calendar', () {
    expect(
      () => expandOccurrences([], {}, DateTime(2026), DateTime(2030)),
      throwsArgumentError,
    );
    expect(dateKey(addCalendarDays(DateTime(2026, 12, 31), 1)), '2027-01-01');
  });
}
