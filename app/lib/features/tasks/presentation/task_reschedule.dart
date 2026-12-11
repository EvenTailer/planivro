import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/workspace/workspace_controller.dart';
import '../../../shared/ui/empty_state.dart';
import '../domain/calendar_bounds.dart';

Future<void> showTaskReschedule(
  BuildContext context,
  WorkspaceController workspace,
  TaskOccurrence occurrence, {
  bool assignDay = false,
}) async {
  final date = await showDatePicker(
    context: context,
    helpText: occurrence.originalDate != null
        ? 'Куда перенести этот повтор?'
        : 'Куда перенести задачу?',
    confirmText: 'Перенести',
    initialDate: clampToSupportedDate(occurrence.date ?? DateTime.now()),
    firstDate: firstSupportedDate,
    lastDate: lastSupportedDate,
  );
  if (date == null || !context.mounted) return;
  try {
    final weekly = !assignDay && occurrence.task.schedule == TaskSchedule.week;
    final destination = weekly ? weekStart(date) : date;
    if (!assignDay && DateUtils.isSameDay(destination, occurrence.date)) return;
    await workspace.moveOccurrence(occurrence, date, assignDay: assignDay);
    if (!context.mounted) return;
    final label = DateFormat('d MMMM', 'ru').format(destination);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          weekly ? 'Перенесено на неделю с $label' : 'Перенесено на $label',
        ),
      ),
    );
  } catch (error) {
    if (context.mounted) showFailure(context, error);
  }
}
