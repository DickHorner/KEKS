import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:keks/shopping_list_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test(
    'Persists selections, separate active trips and archived item details',
    () async {
      final directory = await Directory.systemTemp.createTemp('keks_trips_');
      addTearDown(() => directory.delete(recursive: true));
      final path = directory.uri.resolve('keks.db').toFilePath();
      final store = LocalShoppingListStore(databaseFactoryFfi, path);
      addTearDown(store.close);
      final groceries = (await store.loadLists()).single.uuid;
      final hardware = (await store.createList('Hardware')).uuid;
      expect(await store.selectedListId(), hardware);
      await store.addItem(hardware, 'Milk');
      await store.addItem(groceries, 'Milk');
      await store.setQuantity(
        groceries,
        'Milk',
        2,
        'bottle',
        department: 'dairy',
        note: 'Whole',
      );
      await store.addItem(groceries, 'Rice');
      await store.addItem(groceries, 'Bread');
      await store.addItem(groceries, 'Flour');
      final other = await store.startTrip(hardware);
      final first = await store.startTrip(groceries);
      expect(other.trip.id, isNot(first.trip.id));

      final soldOut = await store.recordOutcome(
        first.trip.id,
        'Milk',
        ShoppingOutcome.soldOut,
      );
      expect(soldOut.pending.map((item) => item.name), [
        'Rice',
        'Bread',
        'Flour',
      ]);
      await store.recordOutcome(
        first.trip.id,
        'Rice',
        ShoppingOutcome.notFound,
      );
      await store.recordOutcome(first.trip.id, 'Bread', ShoppingOutcome.bought);
      final undone = await store.undoOutcome(first.trip.id);
      expect(undone.pending.map((item) => item.name), ['Bread', 'Flour']);
      expect(
        (await store.loadItems(groceries))[2].status,
        ShoppingItemStatus.visible,
      );
      await store.recordOutcome(first.trip.id, 'Bread', ShoppingOutcome.bought);
      await store.close();

      final reopened = LocalShoppingListStore(databaseFactoryFfi, path);
      addTearDown(reopened.close);
      expect(await reopened.selectedListId(), groceries);
      expect((await reopened.startTrip(groceries)).trip, first.trip);
      expect(
        (await reopened.startTrip(groceries)).pending.single.name,
        'Flour',
      );
      await reopened.finishTrip(first.trip.id);
      final archived = (await reopened.tripHistory(groceries)).single;
      await reopened.finishTrip(first.trip.id);
      expect((await reopened.tripHistory(groceries)).single, archived);
      expect(archived.finishedAt, isNotNull);
      expect(await reopened.tripHistory(hardware), isEmpty);
      expect((await reopened.startTrip(hardware)).trip.id, other.trip.id);
      expect(
        (await reopened.loadItems(hardware)).single.status,
        ShoppingItemStatus.visible,
      );

      final another = await reopened.startTrip(groceries);
      expect(another.pending.map((item) => item.name), [
        'Milk',
        'Rice',
        'Flour',
      ]);
      await reopened.setQuantity(
        groceries,
        'Milk',
        null,
        '',
        department: 'other',
        note: 'Changed',
      );
      await reopened.recordOutcome(
        another.trip.id,
        'Milk',
        ShoppingOutcome.bought,
      );
      await reopened.finishTrip(another.trip.id);
      expect(
        (await reopened.loadItems(groceries)).first.status,
        ShoppingItemStatus.confirmed,
      );
      final original = await reopened.tripEntries(first.trip.id);
      expect(original.map((entry) => entry.outcome), [
        ShoppingOutcome.soldOut,
        ShoppingOutcome.notFound,
        ShoppingOutcome.bought,
      ]);
      expect(original.first.item.quantity, 2);
      expect(original.first.item.unit, 'bottle');
      expect(original.first.item.department, 'dairy');
      expect(original.first.item.note, 'Whole');
      expect(original[1].item.quantity, isNull);
      expect(
        (await reopened.tripEntries(another.trip.id)).single.outcome,
        ShoppingOutcome.bought,
      );
      expect((await reopened.tripHistory(groceries)).map((trip) => trip.id), [
        another.trip.id,
        first.trip.id,
      ]);
    },
  );

  test(
    'Rolls back failed writes and allows retry without duplicate outcomes',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'keks_trip_failure_',
      );
      addTearDown(() => directory.delete(recursive: true));
      final path = directory.uri.resolve('keks.db').toFilePath();
      final store = LocalShoppingListStore(databaseFactoryFfi, path);
      addTearDown(store.close);
      final groceries = (await store.loadLists()).single.uuid;
      final hardware = (await store.createList('Hardware')).uuid;
      await expectLater(
        store.selectList('missing'),
        throwsA(isA<DatabaseException>()),
      );
      expect(await store.selectedListId(), hardware);
      await store.selectList(groceries);
      await store.addItem(groceries, 'Milk');
      final trip = await store.startTrip(groceries);
      final db = await databaseFactoryFfi.openDatabase(path);
      await db.execute("""
      CREATE TRIGGER reject_status BEFORE UPDATE OF status ON shopping_items
      BEGIN SELECT RAISE(ABORT, 'fixture write failure'); END
    """);
      await expectLater(
        store.recordOutcome(trip.trip.id, 'Milk', ShoppingOutcome.bought),
        throwsA(isA<DatabaseException>()),
      );
      expect((await store.startTrip(groceries)).pending.single.name, 'Milk');
      expect(await store.tripEntries(trip.trip.id), isEmpty);
      expect(
        (await store.loadItems(groceries)).single.status,
        ShoppingItemStatus.visible,
      );
      await db.execute('DROP TRIGGER reject_status');
      await Future.wait([
        store.recordOutcome(trip.trip.id, 'Milk', ShoppingOutcome.bought),
        store.recordOutcome(trip.trip.id, 'Milk', ShoppingOutcome.bought),
      ]);
      expect(await store.tripEntries(trip.trip.id), hasLength(1));
      expect(
        (await store.undoOutcome(trip.trip.id)).pending.single.name,
        'Milk',
      );
      expect(
        (await db.query('shopping_items')).single['last_confirmed'],
        isNull,
      );
      await store.finishTrip(trip.trip.id);
      await expectLater(
        store.recordOutcome(trip.trip.id, 'Milk', ShoppingOutcome.bought),
        throwsStateError,
      );
    },
  );
}
