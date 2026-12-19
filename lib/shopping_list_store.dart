import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import 'shopping_catalog.dart';

enum ShoppingItemStatus { visible, confirmed, hidden }

typedef ShoppingList = ({String uuid, String title, String profile});
typedef SharedListReference = ({
  String localId,
  String remoteId,
  String accountUid,
});

typedef ShoppingItem = ({
  String name,
  ShoppingItemStatus status,
  int? quantity,
  String unit,
  String? department,
  String note,
});

typedef ShoppingItemDetails = ({int? quantity, String unit, String note});

enum ShoppingOutcome { bought, notFound, soldOut }

typedef ShoppingTrip = ({int id, DateTime startedAt, DateTime? finishedAt});

typedef TripEntry = ({ShoppingItem item, ShoppingOutcome outcome});

typedef ActiveTrip = ({
  ShoppingTrip trip,
  List<ShoppingItem> pending,
  bool canUndo,
});

abstract interface class ShoppingListStore {
  Future<List<ShoppingList>> loadLists();
  Future<List<ShoppingList>> loadTrashedLists();
  Future<void> trashList(String listId);
  Future<void> restoreList(String listId);
  Future<void> emptyTrash();
  Future<CatalogCorrections> loadCatalogCorrections();
  Future<void> setCatalogCorrection(String productId, Map<String, String> decisions);
  Future<String?> selectedListId();
  Future<List<ShoppingItem>> selectList(String listId);
  Future<ShoppingList> createList(String title, {String profile = ShoppingCatalog.defaultProfile});
  Future<void> setListProfile(String listId, String profile);
  Future<ItemPlacements> loadItemPlacements(String listId);
  Future<void> setSharedItemPlacement(String listId, String name, ItemPlacement placement);
  Future<List<ShoppingItem>> loadItems(String listId);
  Future<ShoppingItem> addItem(
    String listId, String name, {
    String? department, ShoppingItemDetails? details, ItemPlacement? placement,
  }
  );
  Future<void> setStatus(String listId, String name, ShoppingItemStatus status);
  Future<void> setQuantity(
    String listId,
    String name,
    int? quantity,
    String unit, {
    String? department,
    String? note,
    ItemPlacement? placement,
  });
  Future<void> clearConfirmed(String listId);
  Future<ActiveTrip> startTrip(String listId);
  Future<ActiveTrip> recordOutcome(int tripId, String name, ShoppingOutcome outcome);
  Future<ActiveTrip> undoOutcome(int tripId);
  Future<void> finishTrip(int tripId);
  Future<List<ShoppingTrip>> tripHistory(String listId);
  Future<List<TripEntry>> tripEntries(int tripId);
}

class LocalShoppingListStore implements ShoppingListStore {
  LocalShoppingListStore(this._factory, this._path);

  final DatabaseFactory _factory;
  final String _path;

