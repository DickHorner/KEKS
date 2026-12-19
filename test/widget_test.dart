import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keks/main.dart';
import 'package:keks/shared_list_access.dart';
import 'package:keks/shopping_catalog.dart';
import 'package:keks/shopping_list_store.dart';

class TestStore implements ShoppingListStore {
  final lists = <ShoppingList>[(uuid: 'default', title: 'Shopping list', profile: ShoppingCatalog.defaultProfile)];
  final itemsByList = <String, List<ShoppingItem>>{'default': []};
  final trashedIds = <String>{};
  int _nextList = 1;
  List<ShoppingItem> get items => itemsByList['default']!;
  bool failWrites = false;
  String? failLoadFor;
  final CatalogCorrections corrections = {};
  final placementsByList = <String, ItemPlacements>{};

  @override
  Future<CatalogCorrections> loadCatalogCorrections() async => {
    for (final entry in corrections.entries) entry.key: Map.of(entry.value),
  };

  @override
  Future<void> setCatalogCorrection(String productId, Map<String, String> decisions) async {
    if (failWrites) throw StateError('Write failed');
    if (decisions.isEmpty) {
      corrections.remove(productId);
    } else {
      corrections[productId] = Map.of(decisions);
    }
  }

  @override
  Future<ItemPlacements> loadItemPlacements(String listId) async =>
      Map.of(placementsByList[listId] ?? {});

  @override
  Future<void> setSharedItemPlacement(String listId, String name, ItemPlacement placement) async {
    if (failWrites) throw StateError('Write failed');
    final placements = placementsByList.putIfAbsent(listId, () => {});
    if (placement.conceptId == null && placement.areas.isEmpty) {
      placements.remove(name);
    } else {
      placements[name] = placement;
    }
  }

  String? selection;
  final trips = <({String listId, ShoppingTrip trip, List<TripEntry> entries})>[];

  @override
  Future<String?> selectedListId() async => selection;

  @override
  Future<List<ShoppingItem>> selectList(String listId) async {
    final items = await loadItems(listId);
    if (failWrites) throw StateError('Write failed');
    selection = listId;
    return items;
  }

  ActiveTrip _tripView(int id) {
    final trip = trips[id];
    return (
      trip: trip.trip,
      pending: itemsByList[trip.listId]!.where((item) =>
        item.status == ShoppingItemStatus.visible &&
        trip.entries.every((entry) => entry.item.name != item.name),
      ).toList(),
      canUndo: trip.entries.isNotEmpty,
    );
  }

  @override
  Future<ActiveTrip> startTrip(String listId) async {
    final active = trips.where((trip) =>
      trip.listId == listId && trip.trip.finishedAt == null).singleOrNull;
    final id = active?.trip.id ?? trips.length;
    if (active == null) {
      trips.add((listId: listId, trip: (id: id, startedAt: DateTime(2026, 12, 3), finishedAt: null), entries: []));
    }
    selection = listId;
    return _tripView(id);
  }

  @override
  Future<ActiveTrip> recordOutcome(int tripId, String name, ShoppingOutcome outcome) async {
    if (failWrites) throw StateError('Write failed');
    final trip = trips[tripId];
    final item = itemsByList[trip.listId]!.singleWhere((item) => item.name == name);
    if (outcome == ShoppingOutcome.bought) {
      await setStatus(trip.listId, name, ShoppingItemStatus.confirmed);
    }
    trip.entries.add((item: item, outcome: outcome));
    return _tripView(tripId);
  }

  @override
  Future<ActiveTrip> undoOutcome(int tripId) async {
    final trip = trips[tripId];
    final entry = trip.entries.last;
    if (entry.outcome == ShoppingOutcome.bought) {
      await setStatus(trip.listId, entry.item.name, ShoppingItemStatus.visible);
    }
    trip.entries.removeLast();
    return _tripView(tripId);
  }

  @override
  Future<void> finishTrip(int tripId) async {
    if (failWrites) throw StateError('Write failed');
    final trip = trips[tripId];
    trips[tripId] = (listId: trip.listId,
      trip: (id: tripId, startedAt: trip.trip.startedAt, finishedAt: DateTime(2026, 12, 3, 10)),
      entries: trip.entries,
    );
  }

  @override
  Future<List<ShoppingTrip>> tripHistory(String listId) async => [
    for (final trip in trips)
      if (trip.listId == listId && trip.trip.finishedAt != null) trip.trip,
  ];

  @override
  Future<List<TripEntry>> tripEntries(int tripId) async => List.of(trips[tripId].entries);

  @override
  Future<List<ShoppingList>> loadLists() async =>
      lists.where((list) => !trashedIds.contains(list.uuid)).toList();

  @override
  Future<List<ShoppingList>> loadTrashedLists() async =>
      lists.where((list) => trashedIds.contains(list.uuid)).toList();

  @override
  Future<void> trashList(String listId) async {
    if (failWrites) throw StateError('Write failed');
    trashedIds.add(listId);
    if (selection == listId) selection = (await loadLists()).firstOrNull?.uuid;
  }

  @override
  Future<void> restoreList(String listId) async {
    if (failWrites) throw StateError('Write failed');
    trashedIds.remove(listId);
  }

  @override
  Future<void> emptyTrash() async {
    if (failWrites) throw StateError('Write failed');
    lists.removeWhere((list) => trashedIds.contains(list.uuid));
    for (final id in trashedIds) {
      itemsByList.remove(id);
      placementsByList.remove(id);
    }
    trashedIds.clear();
  }

  @override
  Future<ShoppingList> createList(String title, {String profile = ShoppingCatalog.defaultProfile}) async {
    if (failWrites) throw StateError('Write failed');
    final list = (uuid: 'list-${_nextList++}', title: title.trim(), profile: profile);
    lists.add(list);
    itemsByList[list.uuid] = [];
    selection = list.uuid;
    return list;
  }

  @override
  Future<void> setListProfile(String listId, String profile) async {
    if (failWrites) throw StateError('Write failed');
    final index = lists.indexWhere((list) => list.uuid == listId);
    final list = lists[index];
    lists[index] = (uuid: list.uuid, title: list.title, profile: profile);
  }

  @override
  Future<List<ShoppingItem>> loadItems(String listId) async {
    if (listId == failLoadFor) throw StateError('Load failed');
    return List.of(itemsByList[listId]!);
  }

  @override
  Future<ShoppingItem> addItem(
    String listId, String name, {
    String? department, ShoppingItemDetails? details, ItemPlacement? placement,
  }
  ) async {
    if (failWrites) throw StateError('Write failed');
    final items = itemsByList[listId]!;
    name = name.trim();
    final index = items.indexWhere((entry) => entry.name == name);
    final item = (
      name: name,
      status: ShoppingItemStatus.visible,
      quantity: details != null ? details.quantity : (index == -1 ? null : items[index].quantity),
      unit: details?.unit.trim() ?? (index == -1 ? '' : items[index].unit),
      department: index == -1 ? department : (details != null ? department ?? items[index].department : items[index].department),
      note: details?.note.trim() ?? (index == -1 ? '' : items[index].note),
    );
    if (index == -1) {
      items.add(item);
    } else {
      items[index] = item;
    }
    if (placement != null) {
      await setSharedItemPlacement(listId, name, placement);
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
      name: name, status: status, quantity: item.quantity, unit: item.unit, department: item.department, note: item.note,
    );
  }

  @override
  Future<void> setQuantity(
    String listId,
    String name,
    int? quantity,
    String unit, {
    String? department,
    String? note,
    ItemPlacement? placement,
  }) async {
    if (failWrites) throw StateError('Write failed');
    final items = itemsByList[listId]!;
    final index = items.indexWhere((entry) => entry.name == name);
    items[index] = (
      name: name, status: items[index].status, quantity: quantity, unit: unit.trim(), department: department ?? items[index].department,
      note: note?.trim() ?? items[index].note,
    );
    if (placement != null) {
      await setSharedItemPlacement(listId, name, placement);
    }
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
          unit: item.unit, department: item.department, note: item.note,
        );
      }
    }
  }
}

class TestSharedLists extends SharedListAccess {
  TestSharedLists(this.store, this.reference, List<ShoppingItem> items)
      : snapshot = (items: items, pendingWrites: false, fromCache: false);

