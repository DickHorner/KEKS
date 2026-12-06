import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keks/main.dart';
import 'package:keks/shopping_list_store.dart';

class TestStore implements ShoppingListStore {
  final lists = <ShoppingList>[(uuid: 'default', title: 'Shopping list')];
  final itemsByList = <String, List<ShoppingItem>>{'default': []};
  List<ShoppingItem> get items => itemsByList['default']!;
  bool failWrites = false;
  String? failLoadFor;

  @override
  Future<List<ShoppingList>> loadLists() async => List.of(lists);

  @override
  Future<ShoppingList> createList(String title) async {
    if (failWrites) throw StateError('Write failed');
    final list = (uuid: 'list-${lists.length}', title: title.trim());
    lists.add(list);
    itemsByList[list.uuid] = [];
    return list;
  }

  @override
  Future<List<ShoppingItem>> loadItems(String listId) async {
    if (listId == failLoadFor) throw StateError('Load failed');
    return List.of(itemsByList[listId]!);
  }

  @override
  Future<ShoppingItem> addItem(String listId, String name) async {
    if (failWrites) throw StateError('Write failed');
    final items = itemsByList[listId]!;
    name = name.trim();
    final index = items.indexWhere((entry) => entry.name == name);
    final item = (
      name: name,
      status: ShoppingItemStatus.visible,
      quantity: index == -1 ? 1 : items[index].quantity,
      unit: index == -1 ? '' : items[index].unit,
    );
    if (index == -1) {
      items.add(item);
    } else {
      items[index] = item;
    }
    return item;
  }

  @override
  Future<void> setStatus(
    String listId,
    String name,
    ShoppingItemStatus status,
  ) async {
    if (failWrites) throw StateError('Write failed');
    final items = itemsByList[listId]!;
    final index = items.indexWhere((entry) => entry.name == name);
    final item = items[index];
    items[index] = (
      name: name, status: status, quantity: item.quantity, unit: item.unit,
    );
  }

  @override
  Future<void> setQuantity(
    String listId,
    String name,
    int quantity,
    String unit,
  ) async {
    if (failWrites) throw StateError('Write failed');
    final items = itemsByList[listId]!;
    final index = items.indexWhere((entry) => entry.name == name);
    items[index] = (
      name: name, status: items[index].status, quantity: quantity, unit: unit.trim(),
    );
  }

