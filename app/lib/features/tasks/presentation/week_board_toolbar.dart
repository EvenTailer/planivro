import 'package:material_ui/material_ui.dart';

class WeekBoardToolbar extends StatelessWidget {
  const WeekBoardToolbar({
    super.key,
    this.leading,
    required this.overview,
    required this.canScroll,
    required this.onToggle,
    required this.onToday,
    required this.onWeekend,
    required this.onPrevious,
    required this.onNext,
  });

  final Widget? leading;
  final bool overview;
  final bool canScroll;
  final VoidCallback onToggle;
  final VoidCallback? onToday;
  final VoidCallback onWeekend;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: LayoutBuilder(
      builder: (context, bounds) {
        final textFits = MediaQuery.textScalerOf(context).scale(14) <= 18;
        final navigation = canScroll && !overview;
        return SizedBox(
          height: 48,
          child: Row(
            children: [
              if (bounds.maxWidth < 600 && textFits) ?leading,
              const Spacer(),
              if (navigation && bounds.maxWidth >= 360 && onToday != null)
                IconButton(
                  tooltip: 'К сегодняшнему дню',
                  onPressed: onToday,
                  icon: const Icon(Icons.my_location_rounded, size: 18),
                ),
              if (navigation && bounds.maxWidth >= 440 && textFits)
                TextButton(
                  onPressed: onWeekend,
                  child: const Text('К выходным'),
                ),
              if (navigation)
                IconButton(
                  tooltip: 'Прокрутить доску влево',
                  onPressed: onPrevious,
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
              if (navigation)
                IconButton(
                  tooltip: 'Прокрутить доску вправо',
                  onPressed: onNext,
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                key: const ValueKey('week-zoom'),
                style: IconButton.styleFrom(
                  fixedSize: const Size.square(48),
                  shape: const CircleBorder(),
                ),
                isSelected: overview,
                tooltip: overview
                    ? 'Вернуть обычный масштаб'
                    : 'Уместить всю неделю',
                onPressed: onToggle,
                icon: const Icon(Icons.close_fullscreen_rounded, size: 20),
                selectedIcon: const Icon(Icons.open_in_full_rounded, size: 20),
              ),
            ],
          ),
        );
      },
    ),
  );
}
