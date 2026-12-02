import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:keks/shopping_list_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('Persists items and checked state across database reopen', () async {
    final directory = await Directory.systemTemp.createTemp('keks_test_');
    addTearDown(() => directory.delete(recursive: true));
    final path = directory.uri.resolve('keks.db').toFilePath();

    final first = ShoppingListStore(databaseFactoryFfi, path);
    addTearDown(first.close);
    final milk = await first.addItem('  Milk  ');
    final bread = await first.addItem("Baker's bread");
    await first.setChecked(milk.id, true);
    await first.close();

    final reopened = ShoppingListStore(databaseFactoryFfi, path);
    addTearDown(reopened.close);
    expect(await reopened.loadItems(), [
      (id: milk.id, name: 'Milk', checked: true),
      bread,
    ]);

    await reopened.setChecked(milk.id, false);
    expect((await reopened.loadItems()).first.checked, isFalse);
  });

  test('Rejects blank items and updates of missing IDs', () async {
    final store = ShoppingListStore(databaseFactoryFfi, inMemoryDatabasePath);
    addTearDown(store.close);
    await expectLater(store.addItem('  \t '), throwsArgumentError);
    await expectLater(store.setChecked(999, true), throwsStateError);
    expect(await store.loadItems(), isEmpty);
  });
}
