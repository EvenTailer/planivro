import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_theme.dart';
import 'package:planivro/features/tasks/domain/task_models.dart';
import 'package:planivro/features/tasks/presentation/task_priority_ui.dart';
import 'package:planivro/shared/ui/appearance_catalog.dart';

void main() {
  testWidgets('priority labels remain readable in narrow cards at 200% text', (
    tester,
  ) async {
    for (final appearance in appearances) {
      for (final dark in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: planivroTheme(dark: dark, appearanceId: appearance.id),
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: const Scaffold(
                body: SizedBox(
                  width: 280,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PriorityBadge(TaskPriority.high),
                      PriorityBadge(TaskPriority.medium),
                      PriorityBadge(TaskPriority.low),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final label in [
          'Высокий приоритет',
          'Средний приоритет',
          'Низкий приоритет',
        ]) {
          final text = tester.widget<Text>(find.text(label));
          expect(text.style!.fontSize, greaterThanOrEqualTo(14));
          expect(text.overflow, isNot(TextOverflow.ellipsis));
          expect(
            tester.getSize(find.text(label)).width,
            lessThanOrEqualTo(232),
          );
        }
        expect(
          tester.takeException(),
          isNull,
          reason: '${appearance.id}/$dark',
        );
      }
    }
  });
}
