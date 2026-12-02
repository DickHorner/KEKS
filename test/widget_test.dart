import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keks/main.dart';
import 'package:keks/shopping_list_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late ShoppingListStore store;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    store = ShoppingListStore(databaseFactoryFfiNoIsolate, inMemoryDatabasePath);
    await store.loadItems();
  });

  tearDown(() => store.close());

  testWidgets('Adds and checks off an item', (tester) async {
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Milk');
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    expect(find.text('Milk'), findsOneWidget);
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(
      find.byType(CheckboxListTile),
    ).value, isTrue);
  });

  testWidgets('Ignores blank items', (tester) async {
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    expect(find.byType(CheckboxListTile), findsNothing);
  });
  testWidgets('Loads saved items with their checked state', (tester) async {
    final item = await tester.runAsync(() => store.addItem('Bread'));
    await tester.runAsync(() => store.setChecked(item!.id, true));
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();

    expect(find.text('Bread'), findsOneWidget);
    expect(tester.widget<CheckboxListTile>(
      find.byType(CheckboxListTile),
    ).value, isTrue);
  });

  testWidgets('Keeps input when a write fails', (tester) async {
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    await tester.runAsync(() => store.close());
    await tester.enterText(find.byType(TextField), 'Milk');
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    expect(find.text('Could not save item. Try again.'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'Milk');
    expect(find.byType(CheckboxListTile), findsNothing);
  });
}
