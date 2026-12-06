import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:keks/shopping_list_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('Persists list identity and item status across database reopen', () async {
    final directory = await Directory.systemTemp.createTemp('keks_test_');
    addTearDown(() => directory.delete(recursive: true));
    final path = directory.uri.resolve('keks.db').toFilePath();

    final first = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(first.close);
    final defaultList = (await first.loadLists()).single;
    final id = defaultList.uuid;
    await first.addItem(id, '  Milk  ');
    final bread = await first.addItem(id, "Baker's bread");
    await first.setStatus(id, 'Milk', ShoppingItemStatus.confirmed);
    final db = await databaseFactoryFfi.openDatabase(path);
    final listBefore = (await db.query('shopping_lists')).single;
    expect(id, matches(RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    )));
    final confirmed = (await db.query(
      'shopping_items', where: 'name = ?', whereArgs: ['Milk'],
    )).single;
    expect(confirmed['last_confirmed'], isA<int>());
    expect(confirmed['quantity'], 1);
    expect(confirmed['list_uuid'], id);
    final otherList = await first.createList(' Hardware ');
    final screws = await first.addItem(otherList.uuid, 'Screws');
    await first.close();

    final reopened = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(reopened.close);
    expect(await reopened.loadLists(), [defaultList, otherList]);
    expect(otherList.title, 'Hardware');
    expect(await reopened.loadItems(otherList.uuid), [screws]);
    expect(await reopened.loadItems(id), [
      (name: 'Milk', status: ShoppingItemStatus.confirmed),
      bread,
    ]);

    final reopenedDb = await databaseFactoryFfi.openDatabase(path);
    expect((await reopenedDb.query(
      'shopping_lists', where: 'uuid = ?', whereArgs: [id],
    )).single, listBefore);
    await reopened.clearConfirmed(id);
    expect(await reopened.loadItems(id), [
      (name: 'Milk', status: ShoppingItemStatus.hidden),
      bread,
    ]);
    await reopened.close();

    final withHistory = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(withHistory.close);
    expect(await withHistory.loadItems(id), [
      (name: 'Milk', status: ShoppingItemStatus.hidden),
      bread,
    ]);
    expect(await withHistory.loadItems(otherList.uuid), [screws]);
    final historyDb = await databaseFactoryFfi.openDatabase(path);
    await withHistory.addItem(id, 'Milk');
    final reactivated = (await historyDb.query(
      'shopping_items', where: 'name = ?', whereArgs: ['Milk'],
    )).single;
    expect(reactivated['last_confirmed'], confirmed['last_confirmed']);
    expect(await withHistory.loadItems(id), [
      (name: 'Milk', status: ShoppingItemStatus.visible),
      bread,
    ]);
  });

  test('Rejects blank items and missing names; duplicate add is idempotent', () async {
    final store = LocalShoppingListStore(databaseFactoryFfi, inMemoryDatabasePath);
    addTearDown(store.close);
    final id = (await store.loadLists()).single.uuid;
    await expectLater(store.addItem(id, '  \t '), throwsArgumentError);
    await expectLater(
      store.setStatus(id, 'Missing', ShoppingItemStatus.confirmed),
      throwsStateError,
    );
    expect(await store.loadItems(id), isEmpty);
    final milk = await store.addItem(id, 'Milk');
    expect(await store.addItem(id, ' Milk '), milk);
    expect(await store.loadItems(id), [milk]);
    await store.setStatus(id, 'Milk', ShoppingItemStatus.confirmed);
    expect(await store.addItem(id, 'Milk'), milk);
    expect(await store.loadItems(id), [milk]);
  });

  test('Keeps identical names independent across lists', () async {
    final store = LocalShoppingListStore(databaseFactoryFfi, inMemoryDatabasePath);
    addTearDown(store.close);
    final first = (await store.loadLists()).single;
    await expectLater(store.createList('  '), throwsArgumentError);
    final second = await store.createList('Another list');
    expect(second.uuid, isNot(first.uuid));
    expect(await store.loadLists(), [first, second]);

    final milk = await store.addItem(first.uuid, 'Milk');
    expect(await store.loadItems(second.uuid), isEmpty);
    await store.addItem(second.uuid, 'Milk');
    await store.setStatus(first.uuid, 'Milk', ShoppingItemStatus.confirmed);
    expect(await store.loadItems(first.uuid), [
      (name: 'Milk', status: ShoppingItemStatus.confirmed),
    ]);
    expect(await store.loadItems(second.uuid), [milk]);

    final bread = await store.addItem(first.uuid, 'Bread');
    await store.clearConfirmed(first.uuid);
    await store.clearConfirmed(first.uuid);
    expect(await store.loadItems(first.uuid), [
      (name: 'Milk', status: ShoppingItemStatus.hidden),
      bread,
    ]);
    expect(await store.loadItems(second.uuid), [milk]);

    await expectLater(store.addItem('unknown-list', 'Bread'), throwsException);
    await expectLater(
      store.setStatus(second.uuid, 'Bread', ShoppingItemStatus.confirmed),
      throwsStateError,
    );
    expect(await store.loadItems(second.uuid), [milk]);
  });
}
