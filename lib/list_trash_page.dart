import 'package:material_ui/material_ui.dart';

import 'keks_strings.dart';
import 'shopping_list_store.dart';

class ListTrashPage extends StatefulWidget {
  const ListTrashPage({super.key, required this.store});

  final ShoppingListStore store;

  @override
  State<ListTrashPage> createState() => _ListTrashPageState();
}

class _ListTrashPageState extends State<ListTrashPage> {
  late Future<List<ShoppingList>> _lists = widget.store.loadTrashedLists();
  bool _saving = false;

  void _reload() {
    final lists = widget.store.loadTrashedLists();
    setState(() {
      _lists = lists;
    });
  }

  Future<void> _change(Future<void> Function() change) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await change();
      if (mounted) _reload();
    } catch (error) {
      debugPrint('Could not change list trash: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(KeksStrings.of(context).tripSaveFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _emptyTrash() async {
    final strings = KeksStrings.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.emptyTrash),
        content: Text(strings.emptyTrashWarning),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.emptyTrash),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) await _change(widget.store.emptyTrash);
  }

  @override
  Widget build(BuildContext context) {
    final strings = KeksStrings.of(context);
    return PopScope(
      canPop: !_saving,
      child: FutureBuilder<List<ShoppingList>>(
        future: _lists,
        builder: (context, snapshot) {
          final lists = snapshot.connectionState == ConnectionState.done
              ? snapshot.data : null;
          final Widget body;
          if (snapshot.connectionState != ConnectionState.done) {
            body = const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            body = Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(strings.loadFailed),
                  TextButton(
                    onPressed: _reload,
                    child: Text(strings.retry),
                  ),
                ],
              ),
            );
          } else if (lists == null || lists.isEmpty) {
            body = Center(child: Text(strings.trashEmpty));
          } else {
            body = SafeArea(
              child: ListView(
                children: [
                  for (final list in lists)
                    ListTile(
                      title: Text(list.title),
                      trailing: TextButton(
                        onPressed: _saving ? null : () => _change(
                          () => widget.store.restoreList(list.uuid),
                        ),
                        child: Text(strings.restoreList),
                      ),
                    ),
                ],
              ),
            );
          }
          return Scaffold(
            appBar: AppBar(title: Text(strings.trash)),
            body: body,
            bottomNavigationBar: lists == null || lists.isEmpty
                ? null
                : SafeArea(
                    minimum: const EdgeInsets.all(12),
                    child: FilledButton(
                      onPressed: _saving ? null : _emptyTrash,
                      child: Text(strings.emptyTrash),
                    ),
                  ),
          );
        },
      ),
    );
  }
}
