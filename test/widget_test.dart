import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keks/main.dart';
import 'package:keks/shopping_list_store.dart';

class TestStore implements ShoppingListStore {
  final items = <ShoppingItem>[];
  bool failWrites = false;

  @override
  Future<List<ShoppingItem>> loadItems() async => List.of(items);

  @override
  Future<ShoppingItem> addItem(String name) async {
    if (failWrites) throw StateError('Write failed');
    final item = (name: name.trim(), status: ShoppingItemStatus.visible);
    final index = items.indexWhere((entry) => entry.name == item.name);
    if (index == -1) {
      items.add(item);
    } else {
      items[index] = item;
    }
    return item;
  }

  @override
  Future<void> setStatus(String name, ShoppingItemStatus status) async {
    if (failWrites) throw StateError('Write failed');
    final index = items.indexWhere((entry) => entry.name == name);
    items[index] = (name: name, status: status);
  }
}

void main() {
  late TestStore store;

  setUp(() => store = TestStore());

  testWidgets('Adds and checks off an item', (tester) async {
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Milk');
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    expect(find.text('Milk'), findsOneWidget);
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isTrue,
    );
    expect(store.items.single.status, ShoppingItemStatus.confirmed);
  });

  testWidgets('Ignores blank items', (tester) async {
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    expect(find.byType(CheckboxListTile), findsNothing);
    expect(store.items, isEmpty);
  });

  testWidgets('Loads saved items with their checked state', (tester) async {
    store.items.add((name: 'Bread', status: ShoppingItemStatus.confirmed));
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    expect(find.text('Bread'), findsOneWidget);
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isTrue,
    );
  });

  testWidgets('Adding an existing name reactivates it without duplication', (tester) async {
    store.items.add((name: 'Milk', status: ShoppingItemStatus.confirmed));
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), ' Milk ');
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    expect(find.byType(CheckboxListTile), findsOneWidget);
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isFalse,
    );
  });

  testWidgets('Keeps input when a write fails', (tester) async {
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    store.failWrites = true;
    await tester.enterText(find.byType(TextField), 'Milk');
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    expect(find.text('Could not save item. Try again.'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Milk',
    );
    expect(find.byType(CheckboxListTile), findsNothing);
  });
}
