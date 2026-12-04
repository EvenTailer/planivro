import 'package:material_ui/material_ui.dart';

import '../../../core/database/workspace_controller.dart';
import '../../../shared/ui/planivro_colors.dart';

class QuickTaskOptions extends StatelessWidget {
  const QuickTaskOptions({
    super.key,
    required this.draft,
    required this.listLabel,
    required this.dateLabel,
    required this.saving,
    required this.onList,
    required this.onDate,
    required this.onTime,
    required this.onRepeat,
    required this.onRemoveTime,
  });
  final TaskDraft draft;
  final String listLabel;
  final String dateLabel;
  final bool saving;
  final VoidCallback onList, onDate, onTime, onRepeat, onRemoveTime;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        children: [
          Expanded(
            child: _choice(
              Icons.list_alt_outlined,
              listLabel,
              'Выбрать список задачи',
              saving ? null : onList,
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _choice(
              Icons.calendar_today_outlined,
              dateLabel,
              'Выбрать дату задачи',
              saving ? null : onDate,
            ),
          ),
        ],
      ),
      Wrap(
        spacing: 4,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          TextButton.icon(
            onPressed: saving || draft.schedule != TaskSchedule.day
                ? null
                : onTime,
            icon: const Icon(Icons.schedule, size: 17),
            label: Text(draft.scheduledTime ?? 'Время'),
          ),
          if (draft.scheduledTime != null)
            IconButton(
              tooltip: 'Убрать время задачи',
              onPressed: saving ? null : onRemoveTime,
              icon: const Icon(Icons.close, size: 16),
            ),
          TextButton.icon(
            onPressed: saving || draft.schedule != TaskSchedule.day
                ? null
                : onRepeat,
            icon: const Icon(Icons.repeat, size: 17),
            label: Text(switch (draft.recurrence.frequency) {
              RepeatFrequency.none => 'Повтор',
              RepeatFrequency.daily => 'Каждый день',
              RepeatFrequency.weekly => 'По дням недели',
            }),
          ),
          const Tooltip(
            message: 'Системные уведомления ещё не подключены',
            child: TextButton(
              onPressed: null,
              child: Text('Напоминания · позже'),
            ),
          ),
        ],
      ),
      if (draft.schedule != TaskSchedule.day)
        const Padding(
          padding: EdgeInsets.only(left: 8, bottom: 4),
          child: Text(
            'Для времени и повторов сначала выберите день',
            style: TextStyle(fontSize: 12, color: PlanivroColors.muted),
          ),
        ),
    ],
  );

  Widget _choice(
    IconData icon,
    String label,
    String tooltip,
    VoidCallback? onPressed,
  ) => Tooltip(
    message: tooltip,
    child: TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      ),
      child: Row(
        children: [
          Icon(icon, size: 17),
          const SizedBox(width: 6),
          Expanded(
            child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    ),
  );
}
