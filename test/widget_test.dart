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
  Future<void> setStatus(
    String listId,
    String name,
    ShoppingItemStatus status,
  ) async {
    if (failWrites) throw StateError('Write failed');
    final items = itemsByList[listId]!;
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

  testWidgets('Creates and switches between independent lists', (tester) async {
    store.items.add((name: 'Milk', status: ShoppingItemStatus.confirmed));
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
}
