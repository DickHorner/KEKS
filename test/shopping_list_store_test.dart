import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:keks/shopping_catalog.dart';
import 'package:keks/shopping_list_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('Saves an article with its details atomically and preserves history', () async {
    final store = LocalShoppingListStore(databaseFactoryFfi, inMemoryDatabasePath);
    addTearDown(store.close);
    final id = (await store.loadLists()).single.uuid;
    await expectLater(store.addItem(
      id, 'Rice', department: 'grains',
      details: (quantity: 0, unit: 'g', note: ''),
    ), throwsArgumentError);
    expect(await store.loadItems(id), isEmpty);

    final planned = await store.addItem(
      id, ' Rice ', department: 'grains',
      details: (quantity: 500, unit: ' g ', note: ' Basmati '),
    );
    expect(planned, (
      name: 'Rice', status: ShoppingItemStatus.visible, quantity: 500,
      unit: 'g', department: 'grains', note: 'Basmati',
    ));
    expect(await store.loadItems(id), [planned]);
    await store.setStatus(id, 'Rice', ShoppingItemStatus.confirmed);
    await store.clearConfirmed(id);
    final restored = await store.addItem(
      id, 'Rice', department: 'grains',
      details: (quantity: 2, unit: 'pack', note: 'Basmati'),
    );
    expect(restored, (
      name: 'Rice', status: ShoppingItemStatus.visible, quantity: 2,
      unit: 'pack', department: 'grains', note: 'Basmati',
    ));
    expect(await store.loadItems(id), [restored]);
    await expectLater(store.addItem(
      id, 'Rice', department: 'unknown',
      details: (quantity: 1, unit: 'piece', note: ''),
    ), throwsArgumentError);
    expect(await store.loadItems(id), [restored]);
  });

  test('Migrates v10, preserves trashed list data across reopen, and purges only trashed rows', () async {
    final directory = await Directory.systemTemp.createTemp('keks_trash_');
    addTearDown(() => directory.delete(recursive: true));
    final path = directory.uri.resolve('keks.db').toFilePath();
    final first = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(first.close);
    final list = (await first.loadLists()).single;
    final keep = await first.createList('Keep');
    final keptItem = await first.addItem(keep.uuid, 'Bread');
    const ItemPlacement placement = (conceptId: 'fixture', areas: {'general': 'other'});
    await first.addItem(list.uuid, 'Milk',
      details: (quantity: 2, unit: 'l', note: 'Whole'), placement: placement);
    final trip = await first.startTrip(list.uuid);
    await expectLater(first.trashList(list.uuid), throwsStateError);
    expect(await first.loadTrashedLists(), isEmpty);
    await first.recordOutcome(trip.trip.id, 'Milk', ShoppingOutcome.bought);
    await first.finishTrip(trip.trip.id);
    final items = await first.loadItems(list.uuid);
    final entries = await first.tripEntries(trip.trip.id);
    await first.close();

    final legacy = await databaseFactoryFfi.openDatabase(path);
    await legacy.execute('ALTER TABLE shopping_lists DROP COLUMN trashed_at');
    await legacy.setVersion(10);
    await legacy.close();

    final store = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(store.close);
    expect(await store.loadLists(), [list, keep]);
    expect(await store.loadTrashedLists(), isEmpty);
    await store.trashList(list.uuid);
    expect(await store.selectedListId(), keep.uuid);
    expect(await store.loadLists(), [keep]);
    expect(await store.loadTrashedLists(), [list]);
    await expectLater(store.selectList(list.uuid), throwsStateError);
    await expectLater(store.addItem(list.uuid, 'No'), throwsStateError);
    await expectLater(store.startTrip(list.uuid), throwsStateError);
    await store.close();

    final reopened = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(reopened.close);
    expect(await reopened.loadTrashedLists(), [list]);
    await reopened.restoreList(list.uuid);
    expect(await reopened.loadLists(), [list, keep]);
    expect(await reopened.loadItems(list.uuid), items);
    expect(await reopened.tripEntries(trip.trip.id), entries);
    final restoredPlacement = (await reopened.loadItemPlacements(list.uuid))['Milk']!;
    expect(restoredPlacement.conceptId, placement.conceptId);
    expect(restoredPlacement.areas, placement.areas);
    await reopened.emptyTrash();
    expect(await reopened.loadLists(), [list, keep]);
    await reopened.trashList(list.uuid);
    final db = await databaseFactoryFfi.openDatabase(path);
    await db.execute("""
      CREATE TRIGGER reject_purge BEFORE DELETE ON shopping_lists
      BEGIN SELECT RAISE(ABORT, 'fixture purge failure'); END
    """);
    await expectLater(reopened.emptyTrash(), throwsA(isA<DatabaseException>()));
    expect(await reopened.loadTrashedLists(), [list]);
    await db.execute('DROP TRIGGER reject_purge');
    await reopened.emptyTrash();
    expect(await reopened.loadTrashedLists(), isEmpty);
    expect(await reopened.loadLists(), [keep]);
    expect(await reopened.loadItems(keep.uuid), [keptItem]);
    expect(await reopened.tripEntries(trip.trip.id), isEmpty);
    expect(await reopened.loadItemPlacements(list.uuid), isEmpty);
    expect(await db.query('shopping_items', where: 'list_uuid = ?', whereArgs: [list.uuid]), isEmpty);
    expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
  });

  test('Trashes and restores shared references locally, including the last active list', () async {
    final store = LocalShoppingListStore(databaseFactoryFfi, inMemoryDatabasePath);
    addTearDown(store.close);
    final owner = (await store.loadLists()).single;
    await store.addItem(owner.uuid, 'Archived');
    await store.rememberSharedList(localId: owner.uuid,
      remoteId: 'owner_${owner.uuid}', accountUid: 'owner', title: owner.title);
    final guest = await store.rememberSharedList(remoteId: 'other_list',
      accountUid: 'owner', title: 'Guest');
    final refs = await store.loadSharedListReferences();
    await store.selectSharedList(owner.uuid);
    await store.trashList(owner.uuid);
    expect(await store.selectedListId(), guest.uuid);
    await store.trashList(guest.uuid);
    expect(await store.selectedListId(), isNull);
    expect(await store.loadLists(), isEmpty);
    expect(await store.loadTrashedLists(), [owner, guest]);
    expect(await store.loadSharedListReferences(), refs);
    await expectLater(store.selectSharedList(owner.uuid), throwsStateError);
    await expectLater(store.loadItems(owner.uuid), throwsStateError);
    await store.restoreList(owner.uuid);
    expect(await store.loadLists(), [owner]);
    await expectLater(store.loadItems(owner.uuid), throwsStateError);
    expect(await store.rememberSharedList(remoteId: 'other_list',
      accountUid: 'owner', title: 'Guest'), guest);
    expect(await store.loadLists(), [owner, guest]);
    await store.trashList(guest.uuid);
    await store.emptyTrash();
    expect(await store.loadSharedListReferences(), refs.where((ref) => ref.localId == owner.uuid).toList());
    expect(await store.loadLists(), [owner]);
    await store.trashList(owner.uuid);
    await store.emptyTrash();
    expect(await store.loadLists(), isEmpty);
    expect(await store.loadSharedListReferences(), isEmpty);
    expect(await store.loadTrashedLists(), isEmpty);
    final replacement = await store.createList('New');
    expect(await store.loadLists(), [replacement]);
  });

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

  test('Migrates v6 and remembers shared identities without copying items', () async {
    final directory = await Directory.systemTemp.createTemp('keks_sharing_');
    addTearDown(() => directory.delete(recursive: true));
    final path = directory.uri.resolve('keks.db').toFilePath();
    final first = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(first.close);
    final owner = (await first.loadLists()).single;
    await first.addItem(owner.uuid, 'Milk');
    await first.setQuantity(owner.uuid, 'Milk', 2, 'l', note: 'Original');
    final privateList = await first.createList('Private');
    final privateItem = await first.addItem(privateList.uuid, 'Bread');
    final trip = await first.startTrip(owner.uuid);
    await first.recordOutcome(trip.trip.id, 'Milk', ShoppingOutcome.bought);
    await first.finishTrip(trip.trip.id);
    await first.selectList(privateList.uuid);
    final originalTrips = await first.tripHistory(owner.uuid);
    final originalEntries = await first.tripEntries(trip.trip.id);
    await first.close();

    // v7 adds only the reference table. Recreate the exact v6 schema and
    // verify the migration leaves all prior tables and data unchanged.
    final legacy = await databaseFactoryFfi.openDatabase(path);
    await legacy.execute('DROP TABLE shopping_item_placements');
    await legacy.execute('ALTER TABLE shopping_lists DROP COLUMN profile');
    await legacy.execute('DROP TABLE shopping_catalog_corrections');
    await legacy.execute('DROP TABLE shopping_shared_lists');
    await legacy.execute('ALTER TABLE shopping_lists DROP COLUMN trashed_at');
    await legacy.setVersion(6);
    final tables = [
      'shopping_lists', 'shopping_items', 'shopping_selection',
      'shopping_trips', 'shopping_trip_entries',
    ];
    final before = {for (final table in tables) table: await legacy.query(table)};
    await legacy.close();

    final store = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(store.close);
    expect(await store.loadSharedListReferences(), isEmpty);
    final migrated = await databaseFactoryFfi.openDatabase(path);
    expect(await migrated.getVersion(), 11);
    for (final table in tables) {
      final expected = table == 'shopping_lists'
          ? [for (final row in before[table]!) {...row, 'profile': 'general', 'trashed_at': null}]
          : before[table];
      expect(await migrated.query(table), expected, reason: table);
    }
    final remoteId = 'owner_${owner.uuid}';
    final ref = await store.rememberSharedList(
      localId: owner.uuid, remoteId: remoteId, accountUid: 'owner',
      title: 'Do not replace local title',
    );
    expect(ref, owner);
    expect(await store.rememberSharedList(
      localId: owner.uuid, remoteId: remoteId, accountUid: 'owner',
      title: owner.title,
    ), owner);
    final guest = await store.rememberSharedList(
      remoteId: 'other_123', accountUid: 'owner', title: ' Shared ',
    );
    expect(guest.title, 'Shared');
    expect(await store.rememberSharedList(
      remoteId: 'other_123', accountUid: 'owner', title: 'Shared',
    ), guest);
    await expectLater(store.rememberSharedList(
      remoteId: 'other_123', accountUid: 'wrong', title: 'Shared',
    ), throwsStateError);
    await expectLater(store.rememberSharedList(
      localId: privateList.uuid, remoteId: remoteId, accountUid: 'owner',
      title: privateList.title,
    ), throwsArgumentError);
    await expectLater(store.rememberSharedList(
      localId: owner.uuid, remoteId: 'other_account_${owner.uuid}',
      accountUid: 'other_account', title: owner.title,
    ), throwsStateError);
    await expectLater(store.rememberSharedList(
      localId: 'missing', remoteId: 'owner_missing',
      accountUid: 'owner', title: 'Missing',
    ), throwsStateError);
    await expectLater(store.selectSharedList(privateList.uuid), throwsStateError);
    expect(await store.selectedListId(), privateList.uuid);
    await store.selectSharedList(guest.uuid);
    expect(await store.loadLists(), [owner, privateList, guest]);
    await expectLater(store.loadItems(guest.uuid), throwsStateError);
    await expectLater(store.loadItems(owner.uuid), throwsStateError);
    await expectLater(store.selectList(owner.uuid), throwsStateError);
    await expectLater(store.startTrip(owner.uuid), throwsStateError);
    await expectLater(store.addItem(owner.uuid, 'Not local'), throwsStateError);
    await expectLater(store.addItem(guest.uuid, 'Not local'), throwsStateError);
    await expectLater(
      store.setStatus(owner.uuid, 'Milk', ShoppingItemStatus.visible),
      throwsStateError,
    );
    await expectLater(store.setQuantity(owner.uuid, 'Milk', 3, 'l'), throwsStateError);
    await expectLater(store.clearConfirmed(owner.uuid), throwsStateError);
    expect(await migrated.query('shopping_items'), before['shopping_items']);
    expect(await store.tripHistory(owner.uuid), originalTrips);
    expect(await store.tripEntries(trip.trip.id), originalEntries);
    expect(await store.loadItems(privateList.uuid), [privateItem]);
    await store.close();

    final reopened = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(reopened.close);
    expect(await reopened.selectedListId(), guest.uuid);
    expect(await reopened.loadLists(), [owner, privateList, guest]);
    expect(await reopened.loadSharedListReferences(), unorderedEquals([
      (localId: owner.uuid, remoteId: remoteId, accountUid: 'owner'),
      (localId: guest.uuid, remoteId: 'other_123', accountUid: 'owner'),
    ]));
    await expectLater(reopened.loadItems(owner.uuid), throwsStateError);
    expect(await reopened.loadItems(privateList.uuid), [privateItem]);
    await expectLater(reopened.loadItems(guest.uuid), throwsStateError);
    final reopenedDb = await databaseFactoryFfi.openDatabase(path);
    expect(await reopenedDb.query('shopping_items'), before['shopping_items']);
  });

  test('Rejects an owned-list binding while a local trip is active', () async {
    final store = LocalShoppingListStore(databaseFactoryFfi, inMemoryDatabasePath);
    addTearDown(store.close);
    final list = (await store.loadLists()).single;
    final item = await store.addItem(list.uuid, 'Eggs');
    final active = await store.startTrip(list.uuid);
    await expectLater(store.rememberSharedList(
      remoteId: 'owner_${list.uuid}', accountUid: 'owner',
      localId: list.uuid, title: list.title,
    ), throwsStateError);
    expect(await store.loadSharedListReferences(), isEmpty);
    expect(await store.loadLists(), [list]);
    expect(await store.loadItems(list.uuid), [item]);
    await store.finishTrip(active.trip.id);
    expect(await store.rememberSharedList(
      remoteId: 'owner_${list.uuid}', accountUid: 'owner',
      localId: list.uuid, title: list.title,
    ), list);
  });

  test('Migrates v7 and persists only explicit catalog corrections across reopen', () async {
    final directory = await Directory.systemTemp.createTemp('keks_catalog_');
    addTearDown(() => directory.delete(recursive: true));
    final path = directory.uri.resolve('keks.db').toFilePath();
    final first = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(first.close);
    final list = (await first.loadLists()).single;
    await first.addItem(list.uuid, 'Milk', department: 'dairy',
      details: (quantity: 2, unit: 'l', note: 'Private note'));
    await first.setStatus(list.uuid, 'Milk', ShoppingItemStatus.confirmed);
    await first.clearConfirmed(list.uuid);
    await first.rememberSharedList(remoteId: 'remote_catalog_test',
      accountUid: 'owner', title: 'Shared');
    final original = await first.loadItems(list.uuid);
    await first.close();

    final legacy = await databaseFactoryFfi.openDatabase(path);
    await legacy.execute('DROP TABLE shopping_item_placements');
    await legacy.execute('ALTER TABLE shopping_lists DROP COLUMN profile');
    await legacy.execute('DROP TABLE shopping_catalog_corrections');
    await legacy.execute('ALTER TABLE shopping_lists DROP COLUMN trashed_at');
    await legacy.setVersion(7);
    final tables = [
      'shopping_lists', 'shopping_items', 'shopping_selection',
      'shopping_trips', 'shopping_trip_entries', 'shopping_shared_lists',
    ];
    final before = {for (final table in tables) table: await legacy.query(table)};
    await legacy.close();

    final store = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(store.close);
    expect(await store.loadCatalogCorrections(), isEmpty);
    await store.setCatalogCorrection('atlas:milk', {'supermarket': 'EXCLUDE'});
    await store.setCatalogCorrection('shopify:fb-1-5-2', {'supermarket': 'KEEP'});
    await expectLater(
      store.setCatalogCorrection('atlas:milk', {'other': 'KEEP'}), throwsArgumentError,
    );
    await expectLater(
      store.setCatalogCorrection('atlas:milk', {'supermarket': 'UNCLEAR'}), throwsArgumentError,
    );
    final migrated = await databaseFactoryFfi.openDatabase(path);
    expect(await migrated.getVersion(), 11);
    for (final table in tables) {
      final expected = table == 'shopping_lists'
          ? [for (final row in before[table]!) {...row, 'profile': 'general', 'trashed_at': null}]
          : before[table];
      expect(await migrated.query(table), expected, reason: table);
    }
    await store.close();

    final reopened = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(reopened.close);
    expect(await reopened.loadCatalogCorrections(), {
      'atlas:milk': {'supermarket': 'EXCLUDE'},
      'shopify:fb-1-5-2': {'supermarket': 'KEEP'},
    });
    expect(await reopened.loadItems(list.uuid), original);
    await reopened.setCatalogCorrection('atlas:milk', {});
    expect(await reopened.loadCatalogCorrections(), {
      'shopify:fb-1-5-2': {'supermarket': 'KEEP'},
    });
    expect(await reopened.loadItems(list.uuid), original);
    expect(await reopened.loadSharedListReferences(), hasLength(1));
  });

  test('Migrates v8 and persists per-list profiles without changing items or shared identity', () async {
    final directory = await Directory.systemTemp.createTemp('keks_profiles_');
    addTearDown(() => directory.delete(recursive: true));
    final path = directory.uri.resolve('keks.db').toFilePath();
    final first = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(first.close);
    final list = (await first.loadLists()).single;
    await first.addItem(list.uuid, 'Milk', department: 'dairy',
      details: (quantity: 2, unit: 'l', note: 'Whole'));
    final trip = await first.startTrip(list.uuid);
    await first.recordOutcome(trip.trip.id, 'Milk', ShoppingOutcome.bought);
    await first.finishTrip(trip.trip.id);
    await first.clearConfirmed(list.uuid);
    final original = await first.loadItems(list.uuid);
    final entries = await first.tripEntries(trip.trip.id);
    final shared = await first.rememberSharedList(remoteId: 'owner_profiles',
      accountUid: 'guest', title: 'Shared');
    final refs = await first.loadSharedListReferences();
    await first.setCatalogCorrection('atlas:milk', {'supermarket': 'EXCLUDE'});
    await first.close();

    final legacy = await databaseFactoryFfi.openDatabase(path);
    await legacy.execute('DROP TABLE shopping_item_placements');
    await legacy.execute('ALTER TABLE shopping_lists DROP COLUMN profile');
    await legacy.execute('ALTER TABLE shopping_lists DROP COLUMN trashed_at');
    await legacy.setVersion(8);
    await legacy.close();

    final store = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(store.close);
    expect(await store.loadLists(), [list, shared]);
    expect(await store.loadItems(list.uuid), original);
    expect(await store.tripEntries(trip.trip.id), entries);
    expect(await store.loadSharedListReferences(), refs);
    expect(await store.loadCatalogCorrections(), {
      'atlas:milk': {'supermarket': 'EXCLUDE'},
    });
    final hardware = await store.createList('Weekend', profile: 'hardware');
    expect(hardware.profile, 'hardware');
    await store.setListProfile(list.uuid, 'drugstore');
    await store.setListProfile(shared.uuid, 'supermarket');
    await expectLater(store.setListProfile(list.uuid, 'unknown'), throwsArgumentError);
    await expectLater(store.setListProfile('missing', 'hardware'), throwsStateError);
    await expectLater(store.createList('Invalid', profile: 'unknown'), throwsArgumentError);
    await expectLater(store.loadItems(shared.uuid), throwsStateError);
    await store.close();

    final reopened = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(reopened.close);
    expect(await reopened.loadLists(), [
      (uuid: list.uuid, title: list.title, profile: 'drugstore'),
      (uuid: shared.uuid, title: shared.title, profile: 'supermarket'),
      hardware,
    ]);
    expect(await reopened.loadItems(list.uuid), original);
    expect(await reopened.tripEntries(trip.trip.id), entries);
    expect(await reopened.loadSharedListReferences(), refs);
    await expectLater(reopened.loadItems(shared.uuid), throwsStateError);
    await reopened.setListProfile(list.uuid, 'general');
    expect((await reopened.loadLists()).first, list);
    expect(await reopened.loadItems(list.uuid), original);
  });

  test('Migrates v9 and saves sparse local placements atomically without changing item identity', () async {
    final directory = await Directory.systemTemp.createTemp('keks_placements_');
    addTearDown(() => directory.delete(recursive: true));
    final path = directory.uri.resolve('keks.db').toFilePath();
    final first = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(first.close);
    final list = (await first.loadLists()).single;
    await first.setListProfile(list.uuid, 'drugstore');
    final original = await first.addItem(list.uuid, 'Kamm', department: 'hygiene',
      details: (quantity: 2, unit: 'piece', note: 'Original'));
    final trip = await first.startTrip(list.uuid);
    await first.recordOutcome(trip.trip.id, 'Kamm', ShoppingOutcome.bought);
    await first.finishTrip(trip.trip.id);
    await first.clearConfirmed(list.uuid);
    final before = await first.loadItems(list.uuid);
    final entries = await first.tripEntries(trip.trip.id);
    final guest = await first.rememberSharedList(remoteId: 'owner_placements',
      accountUid: 'guest', title: 'Shared');
    final refs = await first.loadSharedListReferences();
    await first.close();

    final legacy = await databaseFactoryFfi.openDatabase(path);
    await legacy.execute('DROP TABLE shopping_item_placements');
    await legacy.execute('ALTER TABLE shopping_lists DROP COLUMN trashed_at');
    await legacy.setVersion(9);
    await legacy.close();

    final store = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(store.close);
    expect(await store.loadItemPlacements(list.uuid), isEmpty);
    expect(await store.loadItems(list.uuid), before);
    expect(await store.tripEntries(trip.trip.id), entries);
    expect(await store.loadSharedListReferences(), refs);
    expect((await store.loadLists()).first.profile, 'drugstore');
    const ItemPlacement choice = (conceptId: 'shopify:hb-3-10-12-2-1',
      areas: {'drugstore': 'hair_care', 'general': ShoppingCatalog.automaticArea});
    const ItemPlacement invalid = (conceptId: 'test', areas: {'invalid': 'other'});
    await expectLater(store.addItem(list.uuid, 'New', placement: invalid), throwsArgumentError);
    expect(await store.loadItems(list.uuid), before);
    await expectLater(store.setQuantity(list.uuid, 'Kamm', 99, 'kg',
      note: 'Changed', placement: invalid), throwsArgumentError);
    expect(await store.loadItems(list.uuid), before);
    expect(await store.loadItemPlacements(list.uuid), isEmpty);

    await store.setQuantity(list.uuid, 'Kamm', 2, 'piece', placement: choice);
    expect(await store.loadItems(list.uuid), before);
    final restored = await store.addItem(list.uuid, 'Kamm');
    expect(restored, original);
    expect((await store.loadItemPlacements(list.uuid))['Kamm']?.conceptId, choice.conceptId);
    expect((await store.loadItemPlacements(list.uuid))['Kamm']?.areas, choice.areas);
    await store.setListProfile(list.uuid, 'hardware');
    final second = await store.createList('Second');
    await store.addItem(second.uuid, 'Kamm');
    expect(await store.loadItemPlacements(second.uuid), isEmpty);
    await store.setSharedItemPlacement(guest.uuid, 'Kamm', choice);
    await expectLater(store.setSharedItemPlacement(list.uuid, 'Kamm', choice), throwsStateError);
    await expectLater(store.setQuantity(guest.uuid, 'Kamm', null, '', placement: choice), throwsStateError);
    await expectLater(store.loadItems(guest.uuid), throwsStateError);
    await store.close();

    final reopened = LocalShoppingListStore(databaseFactoryFfi, path);
    addTearDown(reopened.close);
    expect((await reopened.loadItemPlacements(list.uuid))['Kamm']?.areas, choice.areas);
    expect((await reopened.loadItemPlacements(guest.uuid))['Kamm']?.conceptId, choice.conceptId);
    expect(await reopened.loadItems(list.uuid), [original]);
    expect(await reopened.tripEntries(trip.trip.id), entries);
    expect(await reopened.loadSharedListReferences(), refs);
    await reopened.setQuantity(list.uuid, 'Kamm', 2, 'piece', placement: emptyItemPlacement);
    expect(await reopened.loadItemPlacements(list.uuid), isEmpty);
    expect(await reopened.loadItems(list.uuid), [original]);
    expect((await reopened.loadItemPlacements(guest.uuid))['Kamm']?.areas, choice.areas);
    final db = await databaseFactoryFfi.openDatabase(path);
    expect(await db.getVersion(), 11);
    expect(await db.query('shopping_items', where: 'list_uuid = ?', whereArgs: [guest.uuid]), isEmpty);
    expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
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
        (uuid: 'old-list', title: 'Groceries', profile: 'general'),
        (uuid: 'second-list', title: 'Pantry', profile: 'general'),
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
      expect(await migrated.getVersion(), 11);
      expect(await store.loadSharedListReferences(), isEmpty);
      expect(await migrated.query('shopping_lists', orderBy: 'rowid'), [
        {...listRow, 'profile': 'general', 'trashed_at': null},
        {...secondListRow, 'profile': 'general', 'trashed_at': null},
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