  final TestStore store;
  final SharedListReference reference;
  final _events = StreamController<SharedListSnapshot>.broadcast(sync: true);
  final watchedReferences = <SharedListReference>[];
  SharedListSnapshot snapshot;
  Completer<void>? addAcknowledgement;
  Completer<void>? cancelAcknowledgement;
  bool failAdd = false;
  final additions = <({
    String name, String? department, ShoppingItemDetails? details, ShoppingItem? before,
  })>[];
  final updates = <({ShoppingItem before, ShoppingItem after})>[];

  @override
  Future<List<SharedListReference>> loadReferences() async => [reference];

  @override
  Future<void> selectList(String listId) async {
    expect(listId, reference.localId);
    store.selection = listId;
  }

  @override
  Stream<SharedListSnapshot> watch(SharedListReference ref) {
    expectSync(ref, reference);
    watchedReferences.add(ref);
    return Stream.multi((controller) {
      // Register before queuing the first snapshot: a broadcast stream
      // does not buffer events for a listener that has not subscribed.
      final subscription = _events.stream.listen(controller.add,
        onError: controller.addErrorSync, onDone: controller.close);
      controller.onCancel = () async {
        await subscription.cancel();
        await cancelAcknowledgement?.future;
      };
      // The initial snapshot stays asynchronous. Explicit error injection
      // is synchronous once that snapshot has been delivered.
      controller.add(snapshot);
    });
  }

  void emit(List<ShoppingItem> items, {bool pending = false, bool cached = false}) {
    snapshot = (items: items, pendingWrites: pending, fromCache: cached);
    _events.add(snapshot);
  }

  void rejectAccess() {
    if (!_events.hasListener) {
      throw StateError('Cannot revoke access before a shared-list subscription');
    }
    _events.addError(StateError('Access revoked'));
  }

  void refreshReferences() => notifyListeners();

  @override
  Future<void> addItem(
    SharedListReference ref, String name, {
    String? department, ShoppingItemDetails? details, ShoppingItem? before,
  }) async {
    expect(ref, reference);
    additions.add((name: name, department: department, details: details, before: before));
    if (failAdd) throw StateError('Write rejected');
    await addAcknowledgement?.future;
  }

  @override
  Future<void> updateItem(
    SharedListReference ref, ShoppingItem before, ShoppingItem after,
  ) async {
    expect(ref, reference);
    updates.add((before: before, after: after));
  }

  @override
  void dispose() {
    unawaited(_events.close());
    super.dispose();
  }
}

Finder get itemRows => find.byWidgetPredicate(
  (widget) => widget is ListTile && widget.leading is Checkbox,
);

Finder itemRow(String label) => find.ancestor(
  of: find.text(label), matching: itemRows,
);

Finder checkboxFor(String label) => find.descendant(
  of: itemRow(label), matching: find.byType(Checkbox),
);

Future<void> confirmItem(WidgetTester tester, {String label = 'Save'}) async {
  await tester.pumpAndSettle();
  expect(find.byType(AlertDialog), findsOneWidget);
  await tester.tap(find.widgetWithText(TextButton, label));
  await tester.pumpAndSettle();
}

Future<void> chooseItemArea(WidgetTester tester, String label) async {
  final button = find.descendant(
    of: find.byKey(const ValueKey('item-area')),
    matching: find.byType(DropdownButton<String>),
  );
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  expect(button.hitTestable(), findsOneWidget);
  await tester.tap(button);
  await tester.pumpAndSettle();
  // material_ui renders long dropdowns in a lazily laid out ListView.
  final menu = find.byType(ListView);
  expect(menu, findsOneWidget);
  final option = find.descendant(of: menu, matching: find.text(label));
  final scrollable = find.descendant(of: menu, matching: find.byType(Scrollable));
  await tester.scrollUntilVisible(option, 160, scrollable: scrollable);
  await tester.pumpAndSettle();
  expect(option.hitTestable(), findsOneWidget);
  await tester.tap(option);
  await tester.pumpAndSettle();
}

