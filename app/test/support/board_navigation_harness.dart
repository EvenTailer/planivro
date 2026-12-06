import 'package:flutter_test/flutter_test.dart';

/// Browse from the current-day initial position to the beginning of the week.
Future<void> showBoardStart(WidgetTester tester) async {
  final previous = find.byTooltip('Прокрутить доску влево');
  for (var index = 0; index < 8 && previous.evaluate().isNotEmpty; index++) {
    await tester.tap(previous);
    await tester.pumpAndSettle();
  }
}