  @override
  Future<void> clearConfirmed(String listId) async {
    if (failWrites) throw StateError('Write failed');
    final items = itemsByList[listId]!;
    for (var index = 0; index < items.length; index++) {
      final item = items[index];
      if (item.status == ShoppingItemStatus.confirmed) {
        items[index] = (
          name: item.name,
          status: ShoppingItemStatus.hidden,
          quantity: item.quantity,
          unit: item.unit,
        );
      }
    }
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
    store.items.add((name: 'Bread', status: ShoppingItemStatus.confirmed, quantity: 1, unit: ''));
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    expect(find.text('Bread'), findsOneWidget);
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isTrue,
    );
  });

  testWidgets('Adding an existing name reactivates it without duplication', (tester) async {
    store.items.add((name: 'Milk', status: ShoppingItemStatus.confirmed, quantity: 1, unit: ''));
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

  testWidgets('Creates and switches between independent lists', (tester) async {
    store.items.add((name: 'Milk', status: ShoppingItemStatus.confirmed, quantity: 1, unit: ''));
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    expect(find.text('Milk'), findsOneWidget);

    await tester.tap(find.byTooltip('New list'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a list name.'), findsOneWidget);
    expect(store.lists, hasLength(1));

    await tester.enterText(find.byType(TextFormField), 'Hardware');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('Hardware'), findsOneWidget);
    expect(find.text('Milk'), findsNothing);

    await tester.enterText(find.byType(TextField), 'Screws');
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    expect(find.text('Screws'), findsOneWidget);

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shopping list').last);
    await tester.pumpAndSettle();
    expect(find.text('Screws'), findsNothing);
    expect(find.text('Milk'), findsOneWidget);
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isTrue,
    );
    expect(store.itemsByList[store.lists.last.uuid]!.single.name, 'Screws');
  });

  testWidgets('Failed list switch keeps current items and write target', (tester) async {
    final other = await store.createList('Hardware');
    store.failLoadFor = other.uuid;
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hardware').last);
    await tester.pumpAndSettle();

    expect(find.text('Could not open shopping list. Try again.'), findsOneWidget);
    expect(
      tester.widget<DropdownButton<String>>(find.byType(DropdownButton<String>)).value,
      'default',
    );
    await tester.enterText(find.byType(TextField), 'Milk');
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    expect(store.items.single.name, 'Milk');
    expect(store.itemsByList[other.uuid], isEmpty);
  });

  testWidgets('Clears completed items and restores a history suggestion', (tester) async {
    store.items.addAll([
      (name: 'Milk', status: ShoppingItemStatus.confirmed, quantity: 1, unit: ''),
      (name: 'Bread', status: ShoppingItemStatus.visible, quantity: 1, unit: ''),
    ]);
    final other = await store.createList('Hardware');
    store.itemsByList[other.uuid]!.add(
      (name: 'Mineral water', status: ShoppingItemStatus.hidden, quantity: 1, unit: ''),
    );
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Clear completed items'));
    await tester.pumpAndSettle();
    expect(find.text('Milk'), findsNothing);
    expect(find.text('Bread'), findsOneWidget);
    expect(store.items.first.status, ShoppingItemStatus.hidden);

    await tester.enterText(find.byType(TextField), 'mi');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ActionChip, 'Milk'), findsOneWidget);
    expect(find.text('Mineral water'), findsNothing);
    await tester.tap(find.widgetWithText(ActionChip, 'Milk'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(CheckboxListTile, 'Milk'), findsOneWidget);
    expect(find.byType(ActionChip), findsNothing);
    expect(store.items.first.status, ShoppingItemStatus.visible);
    expect(store.items, hasLength(2));
  });

  testWidgets('Failed cleanup retains checked items', (tester) async {
    store.items.add((name: 'Milk', status: ShoppingItemStatus.confirmed, quantity: 1, unit: ''));
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    store.failWrites = true;
    await tester.tap(find.byTooltip('Clear completed items'));
    await tester.pumpAndSettle();

    expect(find.text('Could not clear completed items. Try again.'), findsOneWidget);
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isTrue,
    );
    expect(store.items.single.status, ShoppingItemStatus.confirmed);
  });

  testWidgets('Edits amount without changing item identity or checked state', (tester) async {
    store.items.add((
      name: 'Rice', status: ShoppingItemStatus.confirmed, quantity: 1, unit: '',
    ));
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit quantity for Rice'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '0');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a positive whole number.'), findsOneWidget);
    expect(store.items.single.quantity, 1);
    await tester.enterText(fields.at(0), '500');
    await tester.enterText(fields.at(1), ' g ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('500 g'), findsOneWidget);
    expect(store.items.single, (
      name: 'Rice', status: ShoppingItemStatus.confirmed, quantity: 500, unit: 'g',
    ));
    expect(tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value, isTrue);
    await tester.tap(find.byTooltip('Clear completed items'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ri');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ActionChip, 'Rice'));
    await tester.pumpAndSettle();
    expect(find.text('500 g'), findsOneWidget);
    expect(store.items.single.status, ShoppingItemStatus.visible);
  });

  testWidgets('Failed quantity write retains previous amount', (tester) async {
    store.items.add((
      name: 'Milk', status: ShoppingItemStatus.visible, quantity: 2, unit: 'l',
    ));
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit quantity for Milk'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), '3');
    store.failWrites = true;
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Could not save quantity. Try again.'), findsOneWidget);
    expect(find.text('2 l'), findsOneWidget);
    expect(store.items.single.quantity, 2);
  });
}
