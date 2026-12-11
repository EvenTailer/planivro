import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/features/lists/domain/task_list.dart';
import 'package:planivro/features/statistics/domain/task_summary.dart';
import 'package:planivro/features/tasks/domain/task_models.dart';

void main() {
  test('weeks and months use half-open calendar boundaries', () {
    final week = SummaryPeriod(SummaryKind.week, DateTime(2027, 1, 1, 22));
    expect(week.start, DateTime(2026, 12, 28));
    expect(week.endExclusive, DateTime(2027, 1, 4));
    expect(week.contains(DateTime(2026, 12, 27, 23, 59)), isFalse);
    expect(week.contains(DateTime(2026, 12, 28)), isTrue);
    expect(week.contains(DateTime(2027, 1, 3, 23, 59)), isTrue);
    expect(week.contains(week.endExclusive), isFalse);
    expect(week.shift(1).start, DateTime(2027, 1, 4));

    final leapMonth = SummaryPeriod(SummaryKind.month, DateTime(2024, 2, 29));
    expect(leapMonth.start, DateTime(2024, 2, 1));
    expect(leapMonth.endExclusive, DateTime(2024, 3, 1));
    expect(leapMonth.contains(DateTime(2024, 2, 29, 23, 59)), isTrue);
    expect(leapMonth.contains(DateTime(2024, 3)), isFalse);

    final january = SummaryPeriod(SummaryKind.month, DateTime(2027));
    expect(january.shift(-1).start, DateTime(2026, 12));
    expect(january.shift(-1).endExclusive, january.start);
  });

  test('week counts actual completion days rather than planned dates', () {
    final summary = summarizeTasks(
      SummaryPeriod(SummaryKind.week, DateTime(2027)),
      tasks: [
        PlanivroTask(
          title: 'Finished after the original deadline',
          schedule: TaskSchedule.day,
          plannedDate: DateTime(2026, 12, 25),
          completed: true,
          completedOn: DateTime(2026, 12, 28),
        ),
        PlanivroTask(
          title: 'Completed with no plan',
          completed: true,
          completedOn: DateTime(2026, 12, 28),
        ),
        PlanivroTask(
          title: 'Finished ahead of the plan',
          schedule: TaskSchedule.day,
          plannedDate: DateTime(2027, 1, 4),
          completed: true,
          completedOn: DateTime(2027, 1, 3),
        ),
        PlanivroTask(
          title: 'Following Monday',
          schedule: TaskSchedule.day,
          plannedDate: DateTime(2027),
          completed: true,
          completedOn: DateTime(2027, 1, 4),
        ),
        PlanivroTask(
          title: 'Open plan',
          schedule: TaskSchedule.week,
          plannedDate: DateTime(2026, 12, 28),
        ),
        PlanivroTask(title: 'Open with no date'),
      ],
      overrides: const {},
      lists: const [],
    );

    expect(summary.completedCount, 3);
    expect(summary.openTasks, hasLength(1));
    expect(summary.buckets.map((bucket) => bucket.count), [
      2,
      0,
      0,
      0,
      0,
      0,
      1,
    ]);
    expect(summary.buckets.first.start, DateTime(2026, 12, 28));
    expect(summary.buckets.last.endExclusive, DateTime(2027, 1, 4));
    expect(summary.hasUndatedCompletions, isFalse);
  });

  test(
    'moved occurrences count once by actual day, cancellations do not count',
    () {
      final list = TaskList(id: 'habits', name: 'Здоровье');
      final task = PlanivroTask(
        id: 'daily',
        title: 'Daily walk',
        listId: list.id,
        schedule: TaskSchedule.day,
        plannedDate: DateTime(2026, 12, 28),
        recurrence: RecurrenceRule(
          frequency: RepeatFrequency.daily,
          until: DateTime(2027, 1, 3),
        ),
      );
      final overrides = [
        OccurrenceOverride(
          taskId: task.id,
          originalDate: DateTime(2026, 12, 30),
          hasMoved: true,
          movedDate: DateTime(2027, 1, 4),
          completed: true,
          completedOn: DateTime(2027, 1, 2),
        ),
        OccurrenceOverride(
          taskId: task.id,
          originalDate: DateTime(2027),
          completed: true,
          completedOn: DateTime(2027),
        ),
        OccurrenceOverride(
          taskId: task.id,
          originalDate: DateTime(2027, 1, 2),
          completed: true,
          completedOn: DateTime(2027, 1, 2),
          cancelled: true,
        ),
        OccurrenceOverride(
          taskId: task.id,
          originalDate: DateTime(2027, 1, 3),
          hasMoved: true,
          movedDate: DateTime(2027, 2),
        ),
      ];
      final summary = summarizeTasks(
        SummaryPeriod(SummaryKind.month, DateTime(2027)),
        tasks: [task],
        overrides: {
          for (final occurrence in overrides) occurrence.key: occurrence,
        },
        lists: [list],
      );

      expect(summary.completedCount, 2);
      expect(summary.openTasks, isEmpty);
      expect(summary.byList.single.name, 'Здоровье');
      expect(summary.byList.single.count, 2);
      expect(summary.buckets.first.count, 2);
      expect(summary.buckets.first.start, DateTime(2027));
      expect(summary.buckets.first.endExclusive, DateTime(2027, 1, 4));
      expect(
        summary.buckets.skip(1).every((bucket) => bucket.count == 0),
        isTrue,
      );
    },
  );

  test(
    'month snapshots clip chart weeks and attribute week plans to Monday',
    () {
      final list = TaskList(id: 'work', name: 'Работа');
      final summary = summarizeTasks(
        SummaryPeriod(SummaryKind.month, DateTime(2027, 1, 31)),
        tasks: [
          PlanivroTask(
            title: 'Closed on last day of previous month',
            listId: list.id,
            completed: true,
            completedOn: DateTime(2026, 12, 31),
          ),
          PlanivroTask(
            title: 'Closed on last day of current month',
            listId: list.id,
            completed: true,
            completedOn: DateTime(2027, 1, 31),
          ),
          PlanivroTask(
            title: 'Partly overlaps current month',
            schedule: TaskSchedule.week,
            plannedDate: DateTime(2026, 12, 28),
          ),
          PlanivroTask(
            title: 'Current week plan',
            schedule: TaskSchedule.week,
            plannedDate: DateTime(2027, 1, 4),
          ),
        ],
        overrides: const {},
        lists: [list],
      );

      expect(summary.openTasks, hasLength(1));
      expect(summary.completedCount, 1);
      expect(summary.previousCompletedCount, 1);
      expect(summary.buckets.map((bucket) => bucket.count), [0, 0, 0, 0, 1]);
      expect(summary.buckets.last.start, DateTime(2027, 1, 25));
      expect(summary.buckets.last.endExclusive, DateTime(2027, 2));
    },
  );

  test('undated legacy completion does not contribute a guessed date', () {
    final summary = summarizeTasks(
      SummaryPeriod(SummaryKind.month, DateTime(2027)),
      tasks: [
        PlanivroTask(
          title: 'Legacy completed task',
          completed: true,
          schedule: TaskSchedule.day,
          plannedDate: DateTime(2026, 12, 30),
          updatedAt: DateTime(2027, 1, 3),
        ),
      ],
      overrides: const {},
      lists: const [],
    );

    expect(summary.hasUndatedCompletions, isTrue);
    expect(summary.completedCount, 0);
    expect(summary.previousCompletedCount, isNull);
    expect(summary.openTasks, isEmpty);
    expect(summary.buckets.every((bucket) => bucket.count == 0), isTrue);
  });

  test('legacy undated completions do not hide a known monthly comparison', () {
    final summary = summarizeTasks(
      SummaryPeriod(SummaryKind.month, DateTime(2027)),
      tasks: [
        PlanivroTask(title: 'Unknown day', completed: true),
        PlanivroTask(
          title: 'Dated previous completion',
          completed: true,
          completedOn: DateTime(2026, 12),
        ),
      ],
      overrides: const {},
      lists: const [],
    );

    expect(summary.hasUndatedCompletions, isTrue);
    expect(summary.previousCompletedCount, 1);
  });
}
