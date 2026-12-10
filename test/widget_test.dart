import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notenest/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> addNote(WidgetTester tester, String title, String body) async {
    await tester.tap(find.byTooltip('New note'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('noteTitle')), title);
    await tester.enterText(find.byKey(const Key('noteBody')), body);
    await tester.pageBack();
    await tester.pumpAndSettle();
  }

  testWidgets('create, search and delete notes', (tester) async {
    await tester.pumpWidget(const NoteNestApp(skipSplash: true));
    await tester.pumpAndSettle();
    expect(find.text('Your nest is empty'), findsOneWidget);

    await addNote(tester, 'Groceries', 'eggs and bread');
    await addNote(tester, 'Ideas', 'a flutter app');
    expect(find.text('Groceries'), findsOneWidget);
    expect((await Store.notes()).length, 2);

    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'bread');
    await tester.pumpAndSettle();
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('a flutter app'), findsNothing);

    await tester.tap(find.text('Groceries'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete note'));
    await tester.pumpAndSettle();
    expect((await Store.notes()).length, 1);
  });
}
