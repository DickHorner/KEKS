import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keks/main.dart';

void main() {
  testWidgets('Adds and checks off an item', (tester) async {
    await tester.pumpWidget(const KeksApp());
    await tester.enterText(find.byType(TextField), 'Milk');
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    expect(find.text('Milk'), findsOneWidget);
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    expect(tester.widget<CheckboxListTile>(
      find.byType(CheckboxListTile),
    ).value, isTrue);
  });

  testWidgets('Ignores blank items', (tester) async {
    await tester.pumpWidget(const KeksApp());
    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    expect(find.byType(CheckboxListTile), findsNothing);
  });
}
