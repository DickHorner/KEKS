import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

enum ShoppingItemStatus { visible, confirmed, hidden }

typedef ShoppingItem = ({String name, ShoppingItemStatus status});

abstract interface class ShoppingListStore {
  Future<List<ShoppingItem>> loadItems();
  Future<ShoppingItem> addItem(String name);
  Future<void> setStatus(String name, ShoppingItemStatus status);
}

class LocalShoppingListStore implements ShoppingListStore {
  LocalShoppingListStore(this._factory, this._path);

  final DatabaseFactory _factory;
  final String _path;

  late final Future<Database> _database = _factory.openDatabase(
    _path,
    options: OpenDatabaseOptions(
      version: 1,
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
    ),
  );

  // The first screen operates on the initial local list only.
  late final Future<String> _listId = () async {
    final db = await _database;
    final rows = await db.query(
      'shopping_lists',
      columns: ['uuid'],
      orderBy: 'rowid',
      limit: 1,
    );
    return rows.single['uuid'] as String;
  }();

  @override
  Future<List<ShoppingItem>> loadItems() async {
    final db = await _database;
    final rows = await db.query(
      'shopping_items',
      columns: ['name', 'status'],
      where: 'list_uuid = ? AND status != ?',
      whereArgs: [await _listId, ShoppingItemStatus.hidden.name],
      orderBy: 'rowid',
    );
    return [
      for (final row in rows)
        (
          name: row['name'] as String,
          status: ShoppingItemStatus.values.byName(row['status'] as String),
        ),
    ];
  }

  @override
  Future<ShoppingItem> addItem(String name) async {
    name = name.trim();
    if (name.isEmpty) throw ArgumentError.value(name, 'name', 'Empty item');
    final db = await _database;
    final listId = await _listId;
    final now = DateTime.now().millisecondsSinceEpoch;
    final status = ShoppingItemStatus.visible;
    await db.transaction((txn) async {
      await txn.insert('shopping_items', {
        'list_uuid': listId,
        'name': name,
        'status': status.name,
        'timestamp': now,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      await txn.update(
        'shopping_items',
        {'status': status.name, 'timestamp': now},
        where: 'list_uuid = ? AND name = ? AND status != ?',
        whereArgs: [listId, name, status.name],
      );
    });
    return (name: name, status: status);
  }

  @override
  Future<void> setStatus(String name, ShoppingItemStatus status) async {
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
      whereArgs: [await _listId, name],
    );
    if (count != 1) throw StateError('Shopping item not found');
  }

  Future<void> close() async {
    final db = await _database;
    if (db.isOpen) await db.close();
  }
}
