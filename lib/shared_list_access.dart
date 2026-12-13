import 'package:flutter/foundation.dart';

import 'shopping_list_store.dart';

typedef SharedListSnapshot = ({
  List<ShoppingItem> items,
  bool pendingWrites,
  bool fromCache,
});

/// Only the sharing-enabled app supplies this backend. Notifications mean
/// list references/selection changed; article updates arrive via watch.
abstract class SharedListAccess extends ChangeNotifier {
  Future<List<SharedListReference>> loadReferences();
  Future<void> selectList(String listId);
  Stream<SharedListSnapshot> watch(SharedListReference reference);
  Future<void> addItem(
    SharedListReference reference, String name, {
    String? department,
    ShoppingItemDetails? details,
    ShoppingItem? before,
  });
  Future<void> updateItem(
    SharedListReference reference, ShoppingItem before, ShoppingItem after,
  );
}