  late final Future<Database> _database = _factory.openDatabase(
    _path,
    options: OpenDatabaseOptions(
      version: 11,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE shopping_lists (
            uuid TEXT NOT NULL PRIMARY KEY,
            title TEXT NOT NULL,
            profile TEXT NOT NULL DEFAULT 'general'
              CHECK(profile IN ('general', 'supermarket', 'drugstore', 'hardware')),
            timestamp INTEGER NOT NULL,
            trashed_at INTEGER
          )
        ''');
        await db.execute('''
          CREATE TABLE shopping_items (
            list_uuid TEXT NOT NULL REFERENCES shopping_lists(uuid)
              ON DELETE CASCADE,
            name TEXT NOT NULL CHECK(length(trim(name)) > 0),
            status TEXT NOT NULL CHECK(status IN ('visible', 'confirmed', 'hidden')),
            quantity INTEGER NOT NULL DEFAULT 1 CHECK(quantity > 0),
            quantity_set INTEGER NOT NULL DEFAULT 1 CHECK(quantity_set IN (0, 1)),
            unit TEXT NOT NULL DEFAULT '',
            department TEXT,
            note TEXT NOT NULL DEFAULT '',
            locale TEXT,
            last_confirmed INTEGER,
            timestamp INTEGER NOT NULL,
            PRIMARY KEY (list_uuid, name)
          )
        ''');
        await _createTripTables(db);
        await _createSharedListTable(db);
        await _createCatalogCorrectionsTable(db);
        await _createItemPlacementsTable(db);
        await db.insert('shopping_lists', {
          'uuid': Uuid().v4(),
          'title': 'Shopping list',
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        });
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            "ALTER TABLE shopping_items ADD COLUMN unit TEXT NOT NULL DEFAULT ''",
          );
        }
        if (oldVersion < 3) {
          await db.execute('ALTER TABLE shopping_items ADD COLUMN department TEXT');
        }
        if (oldVersion < 4) {
          await db.execute('''ALTER TABLE shopping_items ADD COLUMN
            quantity_set INTEGER NOT NULL DEFAULT 1 CHECK(quantity_set IN (0, 1))''');
        }
        if (oldVersion < 5) {
          await db.execute("ALTER TABLE shopping_items ADD COLUMN note TEXT NOT NULL DEFAULT ''");
        }
        if (oldVersion < 6) await _createTripTables(db);
        if (oldVersion < 7) await _createSharedListTable(db);
        if (oldVersion < 8) await _createCatalogCorrectionsTable(db);
        if (oldVersion < 9) {
          await db.execute('''ALTER TABLE shopping_lists ADD COLUMN
            profile TEXT NOT NULL DEFAULT 'general'
              CHECK(profile IN ('general', 'supermarket', 'drugstore', 'hardware'))''');
        }
        if (oldVersion < 10) await _createItemPlacementsTable(db);
        if (oldVersion < 11) {
          await db.execute('ALTER TABLE shopping_lists ADD COLUMN trashed_at INTEGER');
        }
      },
    ),
  );

  static Future<void> _createItemPlacementsTable(Database db) => db.execute('''
    CREATE TABLE shopping_item_placements (
      list_uuid TEXT NOT NULL REFERENCES shopping_lists(uuid) ON DELETE CASCADE,
      name TEXT NOT NULL CHECK(length(trim(name)) > 0),
      concept_id TEXT CHECK(length(trim(concept_id)) > 0),
      areas TEXT NOT NULL,
      PRIMARY KEY (list_uuid, name)
    )
  ''');

  @override
  Future<ItemPlacements> loadItemPlacements(String listId) async {
    final db = await _database;
    final rows = await db.query('shopping_item_placements',
      where: 'list_uuid = ?', whereArgs: [listId]);
    return {
      for (final row in rows)
        row['name'] as String: (
          conceptId: row['concept_id'] as String?,
          areas: Map<String, String>.from(jsonDecode(row['areas'] as String) as Map),
        ),
    };
  }

  Future<void> _saveItemPlacement(Transaction txn, String listId, String name,
      ItemPlacement placement) async {
    final id = placement.conceptId;
    if (name.isEmpty || name != name.trim() ||
        (id != null && (id.isEmpty || id != id.trim())) ||
        placement.areas.keys.any((key) => !ShoppingCatalog.assortmentProfiles.contains(key)) ||
        placement.areas.values.any((area) => !RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(area))) {
      throw ArgumentError('Invalid item placement');
    }
    if (id == null && placement.areas.isEmpty) {
      await txn.delete('shopping_item_placements',
        where: 'list_uuid = ? AND name = ?', whereArgs: [listId, name]);
      return;
    }
    await txn.insert('shopping_item_placements', {
      'list_uuid': listId,
      'name': name,
      'concept_id': id,
      'areas': jsonEncode(placement.areas),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<void> setSharedItemPlacement(String listId, String name, ItemPlacement placement) async {
    final db = await _database;
    await db.transaction((txn) async {
      await _requireNotTrashed(txn, listId);
      final refs = await txn.query('shopping_shared_lists',
        columns: ['list_uuid'], where: 'list_uuid = ?', whereArgs: [listId]);
      if (refs.isEmpty) throw StateError('Shared list not found');
      await _saveItemPlacement(txn, listId, name, placement);
    });
  }

  static Future<void> _createCatalogCorrectionsTable(Database db) => db.execute('''
    CREATE TABLE shopping_catalog_corrections (
      product_id TEXT NOT NULL CHECK(length(trim(product_id)) > 0),
      profile TEXT NOT NULL CHECK(profile IN ('supermarket', 'drugstore', 'hardware')),
      decision TEXT NOT NULL CHECK(decision IN ('KEEP', 'EXCLUDE')),
      PRIMARY KEY (product_id, profile)
    )
  ''');

  @override
  Future<CatalogCorrections> loadCatalogCorrections() async {
    final db = await _database;
    final rows = await db.query('shopping_catalog_corrections',
      orderBy: 'product_id, profile');
    final corrections = <String, Map<String, String>>{};
    for (final row in rows) {
      (corrections[row['product_id'] as String] ??= {})[row['profile'] as String] =
          row['decision'] as String;
    }
    return corrections;
  }

  @override
  Future<void> setCatalogCorrection(String productId, Map<String, String> decisions) async {
    ShoppingCatalog.validateCorrection(productId, decisions);
    final db = await _database;
    await db.transaction((txn) async {
      await txn.delete('shopping_catalog_corrections',
        where: 'product_id = ?', whereArgs: [productId]);
      for (final entry in decisions.entries) {
        await txn.insert('shopping_catalog_corrections', {
          'product_id': productId,
          'profile': entry.key,
          'decision': entry.value,
        });
      }
    });
  }

  static Future<void> _createSharedListTable(Database db) => db.execute('''
    CREATE TABLE shopping_shared_lists (
      list_uuid TEXT NOT NULL PRIMARY KEY REFERENCES shopping_lists(uuid)
        ON DELETE CASCADE,
      remote_id TEXT NOT NULL UNIQUE CHECK(length(trim(remote_id)) > 0),
      account_uid TEXT NOT NULL CHECK(length(trim(account_uid)) > 0)
    )
  ''');

  static Future<void> _createTripTables(Database db) async {
    await db.execute("""
      CREATE TABLE shopping_selection (
        slot INTEGER PRIMARY KEY CHECK(slot = 1),
        list_uuid TEXT NOT NULL REFERENCES shopping_lists(uuid) ON DELETE CASCADE
      )
    """);
    await db.execute("""
      CREATE TABLE shopping_trips (
        id INTEGER PRIMARY KEY,
        list_uuid TEXT NOT NULL REFERENCES shopping_lists(uuid) ON DELETE CASCADE,
        started_at INTEGER NOT NULL,
        finished_at INTEGER
      )
    """);
    await db.execute("""
      CREATE UNIQUE INDEX shopping_trips_active_list ON shopping_trips(list_uuid)
      WHERE finished_at IS NULL
    """);
    await db.execute("""
      CREATE INDEX shopping_trips_history ON shopping_trips(list_uuid, finished_at)
    """);
    await db.execute("""
      CREATE TABLE shopping_trip_entries (
        id INTEGER PRIMARY KEY,
        trip_id INTEGER NOT NULL REFERENCES shopping_trips(id) ON DELETE CASCADE,
        name TEXT NOT NULL,
        quantity INTEGER,
        unit TEXT NOT NULL,
        department TEXT,
        note TEXT NOT NULL,
        outcome TEXT NOT NULL CHECK(outcome IN ('bought', 'notFound', 'soldOut')),
        decided_at INTEGER NOT NULL,
        previous_confirmed INTEGER,
        UNIQUE (trip_id, name)
      )
    """);
  }

  @override
  Future<String?> selectedListId() async {
    final db = await _database;
    final rows = await db.query('shopping_selection', columns: ['list_uuid']);
    return rows.singleOrNull?['list_uuid'] as String?;
  }

  Future<void> _saveSelection(Transaction txn, String listId) async {
    await txn.insert('shopping_selection', {'slot': 1, 'list_uuid': listId},
      conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<List<ShoppingItem>> selectList(String listId) async {
    final db = await _database;
    return db.transaction((txn) async {
      final items = await _loadItems(txn, listId);
      await _saveSelection(txn, listId);
      return items;
    });
  }

  @override
  Future<List<ShoppingList>> loadLists() => _loadLists(trashed: false);

  @override
  Future<List<ShoppingList>> loadTrashedLists() => _loadLists(trashed: true);

  Future<List<ShoppingList>> _loadLists({required bool trashed}) async {
    final db = await _database;
    final rows = await db.query(
      'shopping_lists',
      columns: ['uuid', 'title', 'profile'],
      where: trashed ? 'trashed_at IS NOT NULL' : 'trashed_at IS NULL',
      orderBy: 'rowid',
    );
    return [
      for (final row in rows)
        (uuid: row['uuid'] as String, title: row['title'] as String,
          profile: row['profile'] as String),
    ];
  }

  @override
  Future<void> trashList(String listId) async {
    final db = await _database;
    await db.transaction((txn) async {
      if (await _hasActiveTrip(txn, listId)) {
        throw StateError('Finish the active trip before removing the list');
      }
      final updated = await txn.update('shopping_lists',
        {'trashed_at': DateTime.now().millisecondsSinceEpoch},
        where: 'uuid = ? AND trashed_at IS NULL', whereArgs: [listId]);
      if (updated != 1) throw StateError('Active shopping list not found');
      final selected = await txn.delete('shopping_selection',
        where: 'list_uuid = ?', whereArgs: [listId]);
      if (selected == 0) return;
      final next = await txn.query('shopping_lists', columns: ['uuid'],
        where: 'trashed_at IS NULL', orderBy: 'rowid', limit: 1);
      if (next.isNotEmpty) await _saveSelection(txn, next.single['uuid'] as String);
    });
  }

  @override
  Future<void> restoreList(String listId) async {
    final db = await _database;
    final updated = await db.update('shopping_lists', {'trashed_at': null},
      where: 'uuid = ? AND trashed_at IS NOT NULL', whereArgs: [listId]);
    if (updated != 1) throw StateError('Trashed shopping list not found');
  }

  @override
  Future<void> emptyTrash() async {
    final db = await _database;
    // The existing foreign keys cascade only from these local list headers.
    await db.delete('shopping_lists', where: 'trashed_at IS NOT NULL');
  }

  Future<void> _requireNotTrashed(DatabaseExecutor db, String listId) async {
    final rows = await db.query('shopping_lists', columns: ['uuid'],
      where: 'uuid = ? AND trashed_at IS NOT NULL', whereArgs: [listId]);
    if (rows.isNotEmpty) throw StateError('Shopping list is in the trash');
  }

  Future<void> _requirePrivateList(DatabaseExecutor db, String listId) async {
    await _requireNotTrashed(db, listId);
    final refs = await db.query('shopping_shared_lists',
      columns: ['list_uuid'], where: 'list_uuid = ?', whereArgs: [listId]);
    if (refs.isNotEmpty) throw StateError('Use the shared list backend');
  }

  Future<bool> hasActiveTrip(String listId) async =>
      _hasActiveTrip(await _database, listId);

  Future<bool> _hasActiveTrip(DatabaseExecutor db, String listId) async {
    final active = await db.query('shopping_trips', columns: ['id'],
      where: 'list_uuid = ? AND finished_at IS NULL', whereArgs: [listId],
      limit: 1);
    return active.isNotEmpty;
  }

  Future<List<SharedListReference>> loadSharedListReferences() async {
    final db = await _database;
    final rows = await db.query('shopping_shared_lists');
    return [
      for (final row in rows)
        (
          localId: row['list_uuid'] as String,
          remoteId: row['remote_id'] as String,
          accountUid: row['account_uid'] as String,
        ),
    ];
  }

  /// Register an already server-confirmed share or join. Only the identity
  /// mapping is persisted; Firestore supplies the shared article snapshots.
  /// The calling sharing backend must route this ID exclusively to Firestore.
  Future<ShoppingList> rememberSharedList({
    required String remoteId,
    required String accountUid,
    required String title,
    String? localId,
  }) async {
    title = title.trim();
    if (remoteId.trim().isEmpty || remoteId.contains('/') ||
        accountUid.trim().isEmpty || accountUid.contains('/') ||
        title.isEmpty ||
        (localId != null && remoteId != '${accountUid}_$localId')) {
      throw ArgumentError('Invalid shared list identity');
    }
    final db = await _database;
    return db.transaction((txn) async {
      final refs = await txn.query('shopping_shared_lists',
        where: 'remote_id = ?', whereArgs: [remoteId]);
      final existing = refs.singleOrNull;
      if (existing != null) {
        if (existing['account_uid'] != accountUid ||
            (localId != null && existing['list_uuid'] != localId)) {
          throw StateError('Shared list belongs to a different identity');
        }
        final rows = await txn.query('shopping_lists',
          where: 'uuid = ?', whereArgs: [existing['list_uuid']]);
        final row = rows.single;
        if (row['trashed_at'] != null) {
          if (localId != null) throw StateError('Shopping list is in the trash');
          // Explicitly accepting an invitation can restore an existing binding.
          await txn.update('shopping_lists', {'trashed_at': null},
            where: 'uuid = ?', whereArgs: [row['uuid']]);
        }
        return (uuid: row['uuid'] as String, title: row['title'] as String,
          profile: row['profile'] as String);
      }

      final id = localId ?? const Uuid().v4();
      var profile = ShoppingCatalog.defaultProfile;
      if (localId != null) {
        final attached = await txn.query('shopping_shared_lists',
          columns: ['list_uuid'], where: 'list_uuid = ?', whereArgs: [id]);
        if (attached.isNotEmpty) throw StateError('Shopping list already shared');
        final rows = await txn.query('shopping_lists',
          where: 'uuid = ? AND trashed_at IS NULL', whereArgs: [id]);
        if (rows.isEmpty) throw StateError('Shopping list not found');
        if (await _hasActiveTrip(txn, id)) {
          throw StateError('Finish the active trip before sharing');
        }
        // Keep the original local title, rows and trip history intact.
        title = rows.single['title'] as String;
        profile = rows.single['profile'] as String;
      } else {
        await txn.insert('shopping_lists', {
          'uuid': id,
          'title': title,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        });
      }
      await txn.insert('shopping_shared_lists', {
        'list_uuid': id,
        'remote_id': remoteId,
        'account_uid': accountUid,
      });
      return (uuid: id, title: title, profile: profile);
    });
  }

  /// Persist selection without consulting the archived local item rows.
  Future<void> selectSharedList(String listId) async {
    final db = await _database;
    await db.transaction((txn) async {
      await _requireNotTrashed(txn, listId);
      final refs = await txn.query('shopping_shared_lists',
        columns: ['list_uuid'], where: 'list_uuid = ?', whereArgs: [listId]);
      if (refs.isEmpty) throw StateError('Shared list not found');
      await _saveSelection(txn, listId);
    });
  }

  @override
  Future<ShoppingList> createList(String title, {String profile = ShoppingCatalog.defaultProfile}) async {
    title = title.trim();
    if (title.isEmpty) throw ArgumentError.value(title, 'title', 'Empty title');
    final db = await _database;
    if (!ShoppingCatalog.assortmentProfiles.contains(profile)) {
      throw ArgumentError.value(profile, 'profile', 'Invalid assortment profile');
    }
    final list = (uuid: Uuid().v4(), title: title, profile: profile);
    await db.transaction((txn) async {
      await txn.insert('shopping_lists', {
        'uuid': list.uuid,
        'title': list.title,
        'profile': list.profile,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });
      await _saveSelection(txn, list.uuid);
    });
    return list;
  }

  @override
  Future<void> setListProfile(String listId, String profile) async {
    if (!ShoppingCatalog.assortmentProfiles.contains(profile)) {
      throw ArgumentError.value(profile, 'profile', 'Invalid assortment profile');
    }
    final db = await _database;
    // This is a device-local display preference, including for shared lists.
    // Never read or write shared item rows here.
    final updated = await db.update('shopping_lists', {'profile': profile},
      where: 'uuid = ? AND trashed_at IS NULL', whereArgs: [listId]);
    if (updated != 1) throw StateError('Shopping list not found');
  }

  @override
  Future<List<ShoppingItem>> loadItems(String listId) async {
    final db = await _database;
    return db.transaction((txn) => _loadItems(txn, listId));
  }

  Future<List<ShoppingItem>> _loadItems(DatabaseExecutor db, String listId) async {
    await _requirePrivateList(db, listId);
    final rows = await db.query(
      'shopping_items',
      columns: ['name', 'status', 'quantity', 'quantity_set', 'unit', 'department', 'note'],
      where: 'list_uuid = ?',
      whereArgs: [listId],
      orderBy: 'rowid',
    );
    return rows.map(_item).toList();
  }

  ShoppingItem _item(Map<String, Object?> row) => (
    name: row['name'] as String,
    status: ShoppingItemStatus.values.byName(row['status'] as String),
    quantity: row['quantity_set'] == 1 ? row['quantity'] as int : null,
    unit: row['unit'] as String,
    department: row['department'] as String?,
    note: row['note'] as String,
  );

  @override
  Future<ShoppingItem> addItem(
    String listId, String name, {
    String? department, ShoppingItemDetails? details, ItemPlacement? placement,
  }
  ) async {
    final quantity = details?.quantity;
    if (quantity != null && quantity <= 0) {
      throw ArgumentError.value(quantity, 'quantity', 'Must be positive');
    }
    if (department != null && !ShoppingCatalog.departments.contains(department)) {
      throw ArgumentError.value(department, 'department', 'Unknown department');
    }
    name = name.trim();
    if (name.isEmpty) throw ArgumentError.value(name, 'name', 'Empty item');
    final db = await _database;
    final now = DateTime.now().millisecondsSinceEpoch;
    final status = ShoppingItemStatus.visible;
    final row = await db.transaction((txn) async {
      await _requirePrivateList(txn, listId);
      await txn.insert('shopping_items', {
        'list_uuid': listId,
        'name': name,
        'status': status.name,
        'quantity_set': 0,
        'department': ?department,
        'timestamp': now,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      if (details == null) {
        await txn.update(
          'shopping_items',
          {'status': status.name, 'timestamp': now},
          where: 'list_uuid = ? AND name = ? AND status != ?',
          whereArgs: [listId, name, status.name],
        );
      } else {
        await txn.update(
          'shopping_items',
          {
            'status': status.name,
            'quantity': quantity ?? 1,
            'quantity_set': quantity == null ? 0 : 1,
            'unit': details.unit.trim(),
            'note': details.note.trim(),
            'department': ?department,
            'timestamp': now,
          },
          where: 'list_uuid = ? AND name = ?',
          whereArgs: [listId, name],
        );
      }
      if (placement != null) {
        await _saveItemPlacement(txn, listId, name, placement);
      }
      final rows = await txn.query(
        'shopping_items',
        columns: ['quantity', 'quantity_set', 'unit', 'department', 'note'],
        where: 'list_uuid = ? AND name = ?',
        whereArgs: [listId, name],
      );
      return rows.single;
    });
    return (
      name: name,
      status: status,
      quantity: row['quantity_set'] == 1 ? row['quantity'] as int : null,
      unit: row['unit'] as String,
      department: row['department'] as String?,
      note: row['note'] as String,
    );
  }

  @override
  Future<void> setStatus(
    String listId,
    String name,
    ShoppingItemStatus status,
  ) async {
    final db = await _database;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      await _requirePrivateList(txn, listId);
      final count = await txn.update(
        'shopping_items',
        {
          'status': status.name,
          'timestamp': now,
          if (status == ShoppingItemStatus.confirmed) 'last_confirmed': now,
        },
        where: 'list_uuid = ? AND name = ?',
        whereArgs: [listId, name],
      );
      if (count != 1) throw StateError('Shopping item not found');
    });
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
    if (department != null && !ShoppingCatalog.departments.contains(department)) {
      throw ArgumentError.value(department, 'department', 'Unknown department');
    }
    if (quantity != null && quantity <= 0) {
      throw ArgumentError.value(quantity, 'quantity', 'Must be positive');
    }
    final db = await _database;
    await db.transaction((txn) async {
      await _requirePrivateList(txn, listId);
      final count = await txn.update(
        'shopping_items',
        {
          'quantity': quantity ?? 1,
          'quantity_set': quantity == null ? 0 : 1,
          'unit': unit.trim(),
          'department': ?department,
          if (note != null) 'note': note.trim(),
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        },
        where: 'list_uuid = ? AND name = ?',
        whereArgs: [listId, name],
      );
      if (count != 1) throw StateError('Shopping item not found');
      if (placement != null) {
        await _saveItemPlacement(txn, listId, name, placement);
      }
    });
  }

  @override
  Future<void> clearConfirmed(String listId) async {
    final db = await _database;
    await db.transaction((txn) async {
      await _requirePrivateList(txn, listId);
      await txn.update(
        'shopping_items',
        {
          'status': ShoppingItemStatus.hidden.name,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        },
        where: 'list_uuid = ? AND status = ?',
        whereArgs: [listId, ShoppingItemStatus.confirmed.name],
      );
    });
  }

  ShoppingTrip _trip(Map<String, Object?> row) {
    final finished = row['finished_at'] as int?;
    return (
      id: row['id'] as int,
      startedAt: DateTime.fromMillisecondsSinceEpoch(row['started_at'] as int),
      finishedAt: finished == null ? null : DateTime.fromMillisecondsSinceEpoch(finished),
    );
  }

  Future<Map<String, Object?>> _activeTrip(Transaction txn, int tripId) async {
    final rows = await txn.query('shopping_trips',
      where: 'id = ? AND finished_at IS NULL', whereArgs: [tripId]);
    return rows.singleOrNull ?? (throw StateError('Shopping trip is closed or missing'));
  }

  Future<ActiveTrip> _tripView(Transaction txn, int tripId) async {
    final trip = await _activeTrip(txn, tripId);
    final items = await txn.rawQuery("""
      SELECT item.* FROM shopping_items item
      WHERE item.list_uuid = ? AND item.status = ?
        AND NOT EXISTS (
          SELECT 1 FROM shopping_trip_entries entry
          WHERE entry.trip_id = ? AND entry.name = item.name
        )
      ORDER BY item.rowid
    """, [trip['list_uuid'], ShoppingItemStatus.visible.name, tripId]);
    final entries = await txn.query('shopping_trip_entries', columns: ['name'],
      where: 'trip_id = ?', whereArgs: [tripId], limit: 1);
    return (trip: _trip(trip), pending: items.map(_item).toList(), canUndo: entries.isNotEmpty);
  }

  @override
  Future<ActiveTrip> startTrip(String listId) async {
    final db = await _database;
    return db.transaction((txn) async {
      await _requirePrivateList(txn, listId);
      final active = await txn.query('shopping_trips', columns: ['id'],
        where: 'list_uuid = ? AND finished_at IS NULL', whereArgs: [listId]);
      final id = active.singleOrNull?['id'] as int? ?? await txn.insert('shopping_trips', {
        'list_uuid': listId,
        'started_at': DateTime.now().millisecondsSinceEpoch,
      });
      await _saveSelection(txn, listId);
      return _tripView(txn, id);
    });
  }

  @override
  Future<ActiveTrip> recordOutcome(int tripId, String name, ShoppingOutcome outcome) async {
    final db = await _database;
    return db.transaction((txn) async {
      final trip = await _activeTrip(txn, tripId);
      final listId = trip['list_uuid'];
      final entries = await txn.query('shopping_trip_entries', columns: ['name'],
        where: 'trip_id = ? AND name = ?', whereArgs: [tripId, name]);
      if (entries.isNotEmpty) return _tripView(txn, tripId);
      final rows = await txn.query('shopping_items',
        where: 'list_uuid = ? AND name = ? AND status = ?',
        whereArgs: [listId, name, ShoppingItemStatus.visible.name]);
      final row = rows.singleOrNull ?? (throw StateError('Shopping item is no longer pending'));
      final item = _item(row);
      final now = DateTime.now().millisecondsSinceEpoch;
      await txn.insert('shopping_trip_entries', {
        'trip_id': tripId,
        'name': name,
        'quantity': item.quantity,
        'unit': item.unit,
        'department': item.department,
        'note': item.note,
        'outcome': outcome.name,
        'decided_at': now,
        'previous_confirmed': row['last_confirmed'],
      });
      if (outcome == ShoppingOutcome.bought) {
        await txn.update('shopping_items', {
          'status': ShoppingItemStatus.confirmed.name,
          'last_confirmed': now,
          'timestamp': now,
        }, where: 'list_uuid = ? AND name = ?', whereArgs: [listId, name]);
      }
      return _tripView(txn, tripId);
    });
  }

  @override
  Future<ActiveTrip> undoOutcome(int tripId) async {
    final db = await _database;
    return db.transaction((txn) async {
      final trip = await _activeTrip(txn, tripId);
      final entries = await txn.query('shopping_trip_entries',
        where: 'trip_id = ?', whereArgs: [tripId], orderBy: 'id DESC', limit: 1);
      final entry = entries.singleOrNull;
      if (entry == null) return _tripView(txn, tripId);
      if (entry['outcome'] == ShoppingOutcome.bought.name) {
        // A subsequent confirmation in the planner represents a new decision.
        await txn.update('shopping_items', {
          'status': ShoppingItemStatus.visible.name,
          'last_confirmed': entry['previous_confirmed'],
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        }, where: 'list_uuid = ? AND name = ? AND last_confirmed = ?',
          whereArgs: [trip['list_uuid'], entry['name'], entry['decided_at']]);
      }
      await txn.delete('shopping_trip_entries', where: 'trip_id = ? AND name = ?',
        whereArgs: [tripId, entry['name']]);
      return _tripView(txn, tripId);
    });
  }

  @override
  Future<void> finishTrip(int tripId) async {
    final db = await _database;
    await db.update('shopping_trips', {'finished_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ? AND finished_at IS NULL', whereArgs: [tripId]);
  }

  @override
  Future<List<ShoppingTrip>> tripHistory(String listId) async {
    final db = await _database;
    final rows = await db.query('shopping_trips',
      where: 'list_uuid = ? AND finished_at IS NOT NULL', whereArgs: [listId],
      orderBy: 'finished_at DESC, id DESC');
    return rows.map(_trip).toList();
  }

  @override
  Future<List<TripEntry>> tripEntries(int tripId) async {
    final db = await _database;
    final rows = await db.query('shopping_trip_entries',
      where: 'trip_id = ?', whereArgs: [tripId], orderBy: 'id');
    return [
      for (final row in rows)
        (
          item: (
            name: row['name'] as String,
            status: ShoppingItemStatus.visible,
            quantity: row['quantity'] as int?,
            unit: row['unit'] as String,
            department: row['department'] as String?,
            note: row['note'] as String,
          ),
          outcome: ShoppingOutcome.values.byName(row['outcome'] as String),
        ),
    ];
  }

  Future<void> close() async {
    final db = await _database;
    if (db.isOpen) await db.close();
  }
}
