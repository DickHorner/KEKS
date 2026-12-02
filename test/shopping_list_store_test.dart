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
    await first.addItem('  Milk  ');
    final bread = await first.addItem("Baker's bread");
    await first.setStatus('Milk', ShoppingItemStatus.confirmed);
    final db = await databaseFactoryFfi.openDatabase(path);
    final listBefore = (await db.query('shopping_lists')).single;
    final id = listBefore['uuid'] as String;
    expect(id, matches(RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    )));
    final confirmed = (await db.query(
      'shopping_items', where: 'name = ?', whereArgs: ['Milk'],
    )).single;
    expect(confirmed['last_confirmed'], isA<int>());
    expect(confirmed['quantity'], 1);
    expect(confirmed['list_uuid'], id);
    await first.close();

    final reopened = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(reopened.close);
    expect(await reopened.loadItems(), [
      (name: 'Milk', status: ShoppingItemStatus.confirmed),
      bread,
    ]);

    final reopenedDb = await databaseFactoryFfi.openDatabase(path);
    expect((await reopenedDb.query('shopping_lists')).single, listBefore);
    await reopened.setStatus('Milk', ShoppingItemStatus.hidden);
    expect(await reopened.loadItems(), [bread]);
    await reopened.addItem('Milk');
    final reactivated = (await reopenedDb.query(
      'shopping_items', where: 'name = ?', whereArgs: ['Milk'],
    )).single;
    expect(reactivated['last_confirmed'], confirmed['last_confirmed']);
    expect(await reopened.loadItems(), [
      (name: 'Milk', status: ShoppingItemStatus.visible),
      bread,
    ]);
  });

  test('Rejects blank items and missing names; duplicate add is idempotent', () async {
    final store = LocalShoppingListStore(databaseFactoryFfi, inMemoryDatabasePath);
    addTearDown(store.close);
    await expectLater(store.addItem('  \t '), throwsArgumentError);
    await expectLater(
      store.setStatus('Missing', ShoppingItemStatus.confirmed),
      throwsStateError,
    );
    expect(await store.loadItems(), isEmpty);
    final milk = await store.addItem('Milk');
    expect(await store.addItem(' Milk '), milk);
    expect(await store.loadItems(), [milk]);
    await store.setStatus('Milk', ShoppingItemStatus.confirmed);
    expect(await store.addItem('Milk'), milk);
    expect(await store.loadItems(), [milk]);
  });
}
