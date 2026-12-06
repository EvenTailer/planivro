import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_theme.dart';
import 'package:planivro/features/notes/presentation/note_formatting_toolbar.dart';

void main() {
  testWidgets('palette opens using the application material host', (
    tester,
  ) async {
    final controller = quill.QuillController.basic();
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    controller.document.insert(0, 'Проверка цвета');
    controller.updateSelection(
      const TextSelection(baseOffset: 0, extentOffset: 8),
      quill.ChangeSource.local,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: planivroTheme(),
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          quill.FlutterQuillLocalizations.delegate,
        ],
        home: Scaffold(
          body: NoteFormattingToolbar(
            controller: controller,
            editorFocus: focus,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(quill.QuillToolbarColorButton));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('note-color-palette')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('note-color-C43C46')));
    await tester.tap(find.text('Применить'));
    await tester.pumpAndSettle();
    expect(
      controller.getSelectionStyle().attributes['color']?.value,
      '#c43c46',
    );
    expect(
      controller.selection,
      const TextSelection(baseOffset: 0, extentOffset: 8),
    );
    await tester.tap(find.byType(quill.QuillToolbarColorButton));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('note-color-hex')),
      'ZZZZZZ',
    );
    await tester.tap(find.text('Применить'));
    await tester.pumpAndSettle();
    expect(find.text('Нужны 6 символов: 0–9 и A–F'), findsOneWidget);
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(
      controller.getSelectionStyle().attributes['color']?.value,
      '#c43c46',
    );
    await tester.tap(find.byType(quill.QuillToolbarColorButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Цвет по теме'));
    await tester.tap(find.text('Применить'));
    await tester.pumpAndSettle();
    expect(controller.getSelectionStyle().attributes['color'], isNull);
    expect(tester.takeException(), isNull);
  });
}
