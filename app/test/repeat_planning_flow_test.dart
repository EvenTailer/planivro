import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/features/tasks/domain/task_draft.dart';
import 'package:planivro/features/tasks/domain/task_models.dart';
import 'package:planivro/features/tasks/presentation/task_schedule_fields.dart';

void main() {
  testWidgets(
    'repeats are discoverable from unscheduled tasks and return real monthly, weekly and yearly rules',
    (tester) async {
      var draft = const TaskDraft(title: 'Повторяемый план');
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: const [GlobalMaterialLocalizations.delegate],
          home: Scaffold(
            body: StatefulBuilder(
              builder: (_, update) => TaskScheduleFields(
                draft: draft,
                onChanged: (value) => update(() => draft = value),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.widgetWithText(OutlinedButton, 'Повтор'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Ежемесячно'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Применить'));
      await tester.pumpAndSettle();
      expect(draft.schedule, TaskSchedule.day);
      expect(draft.recurrence.frequency, RepeatFrequency.monthly);
      expect(draft.recurrence.until, isNull);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Каждый месяц'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Еженедельно'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Будни'));
      await tester.tap(find.text('Будни'));
      await tester.tap(find.text('Применить'));
      await tester.pumpAndSettle();
      expect(draft.recurrence.weekdays, {1, 2, 3, 4, 5});
      await tester.tap(find.widgetWithText(OutlinedButton, 'Каждую неделю'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Ежегодно'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Применить'));
      await tester.pumpAndSettle();
      expect(draft.recurrence.frequency, RepeatFrequency.yearly);
      expect(draft.recurrence.weekdays, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
}
