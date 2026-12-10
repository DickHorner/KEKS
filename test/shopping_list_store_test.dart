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
    await first.setQuantity(id, 'Milk', 2, ' l ');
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
    expect(confirmed['quantity'], 2);
    expect(confirmed['unit'], 'l');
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
      (name: 'Milk', status: ShoppingItemStatus.confirmed, quantity: 2, unit: 'l', department: null, note: ''),
      bread,
    ]);

    final reopenedDb = await databaseFactoryFfi.openDatabase(path);
    expect((await reopenedDb.query(
      'shopping_lists', where: 'uuid = ?', whereArgs: [id],
    )).single, listBefore);
    await reopened.clearConfirmed(id);
    expect(await reopened.loadItems(id), [
      (name: 'Milk', status: ShoppingItemStatus.hidden, quantity: 2, unit: 'l', department: null, note: ''),
      bread,
    ]);
    await reopened.close();

    final withHistory = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(withHistory.close);
    expect(await withHistory.loadItems(id), [
      (name: 'Milk', status: ShoppingItemStatus.hidden, quantity: 2, unit: 'l', department: null, note: ''),
      bread,
    ]);
    expect(await withHistory.loadItems(otherList.uuid), [screws]);
    final historyDb = await databaseFactoryFfi.openDatabase(path);
    final restored = await withHistory.addItem(id, 'Milk');
    expect(restored, (
      name: 'Milk', status: ShoppingItemStatus.visible, quantity: 2, unit: 'l', department: null, note: '',
    ));
    final reactivated = (await historyDb.query(
      'shopping_items', where: 'name = ?', whereArgs: ['Milk'],
    )).single;
    expect(reactivated['last_confirmed'], confirmed['last_confirmed']);
    expect(await withHistory.loadItems(id), [
      (name: 'Milk', status: ShoppingItemStatus.visible, quantity: 2, unit: 'l', department: null, note: ''),
      bread,
    ]);
  });

  test('Persists department corrections through cleanup and reopen', () async {
    final directory = await Directory.systemTemp.createTemp('keks_department_');
    addTearDown(() => directory.delete(recursive: true));
    final path = directory.uri.resolve('keks.db').toFilePath();
    final first = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(first.close);
    final id = (await first.loadLists()).single.uuid;
    final other = (await first.createList('Other')).uuid;
    await first.addItem(id, 'Zange', department: 'non_food');
    await first.addItem(other, 'Zange', department: 'non_food');
    await first.setQuantity(id, 'Zange', 2, 'piece', department: 'household', note: '');
    await first.setStatus(id, 'Zange', ShoppingItemStatus.confirmed);
    await first.clearConfirmed(id);
    await first.close();

    final reopened = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(reopened.close);
    final restored = await reopened.addItem(id, 'Zange', department: 'non_food');
    expect(restored, (name: 'Zange', status: ShoppingItemStatus.visible,
        quantity: 2, unit: 'piece', department: 'household', note: ''));
    expect((await reopened.loadItems(other)).single.department, 'non_food');
    await expectLater(reopened.addItem(id, 'Unknown', department: 'bad'), throwsArgumentError);
    await reopened.setQuantity(id, 'Zange', 3, 'pack');
    final corrected = (name: 'Zange', status: ShoppingItemStatus.visible,
        quantity: 3, unit: 'pack', department: 'household', note: '');
    expect((await reopened.loadItems(id)).single, corrected);
    await expectLater(
      reopened.setQuantity(id, 'Zange', 4, 'g', department: 'bad'),
      throwsArgumentError,
    );
    expect((await reopened.loadItems(id)).single, corrected);
    await reopened.setQuantity(id, 'Zange', 3, 'pack', department: 'other', note: '');
    expect((await reopened.loadItems(id)).single.department, 'other');
    expect(await reopened.addItem(id, 'Zange'), (
      name: 'Zange', status: ShoppingItemStatus.visible,
      quantity: 3, unit: 'pack', department: 'other', note: '',
    ));
    final unknown = await reopened.addItem(id, 'Unlisted item');
    expect(unknown.department, isNull);
    await reopened.setQuantity(id, unknown.name, 2, 'piece');
    expect((await reopened.loadItems(id)).last.department, isNull);
    expect((await reopened.loadItems(other)).single.department, 'non_food');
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
    await store.setQuantity(first.uuid, 'Milk', 3, 'pack');
    await store.setStatus(first.uuid, 'Milk', ShoppingItemStatus.confirmed);
    expect(await store.loadItems(first.uuid), [
      (name: 'Milk', status: ShoppingItemStatus.confirmed, quantity: 3, unit: 'pack', department: null, note: ''),
    ]);
    expect(await store.loadItems(second.uuid), [milk]);

    final bread = await store.addItem(first.uuid, 'Bread');
    await store.clearConfirmed(first.uuid);
    await store.clearConfirmed(first.uuid);
    expect(await store.loadItems(first.uuid), [
      (name: 'Milk', status: ShoppingItemStatus.hidden, quantity: 3, unit: 'pack', department: null, note: ''),
      bread,
    ]);
    expect(await store.loadItems(second.uuid), [milk]);

    await expectLater(store.addItem('unknown-list', 'Bread'), throwsException);
    await expectLater(
      store.setStatus(second.uuid, 'Bread', ShoppingItemStatus.confirmed),
      throwsStateError,
    );
    expect(await store.loadItems(second.uuid), [milk]);
    await expectLater(store.setQuantity(second.uuid, 'Milk', 0, 'g'), throwsArgumentError);
    await expectLater(store.setQuantity(second.uuid, 'Milk', -1, 'g'), throwsArgumentError);
    await expectLater(store.setQuantity(second.uuid, 'Missing', 2, 'g'), throwsStateError);
    expect(await store.loadItems(second.uuid), [milk]);
  });

  test('Keeps unspecified and explicit integer quantities across reopen', () async {
    final directory = await Directory.systemTemp.createTemp('keks_amount_');
    addTearDown(() => directory.delete(recursive: true));
    final path = directory.uri.resolve('keks.db').toFilePath();
    final first = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(first.close);
    final id = (await first.loadLists()).single.uuid;
    final unspecified = await first.addItem(id, 'Milk');
    expect(unspecified.quantity, isNull);
    expect(unspecified.unit, isEmpty);
    await first.setQuantity(id, 'Milk', null, 'l');
    await first.addItem(id, 'Apple');
    await first.setQuantity(id, 'Apple', 1, '');
    await first.setStatus(id, 'Milk', ShoppingItemStatus.confirmed);
    await first.clearConfirmed(id);
    await first.close();

    final reopened = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(reopened.close);
    expect(await reopened.addItem(id, 'Milk'), (
      name: 'Milk', status: ShoppingItemStatus.visible,
      quantity: null, unit: 'l', department: null, note: '',
    ));
    expect((await reopened.loadItems(id)).last.quantity, 1);
    await reopened.setQuantity(id, 'Apple', null, '');
    expect((await reopened.loadItems(id)).last.quantity, isNull);
    expect((await reopened.loadItems(id)).last.unit, isEmpty);
  });

  for (final oldVersion in [1, 2, 3, 4, 5]) {
    test('Migrates a version $oldVersion database without losing list or item data', () async {
      final directory = await Directory.systemTemp.createTemp('keks_migration_');
      addTearDown(() => directory.delete(recursive: true));
      final path = directory.uri.resolve('keks.db').toFilePath();
      final db = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: oldVersion,
          onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
          onCreate: (db, version) async {
            await db.execute('''
            CREATE TABLE shopping_lists (
              uuid TEXT NOT NULL PRIMARY KEY,
              title TEXT NOT NULL,
              timestamp INTEGER NOT NULL
            )
            ''');
            await db.execute('''
            CREATE TABLE shopping_items (
              list_uuid TEXT NOT NULL REFERENCES shopping_lists(uuid)
                ON DELETE CASCADE,
              name TEXT NOT NULL CHECK(length(trim(name)) > 0),
              status TEXT NOT NULL CHECK(status IN ('visible', 'confirmed', 'hidden')),
              quantity INTEGER NOT NULL DEFAULT 1 CHECK(quantity > 0),
              ${oldVersion >= 2 ? "unit TEXT NOT NULL DEFAULT ''," : ''}
              ${oldVersion >= 3 ? 'department TEXT,' : ''}
              ${oldVersion >= 4 ? 'quantity_set INTEGER NOT NULL DEFAULT 1 CHECK(quantity_set IN (0, 1)),' : ''}
              ${oldVersion >= 5 ? "note TEXT NOT NULL DEFAULT ''," : ''}
              locale TEXT,
              last_confirmed INTEGER,
              timestamp INTEGER NOT NULL,
              PRIMARY KEY (list_uuid, name)
            )
            ''');
          },
        ),
      );
      final listRow = {'uuid': 'old-list', 'title': 'Groceries', 'timestamp': 100};
      final secondListRow = {'uuid': 'second-list', 'title': 'Pantry', 'timestamp': 110};
      final itemRow = {
        'list_uuid': 'old-list',
        'name': 'Rice',
        'status': 'hidden',
        'quantity': 500,
        if (oldVersion >= 2) 'unit': 'g',
        if (oldVersion >= 3) 'department': 'household',
        if (oldVersion >= 5) 'note': 'Legacy note',
        'locale': 'de',
        'last_confirmed': 200,
        'timestamp': 300,
      };
      final legacyOneRow = {
        ...itemRow, 'name': 'Legacy one', 'status': 'visible', 'quantity': 1,
        if (oldVersion >= 2) 'unit': '',
      };
      final secondRiceRow = {
        ...itemRow, 'list_uuid': 'second-list', 'status': 'confirmed', 'quantity': 2,
        if (oldVersion >= 2) 'unit': 'pack',
        'locale': 'en', 'last_confirmed': 210, 'timestamp': 310,
      };
      try {
        await db.insert('shopping_lists', listRow);
        await db.insert('shopping_lists', secondListRow);
        await db.insert('shopping_items', itemRow);
        await db.insert('shopping_items', legacyOneRow);
        await db.insert('shopping_items', secondRiceRow);
      } finally {
        await db.close();
      }

      final store = LocalShoppingListStore(databaseFactoryFfi, path);
      addTearDown(store.close);
      final oldUnit = oldVersion >= 2 ? 'g' : '';
      final oldDepartment = oldVersion >= 3 ? 'household' : null;
      final oldNote = oldVersion >= 5 ? 'Legacy note' : '';
      final lists = [
        (uuid: 'old-list', title: 'Groceries'),
        (uuid: 'second-list', title: 'Pantry'),
      ];
      final legacyOne = (name: 'Legacy one', status: ShoppingItemStatus.visible,
          quantity: 1, unit: '', department: oldDepartment, note: oldNote);
      final secondUnit = oldVersion >= 2 ? 'pack' : '';
      final secondRice = (name: 'Rice', status: ShoppingItemStatus.confirmed,
          quantity: 2, unit: secondUnit, department: oldDepartment, note: oldNote);
      expect(await store.loadLists(), lists);
      expect(await store.selectedListId(), isNull);
      expect(await store.tripHistory('old-list'), isEmpty);
      expect(await store.loadItems('old-list'), [
        (name: 'Rice', status: ShoppingItemStatus.hidden, quantity: 500, unit: oldUnit, department: oldDepartment, note: oldNote),
        legacyOne,
      ]);
      expect(await store.loadItems('second-list'), [secondRice]);
      final migrated = await databaseFactoryFfi.openDatabase(path);
      expect(await migrated.getVersion(), 6);
      expect(await migrated.query('shopping_lists', orderBy: 'rowid'), [
        listRow,
        secondListRow,
      ]);
      expect(await migrated.query('shopping_items', orderBy: 'rowid'), [
        {...itemRow, 'unit': oldUnit, 'department': oldDepartment, 'quantity_set': 1, 'note': oldNote},
        {...legacyOneRow, 'unit': '', 'department': oldDepartment, 'quantity_set': 1, 'note': oldNote},
        {...secondRiceRow, 'unit': secondUnit, 'department': oldDepartment, 'quantity_set': 1, 'note': oldNote},
      ]);
      expect(await store.addItem('old-list', 'Rice'), (
        name: 'Rice', status: ShoppingItemStatus.visible, quantity: 500, unit: oldUnit, department: oldDepartment, note: oldNote,
      ));
      await store.setQuantity(
        'old-list', 'Rice', 625, 'g', department: 'other', note: '  For risotto  ',
      );
      await store.setQuantity('old-list', 'Rice', 750, 'g');
      await store.close();

      final reopened = LocalShoppingListStore(databaseFactoryFfi, path);
      addTearDown(reopened.close);
      expect(await reopened.loadLists(), lists);
      expect(await reopened.loadItems('old-list'), [
        (name: 'Rice', status: ShoppingItemStatus.visible, quantity: 750, unit: 'g', department: 'other', note: 'For risotto'),
        legacyOne,
      ]);
      expect(await reopened.loadItems('second-list'), [secondRice]);
      await reopened.setQuantity('old-list', 'Rice', 750, 'g', note: '');
      expect((await reopened.loadItems('old-list')).first.note, isEmpty);
    });
  }
}
