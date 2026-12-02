import 'package:sqflite/sqflite.dart';

typedef ShoppingItem = ({int id, String name, bool checked});

class ShoppingListStore {
  ShoppingListStore(this._factory, this._path);

  final DatabaseFactory _factory;
  final String _path;

  late final Future<Database> _database = _factory.openDatabase(
    _path,
    options: OpenDatabaseOptions(
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE shopping_items (
            id INTEGER PRIMARY KEY,
            name TEXT NOT NULL CHECK(length(trim(name)) > 0),
            checked INTEGER NOT NULL DEFAULT 0 CHECK(checked IN (0, 1))
          )
        ''');
      },
    ),
  );

  Future<List<ShoppingItem>> loadItems() async {
    final db = await _database;
    final rows = await db.query('shopping_items', orderBy: 'id');
    return [
      for (final row in rows)
        (
          id: row['id'] as int,
          name: row['name'] as String,
          checked: row['checked'] == 1,
        ),
    ];
  }

  Future<ShoppingItem> addItem(String name) async {
    name = name.trim();
    if (name.isEmpty) throw ArgumentError.value(name, 'name', 'Empty item');
    final db = await _database;
    final id = await db.insert('shopping_items', {'name': name});
    return (id: id, name: name, checked: false);
  }

  Future<void> setChecked(int id, bool checked) async {
    final db = await _database;
    final count = await db.update(
      'shopping_items',
      {'checked': checked ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
    if (count != 1) throw StateError('Shopping item not found');
  }

  Future<void> close() async {
    final db = await _database;
    if (db.isOpen) await db.close();
  }
}
