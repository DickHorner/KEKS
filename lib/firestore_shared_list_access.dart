import 'shared_list_access.dart';
import 'shopping_list_store.dart';

import 'shared_list_invites.dart';
import 'shared_list_items.dart';

class FirestoreSharedListAccess extends SharedListAccess {
  FirestoreSharedListAccess(this._local, this._open);

  final LocalShoppingListStore _local;
  final Future<SharedListInvites> Function() _open;
  Future<SharedListInvites>? _connection;

  Future<SharedListInvites> _connect() async {
    final connection = _connection ??= _open();
    try {
      return await connection;
    } catch (_) {
      if (identical(_connection, connection)) {
        _connection = null;
      }
      rethrow;
    }
  }

  @override
  Future<List<SharedListReference>> loadReferences() =>
      _local.loadSharedListReferences();

  @override
  Future<void> selectList(String listId) => _local.selectSharedList(listId);

  Future<SharedListInvites> _client(SharedListReference reference) async {
    final client = await _connect();
    if (client.uid != reference.accountUid) {
      throw StateError('Shared list belongs to a different Firebase identity');
    }
    return client;
  }

  Future<SharedListItems> _items(SharedListReference reference) async {
    final client = await _client(reference);
    return SharedListItems(client.firestore, reference.remoteId);
  }

  @override
  Stream<SharedListSnapshot> watch(SharedListReference reference) async* {
    yield* (await _items(reference)).watch();
  }

  @override
  Future<void> addItem(
    SharedListReference reference, String name, {
    String? department,
    ShoppingItemDetails? details,
    ShoppingItem? before,
  }) async {
    await (await _items(reference)).addItem(
      name, department: department, details: details, before: before,
    );
  }

  @override
  Future<void> updateItem(
    SharedListReference reference, ShoppingItem before, ShoppingItem after,
  ) async {
    await (await _items(reference)).updateItem(before, after);
  }

  Future<void> _selectRemembered(ShoppingList list) async {
    try {
      await selectList(list.uuid);
    } finally {
      // The reference is already durable even if saving selection fails.
      notifyListeners();
    }
  }

  Future<String> share(ShoppingList list) async {
    final references = await loadReferences();
    final existing = references
        .where((ref) => ref.localId == list.uuid)
        .singleOrNull;
    if (existing != null) {
      final client = await _client(existing);
      return client.createInvite(existing.remoteId);
    }
    if (await _local.hasActiveTrip(list.uuid)) {
      throw StateError('Finish the active trip before sharing');
    }
    final items = await _local.loadItems(list.uuid);
    final client = await _connect();
    final remoteId = await client.prepareList(list, [
      for (final item in items)
        if (item.status != ShoppingItemStatus.hidden) item,
    ]);
    final remembered = await _local.rememberSharedList(
      localId: list.uuid, remoteId: remoteId, accountUid: client.uid,
      title: list.title,
    );
    await _selectRemembered(remembered);
    // No invitation is exposed before the local list is bound.
    return client.createInvite(remoteId);
  }

  Future<ShoppingList> join(String input) async {
    final client = await _connect();
    final joined = await client.join(input);
    final remembered = await _local.rememberSharedList(
      remoteId: joined.listId, accountUid: client.uid, title: joined.title,
    );
    await _selectRemembered(remembered);
    return remembered;
  }
}