void main() {
  late TestStore store;

  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    store = TestStore();
    binding.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    addTearDown(binding.platformDispatcher.clearLocalesTestValue);
  });

  testWidgets('A cold invitation route retains the planner underneath', (tester) async {
    const link = 'keks://invite/0123456789abcdef0123456789abcdef';
    binding.platformDispatcher.defaultRouteNameTestValue = link;
    addTearDown(binding.platformDispatcher.clearDefaultRouteNameTestValue);
    await store.addItem('default', 'Private item');
    await tester.pumpWidget(KeksApp(
      store: store,
      onGenerateRoute: (settings) => settings.name == link
          ? MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => const Scaffold(body: Text('Invitation')),
            )
          : null,
    ));
    await tester.pumpAndSettle();
    expect(find.text('Invitation'), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.byType(ShoppingListPage), findsOneWidget);
    expect(itemRow('Private item'), findsOneWidget);
  });

  for (final initialRoute in ['/', '/unknown']) {
    testWidgets('Sharing-enabled startup falls back to the planner for $initialRoute', (tester) async {
      binding.platformDispatcher.defaultRouteNameTestValue = initialRoute;
      addTearDown(binding.platformDispatcher.clearDefaultRouteNameTestValue);
      await store.addItem('default', 'Private item');
      await tester.pumpWidget(KeksApp(
        store: store,
        onGenerateRoute: (_) => null,
      ));
      await tester.pumpAndSettle();
      expect(find.byType(ShoppingListPage), findsOneWidget);
      expect(itemRow('Private item'), findsOneWidget);
      Navigator.of(tester.element(find.byType(ShoppingListPage))).pushNamed<void>('/');
      await tester.pumpAndSettle();
      expect(itemRow('Private item'), findsOneWidget);
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(itemRow('Private item'), findsOneWidget);
    });
  }

  testWidgets('Article name opens details and only its checkbox checks it off', (tester) async {
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Milk');
    await tester.pump();
    final addButton = find.widgetWithText(FilledButton, 'Add');
    expect(tester.widget<FilledButton>(addButton).onPressed, isNotNull);
    await tester.tap(addButton);
    await tester.pumpAndSettle();
    expect(store.items, isEmpty);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.widget<TextFormField>(find.byType(TextFormField).first).initialValue, '');
    await confirmItem(tester);
    expect(itemRow('Milk'), findsOneWidget);
    expect(store.items.single.name, 'Milk');
    expect(store.items.single.status, ShoppingItemStatus.visible);
    await tester.tap(find.descendant(of: itemRow('Milk'), matching: find.text('Milk')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(store.items.single.status, ShoppingItemStatus.visible);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(checkboxFor('Milk')).value, isFalse);
    await tester.tap(checkboxFor('Milk'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Checkbox>(find.byType(Checkbox)).value,
      isTrue,
    );
    expect(store.items.single.status, ShoppingItemStatus.confirmed);
    await tester.tap(find.descendant(of: itemRow('Milk'), matching: find.text('Milk')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(store.items.single.status, ShoppingItemStatus.confirmed);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(checkboxFor('Milk')).value, isTrue);
  });

  testWidgets('Unknown name is a draft until details are explicitly saved', (tester) async {
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    final composer = find.byType(TextField);
    final add = find.widgetWithText(FilledButton, 'Add');
    await tester.enterText(composer, 'Unknown custom article');
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(store.items, isEmpty);
    final fields = find.byType(TextFormField);
    expect(tester.widget<TextFormField>(fields.first).initialValue, '');
    expect(tester.widget<TextFormField>(fields.at(1)).initialValue, 'piece');
    for (final unit in ['piece', 'pack', 'kg', 'l', 'ml', 'g']) {
      expect(find.byKey(ValueKey('unit:$unit')), findsOneWidget);
    }
    await tester.enterText(fields.first, '4');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(store.items, isEmpty);
    expect(tester.widget<TextField>(composer).controller!.text, 'Unknown custom article');

    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.enterText(fields.first, '3');
    await tester.pumpAndSettle();
    final pack = find.byKey(const ValueKey('unit:pack'));
    await tester.ensureVisible(pack);
    await tester.tap(pack);
    await tester.pumpAndSettle();
    await chooseItemArea(tester, 'Personal care');
    expect(store.items, isEmpty);
    await confirmItem(tester);
    expect(store.items.single, (
      name: 'Unknown custom article', status: ShoppingItemStatus.visible,
      quantity: 3, unit: 'pack', department: null, note: '',
    ));
    expect(itemRow('Unknown custom article'), findsOneWidget);
    expect(find.text('3 packs'), findsOneWidget);
    expect((await store.loadItemPlacements('default'))['Unknown custom article']?.areas,
      {'general': 'hygiene'});
    expect(find.text('Personal care'), findsOneWidget);
  });

  testWidgets('Offers catalog units and fallback choices without inventing an amount', (tester) async {
    binding.platformDispatcher.localesTestValue = const [Locale('de', 'DE')];
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Zange');
    await tester.pumpAndSettle();
    expect(find.text('Haushalt'), findsOneWidget);
    expect(find.text('Sonstige Waren'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Hinzufügen'));
    await tester.pumpAndSettle();
    expect(store.items, isEmpty);
    expect(tester.widget<TextFormField>(find.byType(TextFormField).at(1)).initialValue, 'Stück');
    await confirmItem(tester, label: 'Speichern');
    expect(itemRow('Zange'), findsOneWidget);
    expect(store.items.single.unit, 'Stück');
    expect(store.items.single.quantity, isNull);
    expect(store.items.single.department, isNull);
    expect(find.text('Andere'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Milch');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('catalog:atlas:milk')));
    await tester.pumpAndSettle();
    expect(store.items.length, 1);
    final fields = find.byType(TextFormField);
    final quantityInput = find.descendant(
      of: fields.at(0), matching: find.byType(TextField),
    );
    final unitInput = find.descendant(
      of: fields.at(1), matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(quantityInput).controller!.text, isEmpty);
    expect(tester.widget<TextField>(unitInput).controller!.text, 'l');
    expect(find.byKey(const ValueKey('unit:l')), findsOneWidget);
    expect(find.byKey(const ValueKey('unit:ml')), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Packung'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('unit:l')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('unit:l')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(unitInput).controller!.text, 'l');
    expect(store.items.length, 1);
    await confirmItem(tester, label: 'Speichern');
    expect(itemRow('Milch'), findsOneWidget);
    expect(store.items.last.quantity, isNull);
    expect(store.items.last.unit, 'l');
    expect(find.widgetWithText(TextButton, 'l'), findsOneWidget);
    expect(find.text('1 l'), findsNothing);
  });

  testWidgets('Corrects suggestions locally, retries, exports and resets after restart', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final historical = await store.addItem('default', 'Bread');
    await store.setStatus('default', historical.name, ShoppingItemStatus.hidden);
    final original = List.of(store.items);

    String? exported;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        exported = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));

    final suggestion = find.byKey(const ValueKey('catalog:atlas:milk'));
    final review = find.byKey(const ValueKey('review:atlas:milk'));
    final hide = find.widgetWithText(TextButton, 'Hide in all suggestions');
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Milk');
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    await tester.pumpAndSettle();
    expect(suggestion, findsOneWidget);
    final correctionButton = find.byTooltip('Correct catalog');
    expect(correctionButton.hitTestable(), findsOneWidget);
    await tester.tap(correctionButton);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(review.hitTestable(), findsOneWidget);
    await tester.tap(review);
    await tester.pumpAndSettle();
    store.failWrites = true;
    await tester.tap(hide);
    await tester.pumpAndSettle();
    expect(find.text('Catalog correction not saved. Try again.'), findsOneWidget);
    expect(store.corrections, isEmpty);
    expect(store.items, original);

    store.failWrites = false;
    await tester.tap(review);
    await tester.pumpAndSettle();
    await tester.tap(hide);
    await tester.pumpAndSettle();
    const hidden = {
      'atlas:milk': {'supermarket': 'EXCLUDE', 'drugstore': 'EXCLUDE', 'hardware': 'EXCLUDE'},
    };
    expect(store.corrections, hidden);
    expect(find.descendant(of: review, matching: find.textContaining('Not in suggestions')), findsOneWidget);
    await tester.tap(find.byTooltip('Copy corrections'));
    await tester.pumpAndSettle();
    expect(jsonDecode(exported!), hidden);
    expect(store.items, original);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.byType(ShoppingListPage), findsOneWidget);
    expect(suggestion, findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Milk');
    await tester.pumpAndSettle();
    expect(suggestion, findsNothing);
    await tester.tap(find.byTooltip('Correct catalog'));
    await tester.pumpAndSettle();
    await tester.tap(review);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Use defaults'));
    await tester.pumpAndSettle();
    expect(store.corrections, isEmpty);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.byType(ShoppingListPage), findsOneWidget);
    expect(suggestion, findsOneWidget);
    expect(store.items, original);
  });

  testWidgets('Restores a known excluded concept from the German correction UI', (tester) async {
    binding.platformDispatcher.localesTestValue = const [Locale('de', 'DE')];
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    final suggestion = find.byKey(const ValueKey('catalog:shopify:el-13-3-1-6#refill-ink'));
    await tester.enterText(find.byType(TextField), 'Nachfülltinte');
    await tester.pumpAndSettle();
    expect(suggestion, findsNothing);
    await tester.tap(find.byTooltip('Katalog korrigieren'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('review:shopify:el-13-3-1-6#refill-ink')));
    await tester.pumpAndSettle();
    final hardware = find.byKey(const ValueKey('relevance:hardware'));
    await tester.ensureVisible(hardware);
    await tester.pump();
    await tester.tap(hardware);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vorschlagen').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Speichern'));
    await tester.pumpAndSettle();
    expect(store.corrections, {
      'shopify:el-13-3-1-6#refill-ink': {'hardware': 'KEEP'},
    });
    expect(store.items, isEmpty);
    await tester.tap(find.byTooltip('Zurück'));
    await tester.pumpAndSettle();
    expect(suggestion, findsOneWidget);
    await tester.tap(suggestion);
    await confirmItem(tester, label: 'Speichern');
    expect(store.items.single.name, 'Nachfülltinte');
  });

  testWidgets('Chooses a concept and corrects its area without changing a literal name', (tester) async {
    binding.platformDispatcher.localesTestValue = const [Locale('de', 'DE')];
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Zange');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Zange'), findsNWidgets(2));
    await tester.tap(find.widgetWithText(ListTile, 'Haushalt'));
    await confirmItem(tester, label: 'Speichern');
    expect(store.items.single.name, 'Zange');
    expect(store.items.single.department, isNull);
    expect((await store.loadItemPlacements('default'))['Zange']?.conceptId,
      'shopify:hg-11-8-76');
    expect(store.items.single.unit, 'Stück');
    expect(itemRow('Zange'), findsOneWidget);
    expect(find.text('Haushalt'), findsOneWidget);
    await tester.tap(find.byTooltip('Details für Zange ändern'));
    await tester.pumpAndSettle();
    await chooseItemArea(tester, 'Drogerie und Pflege');
    expect(find.byKey(const ValueKey('unit:piece')), findsOneWidget);
    await confirmItem(tester, label: 'Speichern');
    expect(store.items.single.department, isNull);
    final placement = (await store.loadItemPlacements('default'))['Zange']!;
    expect(placement.conceptId, 'shopify:hg-11-8-76');
    expect(placement.areas, {'general': 'hygiene'});
    expect(store.items.single.name, 'Zange');
    expect(store.items.single.quantity, isNull);
    expect(store.items.single.unit, 'Stück');
    expect(find.text('Drogerie und Pflege'), findsOneWidget);
  });

  testWidgets('Uses one profile in planner and trip, preserving manual and unknown items', (tester) async {
    binding.platformDispatcher.localesTestValue = const [Locale('de', 'DE')];
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const original = [
      (name: 'Zahnpasta', status: ShoppingItemStatus.visible, quantity: null, unit: 'Tube', department: null, note: ''),
      (name: 'Shampoo', status: ShoppingItemStatus.visible, quantity: null, unit: 'ml', department: null, note: 'Ohne Duft'),
      (name: 'Milch', status: ShoppingItemStatus.visible, quantity: 2, unit: 'l', department: null, note: ''),
      (name: 'Pflaster', status: ShoppingItemStatus.visible, quantity: null, unit: '', department: 'household', note: ''),
      (name: 'Spezialteil XYZ', status: ShoppingItemStatus.visible, quantity: null, unit: '', department: null, note: ''),
    ];
    store.items.addAll(original);
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();

    Future<void> menu(String name) async {
      await tester.tap(find.byKey(const ValueKey('list-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
    }

    expect(find.text('Drogerie und Pflege'), findsOneWidget);
    await menu('Sortimentsprofil');
    await tester.tap(find.text('Drogeriemarkt'));
    await tester.pumpAndSettle();
    expect(store.lists.single.profile, 'drugstore');
    expect(store.items, original);
    for (final group in ['Haarpflege', 'Zahnpflege', 'Lebensmittel und Getränke', 'Haushalt', 'Sonstiges']) {
      expect(find.text(group), findsOneWidget);
    }
    expect(find.text('Gesundheit und Erste Hilfe'), findsNothing);
    for (final item in original) {
      expect(itemRow(item.name), findsOneWidget);
    }
    expect(tester.getTopLeft(find.text('Shampoo')).dy,
      lessThan(tester.getTopLeft(find.text('Zahnpasta')).dy));

    await menu('Jetzt einkaufen');
    await tester.tap(find.widgetWithText(ListTile, 'Einkaufsliste'));
    await tester.pumpAndSettle();
    expect(find.text('Haarpflege'), findsOneWidget);
    expect(find.text('Zahnpflege'), findsOneWidget);
    expect(find.text('Haushalt'), findsOneWidget);
    expect(find.text('Sonstiges'), findsOneWidget);
    expect(find.text('Gesundheit und Erste Hilfe'), findsNothing);
    for (final item in original) {
      expect(find.byKey(ValueKey(item.name)), findsOneWidget);
    }
    expect(tester.getTopLeft(find.text('Shampoo')).dy,
      lessThan(tester.getTopLeft(find.text('Zahnpasta')).dy));
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.byType(ShoppingListPage), findsOneWidget);
    expect(store.items, original);
    expect(store.trips.single.trip.finishedAt, isNull);
    await menu('Sortimentsprofil');
    store.failWrites = true;
    await tester.tap(find.text('Baumarkt'));
    await tester.pumpAndSettle();
    expect(store.lists.single.profile, 'drugstore');
    expect(find.text('Haarpflege'), findsOneWidget);
    store.failWrites = false;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    expect(find.text('Haarpflege'), findsOneWidget);
    expect(store.items, original);
  });

  testWidgets('Selects profile areas, resets legacy overrides and retains concept through history', (tester) async {
    binding.platformDispatcher.localesTestValue = const [Locale('de', 'DE')];
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await store.setListProfile('default', 'drugstore');
    const bandage = (name: 'Pflaster', status: ShoppingItemStatus.visible,
      quantity: 2, unit: 'Packung', department: 'household', note: 'Wasserfest');
    store.items.add(bandage);
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();

    Future<void> switchProfile(String label) async {
      await tester.tap(find.byKey(const ValueKey('list-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sortimentsprofil'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    expect(find.text('Haushalt'), findsOneWidget);
    await tester.tap(find.byTooltip('Details für Pflaster ändern'));
    await tester.pumpAndSettle();
    expect(find.text('Gespeichert: Haushalt'), findsOneWidget);
    await chooseItemArea(tester, 'Automatisch: Gesundheit und Erste Hilfe');
    await confirmItem(tester, label: 'Speichern');
    expect(store.items.single, bandage);
    expect(find.text('Gesundheit und Erste Hilfe'), findsOneWidget);
    expect((await store.loadItemPlacements('default'))['Pflaster']?.areas,
      {'drugstore': ShoppingCatalog.automaticArea});

    await tester.enterText(find.byType(TextField), 'Kamm');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('catalog:shopify:hb-3-10-12-2-1')));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const ValueKey('item-concept')),
      matching: find.text('Haarkamm')), findsOneWidget);
    expect(find.text('Automatisch: Haarpflege'), findsOneWidget);
    await confirmItem(tester, label: 'Speichern');
    expect(itemRow('Kamm'), findsOneWidget);
    expect(find.text('Haarpflege'), findsOneWidget);
    final comb = store.items.last;
    expect(comb.name, 'Kamm');
    expect(comb.department, isNull);
    expect(comb.unit, 'Stück');

    await tester.tap(find.byTooltip('Details für Kamm ändern'));
    await tester.pumpAndSettle();
    await chooseItemArea(tester, 'Zahnpflege');
    await confirmItem(tester, label: 'Speichern');
    expect(find.text('Zahnpflege'), findsOneWidget);
    expect(find.text('Haarpflege'), findsNothing);
    final placement = (await store.loadItemPlacements('default'))['Kamm']!;
    expect(placement.conceptId, 'shopify:hb-3-10-12-2-1');
    expect(placement.areas, {'drugstore': 'oral_care'});
    expect(store.items.last, comb);

    await switchProfile('Baumarkt');
    expect(find.text('Sonstiges'), findsOneWidget);
    expect(find.text('Haushalt'), findsOneWidget);
    await switchProfile('Supermarkt');
    expect(find.text('Körperpflege und Hygiene'), findsOneWidget);
    await switchProfile('Allgemein (Standard)');
    expect(find.text('Drogerie und Pflege'), findsOneWidget);
    await switchProfile('Drogeriemarkt');
    expect(find.text('Zahnpflege'), findsOneWidget);

    await tester.tap(checkboxFor('Kamm'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Erledigte Artikel entfernen'));
    await tester.pumpAndSettle();
    expect(store.items.last.status, ShoppingItemStatus.hidden);
    await tester.enterText(find.byType(TextField), 'Kamm');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('history:Kamm')));
    await confirmItem(tester, label: 'Speichern');
    expect(store.items.last, comb);
    expect((await store.loadItemPlacements('default'))['Kamm']?.areas,
      {'drugstore': 'oral_care'});

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    expect(find.text('Zahnpflege'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('list-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jetzt einkaufen'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Einkaufsliste'));
    await tester.pumpAndSettle();
    expect(find.text('Zahnpflege'), findsOneWidget);
    expect(find.text('Gesundheit und Erste Hilfe'), findsOneWidget);
    expect(find.byKey(const ValueKey('Kamm')), findsOneWidget);
    expect(find.byKey(const ValueKey('Pflaster')), findsOneWidget);
    expect(store.items, [bandage, comb]);
  });

  testWidgets('Groups pending rows by department, then Other, then completed', (tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    store.items.addAll([
      (name: 'Unlisted item', status: ShoppingItemStatus.visible, quantity: 1, unit: '', department: null, note: ''),
      (name: 'Milk', status: ShoppingItemStatus.visible, quantity: 2, unit: 'l', department: null, note: ''),
      (name: 'Apple', status: ShoppingItemStatus.visible, quantity: 1, unit: '', department: 'produce', note: ''),
      (name: 'Bread', status: ShoppingItemStatus.confirmed, quantity: 1, unit: '', department: null, note: ''),
    ]);
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Apple')).dy, lessThan(tester.getTopLeft(find.text('Milk')).dy));
    expect(tester.getTopLeft(find.text('Milk')).dy, lessThan(tester.getTopLeft(find.text('Unlisted item')).dy));
    expect(tester.getTopLeft(find.text('Unlisted item')).dy, lessThan(tester.getTopLeft(find.text('Bread')).dy));
  });

  testWidgets('Ignores blank items', (tester) async {
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Add')).onPressed,
      isNull,
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(itemRows, findsNothing);
    expect(store.items, isEmpty);
  });

  testWidgets('Loads saved items with their checked state', (tester) async {
    store.items.add((name: 'Bread', status: ShoppingItemStatus.confirmed, quantity: 1, unit: '', department: null, note: ''));
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    expect(find.text('Bread'), findsOneWidget);
    expect(
      tester.widget<Checkbox>(find.byType(Checkbox)).value,
      isTrue,
    );
  });

  testWidgets('Adding an existing name reactivates it without duplication', (tester) async {
    store.items.add((name: 'Milk', status: ShoppingItemStatus.confirmed, quantity: 1, unit: '', department: null, note: ''));
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), ' Milk ');
    await tester.pump();
    final addButton = find.widgetWithText(FilledButton, 'Add');
    expect(tester.widget<FilledButton>(addButton).onPressed, isNotNull);
    await tester.tap(addButton);
    await confirmItem(tester);
    expect(itemRows, findsOneWidget);
    expect(
      tester.widget<Checkbox>(find.byType(Checkbox)).value,
      isFalse,
    );
  });

  testWidgets('Keeps input when a write fails', (tester) async {
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    store.failWrites = true;
    await tester.enterText(find.byType(TextField), 'Milk');
    await tester.pump();
    final addButton = find.widgetWithText(FilledButton, 'Add');
    expect(tester.widget<FilledButton>(addButton).onPressed, isNotNull);
    await tester.tap(addButton);
    await confirmItem(tester);
    expect(find.text('Could not save item. Try again.'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Milk',
    );
    expect(itemRows, findsNothing);
  });

  testWidgets('Keeps shopping actions reachable on a narrow display with large text', (tester) async {
    tester.view.physicalSize = const Size(240, 640);
    tester.view.devicePixelRatio = 1;
    tester.binding.platformDispatcher.localesTestValue = const [Locale('de')];
    tester.binding.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
    addTearDown(tester.binding.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(DropdownButton<String>).hitTestable(), findsOneWidget);
    expect(find.byTooltip('Neue Liste').hitTestable(), findsOneWidget);
    expect(find.byTooltip('Hinzufügen').hitTestable(), findsOneWidget);
    final menu = find.byKey(const ValueKey('list-actions'));
    expect(menu.hitTestable(), findsOneWidget);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    expect(find.text('Jetzt einkaufen').hitTestable(), findsOneWidget);
    expect(find.text('Einkaufshistorie').hitTestable(), findsOneWidget);
  });

  testWidgets('Shared selection uses live snapshots and does not block on acknowledgements', (tester) async {
    final shared = await store.createList('Weekend');
    final archived = await store.addItem(shared.uuid, 'Archived item');
    final privateItem = await store.addItem('default', 'Private item');
    store.failLoadFor = shared.uuid;
    final reference = (localId: shared.uuid, remoteId: 'owner_remote', accountUid: 'guest');
    const milk = (name: 'Milk', status: ShoppingItemStatus.visible, quantity: null,
        unit: '', department: 'dairy', note: '');
    const rice = (name: 'Rice', status: ShoppingItemStatus.visible, quantity: null,
        unit: 'g', department: null, note: '');
    final sharing = TestSharedLists(store, reference, [milk]);
    addTearDown(sharing.dispose);
    final acknowledged = Completer<void>();
    sharing.addAcknowledgement = acknowledged;

    await tester.pumpWidget(KeksApp(store: store, sharedLists: sharing));
    await tester.pumpAndSettle();
    expect(find.text('Weekend (shared)'), findsOneWidget);
    expect(itemRow('Milk'), findsOneWidget);
    expect(find.text('Archived item'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('list-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Assortment profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Drugstore'));
    await tester.pumpAndSettle();
    expect(store.lists.last.profile, 'drugstore');
    expect(sharing.additions, isEmpty);
    expect(sharing.updates, isEmpty);
    expect(itemRow('Milk'), findsOneWidget);
    expect(find.text('Archived item'), findsNothing);

    await tester.tap(find.byTooltip('Edit details for Milk'));
    await tester.pumpAndSettle();
    await chooseItemArea(tester, 'Food and drinks');
    await confirmItem(tester);
    expect(find.text('Food and drinks'), findsOneWidget);
    expect(sharing.updates, isEmpty);
    expect(sharing.additions, isEmpty);
    expect((await store.loadItemPlacements(shared.uuid))['Milk']?.areas,
      {'drugstore': 'food'});
    expect(await store.loadItemPlacements('default'), isEmpty);

    await tester.enterText(find.byType(TextField), 'Rice');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pumpAndSettle();
    expect(sharing.additions, isEmpty);
    await confirmItem(tester);
    expect(sharing.additions, [(
      name: 'Rice', department: null,
      details: (quantity: null, unit: 'g', note: ''), before: null,
    )]);
    // No synthetic row until the shared cache actually emits its snapshot.
    expect(itemRow('Rice'), findsNothing);
    sharing.emit([milk, rice], pending: true, cached: true);
    await tester.pumpAndSettle();
    expect(find.text('Changes pending'), findsOneWidget);
    expect(itemRow('Rice'), findsOneWidget);
    final milkCheckbox = checkboxFor('Milk');
    expect(tester.widget<Checkbox>(milkCheckbox).onChanged, isNotNull);
    await tester.tap(milkCheckbox);
    await tester.pumpAndSettle();
    expect(sharing.updates.single.before, milk);
    expect(sharing.updates.single.after.status, ShoppingItemStatus.confirmed);
    expect(tester.widget<Checkbox>(checkboxFor('Milk')).value, isFalse);
    const checked = (name: 'Milk', status: ShoppingItemStatus.confirmed, quantity: 2,
        unit: 'l', department: 'dairy', note: 'Remote edit');
    sharing.emit([checked, rice], pending: true);
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(checkboxFor('Milk')).value, isTrue);
    expect(find.text('Remote edit'), findsOneWidget);
    expect(find.text('2 l'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Clear'));
    await tester.pumpAndSettle();
    expect(sharing.updates.last.before, checked);
    expect(sharing.updates.last.after.status, ShoppingItemStatus.hidden);
    expect(store.itemsByList[shared.uuid], [archived]);

    acknowledged.complete();
    sharing.emit([rice]);
    await tester.pumpAndSettle();
    expect(find.text('Changes pending'), findsNothing);
    expect(itemRow('Milk'), findsNothing);
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shopping list').last);
    await tester.pumpAndSettle();
    expect(store.selection, 'default');
    expect(itemRow('Private item'), findsOneWidget);
    sharing.emit([milk, rice]);
    await tester.pumpAndSettle();
    expect(itemRow('Milk'), findsNothing);
    expect(store.items, [privateItem]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Shared detail editor keeps its original snapshot during live edits', (tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final list = await store.createList('Weekend');
    final ref = (localId: list.uuid, remoteId: 'owner_remote', accountUid: 'guest');
    const before = (name: 'Milk', status: ShoppingItemStatus.visible, quantity: 1,
        unit: 'l', department: 'dairy', note: '');
    const remote = (name: 'Milk', status: ShoppingItemStatus.confirmed, quantity: 3,
        unit: 'l', department: 'dairy', note: '');
    final sharing = TestSharedLists(store, ref, [before]);
    addTearDown(sharing.dispose);
    await tester.pumpWidget(KeksApp(store: store, sharedLists: sharing));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, '1 l'));
    await tester.pumpAndSettle();
    final note = find.descendant(
      of: find.byKey(const ValueKey('item-note')), matching: find.byType(TextField),
    );
    await tester.enterText(note, 'Organic');
    await tester.pumpAndSettle();
    sharing.emit([remote]);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();
    expect(sharing.updates.single, (before: before, after: (
      name: before.name, status: before.status, quantity: before.quantity,
      unit: before.unit, department: before.department, note: 'Organic',
    )));
    expect(find.text('3 l'), findsOneWidget);
    expect(tester.widget<Checkbox>(checkboxFor('Milk')).value, isTrue);
    expect(store.itemsByList[list.uuid], isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  test('Shared test stream queues an immediate revocation after its initial snapshot', () async {
    final ref = (localId: 'local', remoteId: 'owner_remote', accountUid: 'guest');
    final sharing = TestSharedLists(store, ref, []);
    addTearDown(sharing.dispose);
    expect(sharing.rejectAccess, throwsStateError);
    final events = <Object>[];
    final revoked = Completer<void>();
    final subscription = sharing.watch(ref).listen(events.add,
      onError: (Object error) {
        events.add(error);
        revoked.complete();
      });
    addTearDown(subscription.cancel);
    // No pump, sleep or yield between listen and the injected error.
    sharing.rejectAccess();
    await revoked.future;
    expect(events, [
      sharing.snapshot,
      isA<StateError>().having((error) => error.message, 'message', 'Access revoked'),
    ]);
    expect(sharing.watchedReferences, [ref]);
    await subscription.cancel();
    expect(sharing.rejectAccess, throwsStateError);
  });

  testWidgets('Shared errors never reopen the local archive and private lists remain available', (tester) async {
    final list = await store.createList('Weekend');
    await store.addItem(list.uuid, 'Archived item');
    await store.addItem('default', 'Private item');
    final ref = (localId: list.uuid, remoteId: 'owner_remote', accountUid: 'guest');
    const remote = (name: 'Live item', status: ShoppingItemStatus.visible,
      quantity: null, unit: '', department: null, note: '');
    final sharing = TestSharedLists(store, ref, [remote]);
    addTearDown(sharing.dispose);
    store.selection = 'default';
    await tester.pumpWidget(KeksApp(store: store, sharedLists: sharing));
    await tester.pumpAndSettle();

    // Registering/joining a list refreshes the usual list selection.
    store.selection = list.uuid;
    sharing.refreshReferences();
    await tester.pumpAndSettle();
    expect(find.text('Weekend (shared)'), findsOneWidget);
    expect(sharing.watchedReferences, [ref]);
    expect(itemRow('Live item'), findsOneWidget);
    expect(find.text('Shared list unavailable. Check your connection and access.'), findsNothing);
    expect(find.text('Archived item'), findsNothing);

    // Cleanup is intentionally blocked. Revocation must hide the snapshot
    // and schedule its replacement frame independently of cancellation.
    final cleanup = Completer<void>();
    sharing.cancelAcknowledgement = cleanup;
    addTearDown(() {
      if (!cleanup.isCompleted) cleanup.complete();
    });
    expect(tester.binding.hasScheduledFrame, isFalse);
    sharing.rejectAccess();
    expect(tester.binding.hasScheduledFrame, isTrue);
    expect(sharing.rejectAccess, throwsStateError);
    await tester.pumpAndSettle();
    expect(cleanup.isCompleted, isFalse);
    expect(find.text('Shared list unavailable. Check your connection and access.'), findsOneWidget);
    expect(itemRow('Live item'), findsNothing);
    expect(find.text('Archived item'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shopping list').last);
    await tester.pumpAndSettle();
    expect(itemRow('Private item'), findsOneWidget);
    expect(store.selection, 'default');
    expect(cleanup.isCompleted, isFalse);
    cleanup.complete();
    await tester.pumpAndSettle();
    expect(itemRow('Private item'), findsOneWidget);
    expect(itemRow('Live item'), findsNothing);
    expect(find.text('Archived item'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Rejected shared add restores input and supports keyboard retry', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final list = await store.createList('Weekend');
    final ref = (localId: list.uuid, remoteId: 'owner_remote', accountUid: 'guest');
    final sharing = TestSharedLists(store, ref, [])..failAdd = true;
    addTearDown(sharing.dispose);
    await tester.pumpWidget(KeksApp(store: store, sharedLists: sharing));
    await tester.pumpAndSettle();
    final input = find.byType(TextField);
    final addButton = find.widgetWithText(FilledButton, 'Add');
    await tester.enterText(input, 'Rice');
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(addButton).onPressed, isNotNull);
    await tester.tap(addButton);
    await confirmItem(tester);
    expect(find.text('Could not save item. Try again.'), findsOneWidget);
    expect(tester.widget<TextField>(input).controller!.text, 'Rice');
    expect(tester.getRect(find.byType(SnackBar)).bottom,
        lessThanOrEqualTo(tester.getRect(addButton).top));
    sharing.failAdd = false;
    await tester.tap(addButton);
    await confirmItem(tester);
    expect(sharing.additions.length, 2);
    expect(tester.widget<TextField>(input).controller!.text, isEmpty);
    expect(store.itemsByList[list.uuid], isEmpty);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Passes the selected list to the sharing action', (tester) async {
    final other = await store.createList('Hardware');
    ShoppingList? shared;
    await tester.pumpWidget(KeksApp(
      store: store,
      openSharing: (_, list) => shared = list,
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Share or join a list'));
    expect(shared, other);

    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Share or join a list'), findsNothing);
  });

  testWidgets('Last list can be trashed, restored and permanently removed after confirmation', (tester) async {
    await store.addItem('default', 'Milk');
    var joinOpened = false;
    await tester.pumpWidget(KeksApp(store: store, openSharing: (_, list) {
      expect(list, isNull);
      joinOpened = true;
    }));
    await tester.pumpAndSettle();
    expect(itemRow('Milk'), findsOneWidget);

    Future<void> menu(String name) async {
      await tester.tap(find.byKey(const ValueKey('list-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
    }

    store.failWrites = true;
    await menu('Move to trash');
    expect(itemRow('Milk'), findsOneWidget);
    expect(await store.loadTrashedLists(), isEmpty);
    store.failWrites = false;
    await menu('Move to trash');
    expect(find.text('No active lists.'), findsOneWidget);
    expect(itemRow('Milk'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(await store.loadLists(), isEmpty);
    expect(await store.loadTrashedLists(), hasLength(1));
    await tester.tap(find.byTooltip('Share or join a list'));
    expect(joinOpened, isTrue);

    await menu('Trash');
    expect(find.widgetWithText(ListTile, 'Shopping list'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Restore'));
    await tester.pumpAndSettle();
    expect(find.text('Trash is empty.'), findsOneWidget);
    expect(find.text('Change could not be saved.'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(itemRow('Milk'), findsOneWidget);

    await menu('Move to trash');
    await menu('Trash');
    await tester.tap(find.widgetWithText(FilledButton, 'Empty trash'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(await store.loadTrashedLists(), hasLength(1));
    await tester.tap(find.widgetWithText(FilledButton, 'Empty trash'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Empty trash'));
    await tester.pumpAndSettle();
    expect(find.text('Trash is empty.'), findsOneWidget);
    expect(store.itemsByList.containsKey('default'), isFalse);
    expect(find.text('Change could not be saved.'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('No active lists.'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'New list'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Fresh');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('Fresh'), findsOneWidget);
    expect(await store.loadLists(), hasLength(1));
  });

  testWidgets('Empty trash remains usable for retry with the save error visible', (tester) async {
    await store.trashList('default');
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('list-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trash'));
    await tester.pumpAndSettle();

    final empty = find.widgetWithText(FilledButton, 'Empty trash');
    final confirm = find.widgetWithText(TextButton, 'Empty trash');
    store.failWrites = true;
    await tester.tap(empty);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(await store.loadTrashedLists(), hasLength(1));
    expect(find.text('Change could not be saved.'), findsOneWidget);
    final error = find.byType(SnackBar);
    expect(error, findsOneWidget);
    expect(tester.getRect(error).bottom, lessThanOrEqualTo(tester.getRect(empty).top));
    expect(empty.hitTestable(), findsOneWidget);

    store.failWrites = false;
    await tester.tap(empty);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(await store.loadTrashedLists(), isEmpty);
    expect(find.text('Trash is empty.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Trashing a shared list stops its view and restoring uses Firestore again', (tester) async {
    final shared = await store.createList('Weekend');
    await store.addItem(shared.uuid, 'Archived');
    final ref = (localId: shared.uuid, remoteId: 'owner_remote', accountUid: 'guest');
    const remote = (name: 'Live item', status: ShoppingItemStatus.visible,
      quantity: null, unit: '', department: null, note: '');
    final sharing = TestSharedLists(store, ref, [remote]);
    addTearDown(sharing.dispose);
    await tester.pumpWidget(KeksApp(store: store, sharedLists: sharing));
    await tester.pumpAndSettle();
    expect(itemRow('Live item'), findsOneWidget);

    Future<void> menu(String name) async {
      await tester.tap(find.byKey(const ValueKey('list-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
    }

    await menu('Move to trash');
    expect(itemRow('Live item'), findsNothing);
    expect(find.text('Archived'), findsNothing);
    expect(sharing.watchedReferences, [ref]);
    expect(sharing.additions, isEmpty);
    expect(sharing.updates, isEmpty);
    await menu('Trash');
    await tester.tap(find.widgetWithText(TextButton, 'Restore'));
    await tester.pumpAndSettle();
    expect(find.text('Trash is empty.'), findsOneWidget);
    expect(find.text('Change could not be saved.'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weekend (shared)').last);
    await tester.pumpAndSettle();
    expect(itemRow('Live item'), findsOneWidget);
    expect(find.text('Archived'), findsNothing);
    expect(sharing.watchedReferences, [ref, ref]);
    expect(sharing.updates, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Creates and switches between independent lists', (tester) async {
    store.items.add((name: 'Milk', status: ShoppingItemStatus.confirmed, quantity: 1, unit: '', department: null, note: ''));
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    expect(find.text('Milk'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'New list'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a list name.'), findsOneWidget);
    expect(store.lists, hasLength(1));

    await tester.enterText(find.byType(TextFormField), 'Hardware');
    await tester.pumpAndSettle();
    final profile = find.byType(DropdownButtonFormField<String>);
    await tester.ensureVisible(profile);
    await tester.tap(profile);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hardware store').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('Hardware'), findsOneWidget);
    expect(store.lists.last.profile, 'hardware');
    expect(find.text('Milk'), findsNothing);

    await tester.enterText(find.byType(TextField), 'Screws');
    await tester.pump();
    final addButton = find.widgetWithText(FilledButton, 'Add');
    expect(tester.widget<FilledButton>(addButton).onPressed, isNotNull);
    await tester.tap(addButton);
    await confirmItem(tester);
    expect(itemRow('Screws'), findsOneWidget);
    expect(find.text('Fasteners and fittings'), findsOneWidget);
    expect(store.itemsByList[store.lists.last.uuid]!.single.name, 'Screws');

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shopping list').last);
    await tester.pumpAndSettle();
    expect(find.text('Screws'), findsNothing);
    expect(find.text('Milk'), findsOneWidget);
    expect(
      tester.widget<Checkbox>(find.byType(Checkbox)).value,
      isTrue,
    );
    expect(store.itemsByList[store.lists.last.uuid]!.single.name, 'Screws');
  });

  testWidgets('Restores the last selected list and falls back for a missing ID', (tester) async {
    final other = await store.createList('Hardware');
    store.selection = 'removed';
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    expect(find.text('Shopping list'), findsOneWidget);
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hardware').last);
    await tester.pumpAndSettle();
    expect(store.selection, other.uuid);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    expect(find.text('Hardware'), findsOneWidget);
  });

  testWidgets('Shops from the menu, retries a write and opens dated outcomes', (tester) async {
    store.items.addAll([
      (name: 'Milk', status: ShoppingItemStatus.visible, quantity: 2, unit: 'bottle', department: 'dairy', note: 'Whole'),
      (name: 'Rice', status: ShoppingItemStatus.visible, quantity: null, unit: '', department: 'produce', note: ''),
    ]);
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();

    Future<void> menu(String name) async {
      await tester.tap(find.byKey(const ValueKey('list-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
    }

    Finder action(String name, String outcome) => find.descendant(
      of: find.byKey(ValueKey(name)), matching: find.byTooltip(outcome),
    );

    await menu('Start shopping');
    await tester.tap(find.widgetWithText(ListTile, 'Shopping list'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Rice')).dy, lessThan(tester.getTopLeft(find.text('Milk')).dy));
    expect(find.text('2 bottles · Whole'), findsOneWidget);

    store.failWrites = true;
    await tester.tap(action('Rice', 'Not found'));
    await tester.pumpAndSettle();
    expect(find.text('Change could not be saved.'), findsOneWidget);
    expect(find.byKey(const ValueKey('Rice')), findsOneWidget);
    store.failWrites = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('Rice')), findsNothing);

    await tester.tap(action('Milk', 'Bought'));
    await tester.pumpAndSettle();
    expect(find.text('You’ve worked through this trip.'), findsOneWidget);
    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('Milk')), findsOneWidget);
    await tester.tap(action('Milk', 'Sold out'));
    await tester.pumpAndSettle();
    expect(find.text('You’ve worked through this trip.'), findsOneWidget);
    await tester.tap(find.text('Finish shopping'));
    await tester.pumpAndSettle();
    expect(itemRow('Milk'), findsOneWidget);

    await menu('Shopping trips');
    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Sold out'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Not found'), findsOneWidget);
  });

  testWidgets('Failed list switch keeps current items and write target', (tester) async {
    final other = await store.createList('Hardware');
    store.selection = null;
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
    await tester.pump();
    final addButton = find.widgetWithText(FilledButton, 'Add');
    expect(tester.widget<FilledButton>(addButton).onPressed, isNotNull);
    final error = find.byType(SnackBar);
    expect(error, findsOneWidget);
    expect(tester.getRect(error).bottom,
        lessThanOrEqualTo(tester.getRect(addButton).top));
    await tester.tap(addButton);
    await confirmItem(tester);
    expect(store.items.single.name, 'Milk');
    expect(store.itemsByList[other.uuid], isEmpty);
  });

  testWidgets('Clears completed items and restores a history suggestion', (tester) async {
    store.items.addAll([
      (name: 'Milk', status: ShoppingItemStatus.confirmed, quantity: 1, unit: '', department: null, note: ''),
      (name: 'Bread', status: ShoppingItemStatus.visible, quantity: 1, unit: '', department: null, note: ''),
    ]);
    final other = await store.createList('Hardware');
    store.selection = null;
    store.itemsByList[other.uuid]!.add(
      (name: 'Mineral water', status: ShoppingItemStatus.hidden, quantity: 1, unit: '', department: null, note: ''),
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
    expect(find.byKey(const ValueKey('history:Milk')), findsOneWidget);
    expect(find.text('Mineral water'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('history:Milk')));
    await confirmItem(tester);
    expect(itemRow('Milk'), findsOneWidget);
    expect(find.byKey(const ValueKey('history:Milk')), findsNothing);
    expect(store.items.first.status, ShoppingItemStatus.visible);
    expect(store.items, hasLength(2));
  });

  testWidgets('Failed cleanup retains checked items', (tester) async {
    store.items.add((name: 'Milk', status: ShoppingItemStatus.confirmed, quantity: 1, unit: '', department: null, note: ''));
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    store.failWrites = true;
    await tester.tap(find.byTooltip('Clear completed items'));
    await tester.pumpAndSettle();

    expect(find.text('Could not clear completed items. Try again.'), findsOneWidget);
    expect(
      tester.widget<Checkbox>(find.byType(Checkbox)).value,
      isTrue,
    );
    expect(store.items.single.status, ShoppingItemStatus.confirmed);
  });

  testWidgets('Edits amount without changing item identity or checked state', (tester) async {
    store.items.add((
      name: 'Rice', status: ShoppingItemStatus.confirmed, quantity: 1, unit: '', department: null, note: '',
    ));
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit details for Rice'));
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
      name: 'Rice', status: ShoppingItemStatus.confirmed, quantity: 500, unit: 'g', department: null, note: '',
    ));
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
    await tester.tap(find.byTooltip('Clear completed items'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ri');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('history:Rice')));
    await confirmItem(tester);
    expect(find.text('500 g'), findsOneWidget);
    expect(store.items.single.status, ShoppingItemStatus.visible);
  });

  testWidgets('Keeps explicit one distinct from an unspecified quantity', (tester) async {
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Unknown item');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await confirmItem(tester);
    expect(store.items.single.quantity, isNull);
    expect(find.widgetWithText(TextButton, 'piece'), findsOneWidget);
    expect(find.text('1'), findsNothing);

    final edit = find.byTooltip('Edit details for Unknown item');
    await tester.tap(edit);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '1');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(store.items.single.quantity, 1);
    expect(find.widgetWithText(TextButton, '1 piece'), findsOneWidget);

    await tester.tap(edit);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '');
    await tester.pump();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(store.items.single.quantity, 1);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(store.items.single.quantity, isNull);
    expect(find.widgetWithText(TextButton, 'piece'), findsOneWidget);
  });

  testWidgets('Failed quantity write retains previous amount', (tester) async {
    store.items.add((
      name: 'Milk', status: ShoppingItemStatus.visible, quantity: 2, unit: 'l', department: null, note: '',
    ));
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit details for Milk'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), '3');
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('unit:ml')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('unit:ml')));
    await tester.pumpAndSettle();
    store.failWrites = true;
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Could not save item details. Try again.'), findsOneWidget);
    expect(find.text('2 l'), findsOneWidget);
    expect(store.items.single.quantity, 2);
    expect(store.items.single.unit, 'l');
    store.failWrites = false;
    await tester.tap(find.byTooltip('Edit details for Milk'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '3');
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('unit:ml')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('unit:ml')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(store.items.single.quantity, 3);
    expect(store.items.single.unit, 'ml');
    expect(find.text('3 ml'), findsOneWidget);
  });

  testWidgets('Offers Eier by the pack and pluralizes legacy purchase units',
      (tester) async {
    binding.platformDispatcher.localesTestValue = const [Locale('de', 'DE')];
    store.items.add((
      name: 'Dosentomaten', status: ShoppingItemStatus.visible,
      quantity: 10, unit: 'Dose', department: 'preserved', note: '',
    ));
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    expect(find.text('10 Dosen'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Ei');
    await tester.pumpAndSettle();
    final suggestion = find.byKey(const ValueKey('catalog:atlas:egg'));
    expect(find.descendant(of: suggestion, matching: find.text('Eier')), findsOneWidget);
    expect(find.descendant(of: suggestion, matching: find.text('Packung')), findsOneWidget);
    await tester.tap(suggestion);
    await confirmItem(tester, label: 'Speichern');
    expect(itemRow('Eier'), findsOneWidget);
    expect(store.items.last.quantity, isNull);
    expect(store.items.last.unit, 'Packung');
    await tester.tap(find.byTooltip('Details für Eier ändern'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '2');
    final pack = find.byKey(const ValueKey('unit:pack'));
    await tester.ensureVisible(pack);
    await tester.tap(pack);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    expect(find.text('2 Packungen'), findsOneWidget);
    expect(store.items.last.quantity, 2);
    expect(store.items.last.unit, 'Packung');
  });

  testWidgets('Changes a German item label with its amount, not its stored name',
      (tester) async {
    binding.platformDispatcher.localesTestValue = const [Locale('de', 'DE')];
    store.items.add((
      name: 'Apfel', status: ShoppingItemStatus.visible,
      quantity: 1, unit: 'Stück', department: 'produce', note: 'säuerlich',
    ));
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    expect(itemRow('Apfel'), findsOneWidget);
    await tester.tap(find.byTooltip('Details für Apfel ändern'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '2');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    expect(itemRow('Äpfel'), findsOneWidget);
    expect(find.text('2 Stück'), findsOneWidget);
    expect(store.items.single.name, 'Apfel');
    expect(store.items.single.note, 'säuerlich');
  });

  testWidgets('Saves an item note and displays it in history', (tester) async {
    store.items.add((
      name: 'Canned Tomatoes', status: ShoppingItemStatus.visible,
      quantity: 10, unit: 'can', department: 'preserved', note: '',
    ));
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    expect(find.text('10 cans'), findsOneWidget);
    await tester.tap(find.byTooltip('Edit details for Canned Tomatoes'));
    await tester.pumpAndSettle();
    final note = find.byKey(const ValueKey('item-note'));
    await tester.ensureVisible(note);
    await tester.enterText(note, 'Finely chopped, with basil');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Finely chopped, with basil'), findsOneWidget);
    expect(store.items.single.note, 'Finely chopped, with basil');
    expect(store.items.single.quantity, 10);
    await tester.tap(checkboxFor('Canned Tomatoes'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Clear completed items'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Can');
    await tester.pumpAndSettle();
    final history = find.byKey(const ValueKey('history:Canned Tomatoes'));
    expect(find.descendant(of: history,
        matching: find.text('Finely chopped, with basil')), findsOneWidget);
    await tester.tap(history);
    await confirmItem(tester);
    expect(store.items.single.note, 'Finely chopped, with basil');
    expect(find.text('10 cans'), findsOneWidget);
  });

  testWidgets('Displays German UI and dialogs for the German system locale', (tester) async {
    binding.platformDispatcher.localesTestValue = const [
      Locale('de', 'DE'),
      Locale('en', 'US'),
    ];
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();

    expect(find.text('Einkaufsliste'), findsOneWidget);
    expect(find.text('Neue Liste'), findsOneWidget);
    expect(find.text('Artikel hinzufügen'), findsOneWidget);
    expect(find.text('Hinzufügen'), findsOneWidget);
    expect(find.text('Deine Liste ist leer.'), findsOneWidget);
    final context = tester.element(find.byType(ShoppingListPage));
    expect(Localizations.localeOf(context).languageCode, 'de');
    expect(MaterialLocalizations.of(context).cancelButtonLabel.toLowerCase(), 'abbrechen');

    await tester.enterText(find.byType(TextField), 'Milch');
    await tester.pump();
    final addButton = find.widgetWithText(FilledButton, 'Hinzufügen');
    expect(tester.widget<FilledButton>(addButton).onPressed, isNotNull);
    await tester.tap(addButton);
    await confirmItem(tester, label: 'Speichern');
    expect(find.text('Offen · 1'), findsOneWidget);
    expect(itemRow('Milch'), findsOneWidget);
    expect(store.items.single.name, 'Milch');
    await tester.tap(find.byTooltip('Details für Milch ändern'));
    await tester.pumpAndSettle();
    expect(find.text('Menge (optional)'), findsOneWidget);
    expect(find.text('Einheit (optional)'), findsOneWidget);
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(TextButton, 'Neue Liste'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Shopping list');
    await tester.tap(find.text('Erstellen'));
    await tester.pumpAndSettle();
    expect(find.text('Shopping list'), findsOneWidget);
    expect(store.lists.last.title, 'Shopping list');
    expect(store.lists.first.title, 'Shopping list');
  });

  testWidgets('Keeps open items above completed ones in a compact text list', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    store.items.addAll([
      (name: 'Milk', status: ShoppingItemStatus.confirmed, quantity: 2, unit: 'l', department: null, note: ''),
      (name: 'Bread', status: ShoppingItemStatus.visible, quantity: 1, unit: '', department: null, note: ''),
    ]);
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(find.text('Bread')).dy,
        lessThan(tester.getTopLeft(find.text('Milk')).dy));
    expect(find.text('To buy · 1'), findsOneWidget);
    expect(find.text('Completed · 1'), findsOneWidget);
    expect(find.text('2 l'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.tap(checkboxFor('Bread'));
    await tester.pumpAndSettle();
    expect(find.text('All items checked off.'), findsOneWidget);
    expect(find.text('Completed · 2'), findsOneWidget);
    expect(store.items.every((item) => item.status == ShoppingItemStatus.confirmed), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Offers text-only history on focus without requiring typing', (tester) async {
    store.items.add((
      name: 'Milk', status: ShoppingItemStatus.hidden, quantity: 2, unit: 'l', department: null, note: '',
    ));
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    expect(find.text('Milk'), findsNothing);
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(find.text('Previously purchased'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('history:Milk')));
    await confirmItem(tester);
    expect(itemRow('Milk'), findsOneWidget);
    expect(find.text('2 l'), findsOneWidget);
    expect(store.items.single.status, ShoppingItemStatus.visible);
  });

  testWidgets('Keeps input focused for consecutive keyboard submissions', (tester) async {
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Milk');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await confirmItem(tester);
    expect(tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus, isTrue);
    await tester.enterText(find.byType(TextField), 'Bread');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await confirmItem(tester);
    expect(store.items.map((item) => item.name), ['Milk', 'Bread']);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
  });

  testWidgets('Keeps the composer and history usable across theme changes',
      (tester) async {
    final dispatcher = binding.platformDispatcher;
    dispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    store.items.add((
      name: 'Milk',
      status: ShoppingItemStatus.hidden,
      quantity: 2,
      unit: 'l',
      department: 'dairy',
      note: '',
    ));
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();

    final input = find.byType(TextField);
    await tester.enterText(input, 'milk');
    await tester.pumpAndSettle();
    final history = find.byKey(const ValueKey('history:Milk'));
    final catalog = find.byKey(const ValueKey('catalog:atlas:milk-chocolate'));
    expect(Theme.of(tester.element(input)).brightness, Brightness.light);
    expect(history, findsOneWidget);
    expect(catalog, findsOneWidget);
    expect(tester.getTopLeft(history).dy, lessThan(tester.getTopLeft(catalog).dy));

    dispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(input)).brightness, Brightness.dark);
    expect(tester.widget<TextField>(input).controller!.text, 'milk');
    expect(tester.widget<TextField>(input).focusNode!.hasFocus, isTrue);
    await tester.tap(history);
    await confirmItem(tester);
    expect(itemRow('Milk'), findsOneWidget);
    expect(find.text('2 l'), findsOneWidget);
    expect(store.items.single.status, ShoppingItemStatus.visible);
    expect(store.items.single.quantity, 2);
    expect(store.items.single.unit, 'l');
    expect(store.items.single.department, 'dairy');
  });

  testWidgets('Can retry an item write with the keyboard and error visible', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    final input = find.byType(TextField);
    final addButton = find.widgetWithText(FilledButton, 'Add');
    await tester.enterText(input, 'Milk');
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    await tester.pumpAndSettle();
    expect(tester.getRect(input).bottom, lessThanOrEqualTo(390));
    expect(tester.widget<FilledButton>(addButton).onPressed, isNotNull);

    store.failWrites = true;
    await tester.tap(addButton);
    await confirmItem(tester);
    expect(store.items, isEmpty);
    expect(tester.widget<TextField>(input).controller!.text, 'Milk');
    final error = find.byType(SnackBar);
    expect(error, findsOneWidget);
    expect(tester.getRect(error).bottom,
        lessThanOrEqualTo(tester.getRect(addButton).top));

    store.failWrites = false;
    await tester.tap(addButton);
    await confirmItem(tester);
    expect(store.items.single.name, 'Milk');
    expect(tester.widget<TextField>(input).controller!.text, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Resolves preferred locales and responds to system language changes', (tester) async {
    binding.platformDispatcher.localesTestValue = const [
      Locale('fr', 'FR'),
      Locale('de', 'AT'),
      Locale('en', 'US'),
    ];
    await tester.pumpWidget(KeksApp(store: store));
    await tester.pumpAndSettle();
    expect(find.text('Einkaufsliste'), findsOneWidget);

    binding.platformDispatcher.localesTestValue = const [Locale('fr', 'FR')];
    await tester.pumpAndSettle();
    expect(find.text('Shopping list'), findsOneWidget);
    expect(find.text('Add item'), findsOneWidget);
  });
}
