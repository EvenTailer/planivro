import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Use the calendar's own accessible toggle when a distant date is easier to type.
Future<Finder> calendarDateInput(WidgetTester tester) async {
  final dialog = find.byType(DatePickerDialog);
  expect(dialog, findsOneWidget);
  expect(
    tester.widget<DatePickerDialog>(dialog).initialEntryMode,
    DatePickerEntryMode.calendar,
  );
  final label = MaterialLocalizations.of(tester.element(dialog))
      .inputDateModeButtonLabel;
  await tester.tap(find.byTooltip(label));
  await tester.pumpAndSettle();
  final input = find.descendant(
    of: dialog,
    matching: find.byType(TextFormField),
  );
  expect(input, findsOneWidget);
  return input;
}
