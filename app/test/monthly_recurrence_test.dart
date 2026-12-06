import 'package:flutter_test/flutter_test.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/features/tasks/domain/recurrence.dart';

void main() {
  test(
    'monthly repeats clamp short months without shifting the next month',
    () {
      final task = PlanivroTask(
        title: 'Оплата',
        schedule: TaskSchedule.day,
        plannedDate: DateTime(2024, 1, 31),
        recurrence: const RecurrenceRule(frequency: RepeatFrequency.monthly),
      );
      expect(isRecurrenceDate(task, DateTime(2024, 2, 29)), isTrue);
      expect(isRecurrenceDate(task, DateTime(2024, 2, 28)), isFalse);
      expect(isRecurrenceDate(task, DateTime(2024, 3, 31)), isTrue);
      expect(isRecurrenceDate(task, DateTime(2024, 3, 29)), isFalse);
      expect(isRecurrenceDate(task, DateTime(2025, 2, 28)), isTrue);
      expect(isRecurrenceDate(task, DateTime(2023, 12, 31)), isFalse);
    },
  );

  test('yearly leap-day repeats preserve month and respect inclusive end', () {
    final task = PlanivroTask(
      title: 'Годовщина',
      schedule: TaskSchedule.day,
      plannedDate: DateTime(2024, 2, 29),
      recurrence: RecurrenceRule(
        frequency: RepeatFrequency.yearly,
        until: DateTime(2028, 2, 29),
      ),
    );
    expect(isRecurrenceDate(task, DateTime(2025, 2, 28)), isTrue);
    expect(isRecurrenceDate(task, DateTime(2025, 3, 28)), isFalse);
    expect(isRecurrenceDate(task, DateTime(2028, 2, 29)), isTrue);
    expect(isRecurrenceDate(task, DateTime(2029, 2, 28)), isFalse);
  });

  test(
    'monthly JSON and occurrence completion survive database reload',
    () async {
      final db = PlanivroDatabase.memory();
      final workspace = await WorkspaceFactory.withDatabase(db);
      addTearDown(workspace.close);
      await workspace.saveTask(
        PlanivroTask(
          title: 'Отчёт',
          schedule: TaskSchedule.day,
          plannedDate: DateTime(2026, 1, 31),
          recurrence: const RecurrenceRule(frequency: RepeatFrequency.monthly),
        ),
      );
      final february = workspace
          .occurrences(DateTime(2026, 2, 1), DateTime(2026, 2, 28))
          .single;
      await workspace.toggleOccurrence(february);
      await workspace.refresh();
      final restored = workspace.tasks.single;
      expect(restored.recurrence.frequency, RepeatFrequency.monthly);
      expect(
        workspace
            .occurrences(DateTime(2026, 2, 1), DateTime(2026, 2, 28))
            .single
            .completed,
        isTrue,
      );
      expect(
        workspace
            .occurrences(DateTime(2026, 3, 1), DateTime(2026, 3, 31))
            .single
            .completed,
        isFalse,
      );
      expect(
        RecurrenceRule.fromJson(restored.recurrence.toJson()).frequency,
        RepeatFrequency.monthly,
      );
    },
  );
}
