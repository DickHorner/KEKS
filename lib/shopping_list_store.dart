import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import 'shopping_catalog.dart';

enum ShoppingItemStatus { visible, confirmed, hidden }

typedef ShoppingList = ({String uuid, String title});

typedef ShoppingItem = ({
  String name,
  ShoppingItemStatus status,
  int? quantity,
  String unit,
  String? department,
  String note,
});

abstract interface class ShoppingListStore {
  Future<List<ShoppingList>> loadLists();
  Future<ShoppingList> createList(String title);
  Future<List<ShoppingItem>> loadItems(String listId);
  Future<ShoppingItem> addItem(String listId, String name, {String? department});
  Future<void> setStatus(String listId, String name, ShoppingItemStatus status);
  Future<void> setQuantity(
    String listId,
    String name,
    int? quantity,
    String unit, {
    String? department,
    String? note,
  });
  Future<void> clearConfirmed(String listId);
}

class LocalShoppingListStore implements ShoppingListStore {
  LocalShoppingListStore(this._factory, this._path);

  final DatabaseFactory _factory;
  final String _path;

  late final Future<Database> _database = _factory.openDatabase(
    _path,
    options: OpenDatabaseOptions(
      version: 5,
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
      },
    ),
  );

  @override
  Future<List<ShoppingList>> loadLists() async {
    final db = await _database;
    final rows = await db.query(
      'shopping_lists',
      columns: ['uuid', 'title'],
      orderBy: 'rowid',
    );
    return [
      for (final row in rows)
        (uuid: row['uuid'] as String, title: row['title'] as String),
    ];
  }

  @override
  Future<ShoppingList> createList(String title) async {
    title = title.trim();
    if (title.isEmpty) throw ArgumentError.value(title, 'title', 'Empty title');
    final db = await _database;
    final list = (uuid: Uuid().v4(), title: title);
    await db.insert('shopping_lists', {
      'uuid': list.uuid,
      'title': list.title,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
    return list;
  }

  @override
  Future<List<ShoppingItem>> loadItems(String listId) async {
    final db = await _database;
    final rows = await db.query(
      'shopping_items',
      columns: ['name', 'status', 'quantity', 'quantity_set', 'unit', 'department', 'note'],
      where: 'list_uuid = ?',
      whereArgs: [listId],
      orderBy: 'rowid',
    );
    return [
      for (final row in rows)
        (
          name: row['name'] as String,
          status: ShoppingItemStatus.values.byName(row['status'] as String),
          quantity: row['quantity_set'] == 1 ? row['quantity'] as int : null,
          unit: row['unit'] as String,
          department: row['department'] as String?,
          note: row['note'] as String,
        ),
    ];
  }

  @override
  Future<ShoppingItem> addItem(String listId, String name, {String? department}) async {
    if (department != null && !ShoppingCatalog.departments.contains(department)) {
      throw ArgumentError.value(department, 'department', 'Unknown department');
    }
    name = name.trim();
    if (name.isEmpty) throw ArgumentError.value(name, 'name', 'Empty item');
    final db = await _database;
    final now = DateTime.now().millisecondsSinceEpoch;
    final status = ShoppingItemStatus.visible;
    final row = await db.transaction((txn) async {
      await txn.insert('shopping_items', {
        'list_uuid': listId,
        'name': name,
        'status': status.name,
        'quantity_set': 0,
        'department': ?department,
        'timestamp': now,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      await txn.update(
        'shopping_items',
        {'status': status.name, 'timestamp': now},
        where: 'list_uuid = ? AND name = ? AND status != ?',
        whereArgs: [listId, name, status.name],
      );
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
    final count = await db.update(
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
  }

  @override
  Future<void> setQuantity(
    String listId,
    String name,
    int? quantity,
    String unit, {
    String? department,
    String? note,
  }) async {
    if (department != null && !ShoppingCatalog.departments.contains(department)) {
      throw ArgumentError.value(department, 'department', 'Unknown department');
    }
    if (quantity != null && quantity <= 0) {
      throw ArgumentError.value(quantity, 'quantity', 'Must be positive');
    }
    final db = await _database;
    final count = await db.update(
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
  }

  @override
  Future<void> clearConfirmed(String listId) async {
    final db = await _database;
    await db.update(
      'shopping_items',
      {
        'status': ShoppingItemStatus.hidden.name,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'list_uuid = ? AND status = ?',
      whereArgs: [listId, ShoppingItemStatus.confirmed.name],
    );
  }

  Future<void> close() async {
    final db = await _database;
    if (db.isOpen) await db.close();
  }
}
