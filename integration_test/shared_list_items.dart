import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:keks/shopping_catalog.dart';
import 'package:keks/shopping_list_store.dart';

/// The shared list is stored in Firestore only. SQLite private lists are
/// independent; Firestore supplies the local cache and pending write metadata.
class SharedListItems {
  const SharedListItems(this.firestore, this.listId);

  final FirebaseFirestore firestore;
  final String listId;

  CollectionReference<Map<String, dynamic>> get _items =>
      firestore.collection('testLists').doc(listId).collection('items');

  static String documentId(String name) => base64Url.encode(utf8.encode(name));

  static Map<String, Object?> fields(ShoppingItem item) => {
    'name': item.name,
    'status': item.status.name,
    'quantity': item.quantity,
    'unit': item.unit,
    'note': item.note,
    'department': item.department,
  };

  static ShoppingItem _item(Map<String, dynamic> data) => (
    name: data['name'] as String,
    status: ShoppingItemStatus.values.byName(data['status'] as String),
    quantity: data['quantity'] as int?,
    unit: data['unit'] as String? ?? '',
    note: data['note'] as String? ?? '',
    department: data['department'] as String?,
  );

  static List<ShoppingItem> _read(QuerySnapshot<Map<String, dynamic>> snapshot) =>
      snapshot.docs.map((entry) => _item(entry.data())).toList()
        ..sort((a, b) => a.name.compareTo(b.name));

  Future<List<ShoppingItem>> loadItems({
    GetOptions options = const GetOptions(),
  }) async => _read(await _items.get(options));

  Stream<({List<ShoppingItem> items, bool pendingWrites, bool fromCache})>
  watch() => _items.snapshots(includeMetadataChanges: true).map(
    (snapshot) => (
      items: _read(snapshot),
      pendingWrites: snapshot.metadata.hasPendingWrites,
      fromCache: snapshot.metadata.isFromCache,
    ),
  );

  Future<void> addItem(
    String name, {
    String? department,
    ShoppingItemDetails? details,
    ShoppingItem? before,
  }) async {
    name = name.trim();
    if (name.isEmpty) throw ArgumentError.value(name, 'name', 'Empty item');
    if (before != null && before.name != name) {
      throw ArgumentError.value(name, 'name', 'Item name is immutable');
    }
    if (details != null) department = details.department;
    final quantity = details?.quantity;
    if (quantity != null && quantity <= 0) {
      throw ArgumentError.value(quantity, 'quantity', 'Must be positive');
    }
    if (department != null && !ShoppingCatalog.departments.contains(department)) {
      throw ArgumentError.value(department, 'department', 'Unknown department');
    }
    // A re-add sets the status and only the details changed in the editor.
    // Missing details of a new row already decode to null/empty.
    await _items.doc(documentId(name)).set({
      'name': name,
      'status': ShoppingItemStatus.visible.name,
      if (details == null) 'department': ?department,
      if (details != null) ...{
        if (before?.quantity != details.quantity) 'quantity': details.quantity,
        if ((before?.unit ?? '') != details.unit) 'unit': details.unit.trim(),
        if ((before?.note ?? '') != details.note) 'note': details.note.trim(),
        if (before?.department != department) 'department': department,
      },
    }, SetOptions(merge: true));
  }

  /// Send only the fields changed by the editor, not its stale full snapshot.
  Future<void> updateItem(ShoppingItem before, ShoppingItem after) async {
    if (before.name != after.name) {
      throw ArgumentError.value(after.name, 'name', 'Item name is immutable');
    }
    final quantity = after.quantity;
    if (quantity != null && quantity <= 0) {
      throw ArgumentError.value(quantity, 'quantity', 'Must be positive');
    }
    final department = after.department;
    if (department != null && !ShoppingCatalog.departments.contains(department)) {
      throw ArgumentError.value(department, 'department', 'Unknown department');
    }
    final changes = <String, Object?>{
      if (before.status != after.status) 'status': after.status.name,
      if (before.quantity != quantity) 'quantity': quantity,
      if (before.unit != after.unit) 'unit': after.unit.trim(),
      if (before.note != after.note) 'note': after.note.trim(),
      if (before.department != department) 'department': department,
    };
    if (changes.isEmpty) return;
    await _items.doc(documentId(before.name)).update(changes);
  }
}
