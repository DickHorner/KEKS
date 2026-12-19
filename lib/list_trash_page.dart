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

  Future<void> _change(Future<void> Function() change) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await change();
      if (mounted) setState(() => _lists = widget.store.loadTrashedLists());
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
      child: Scaffold(
        appBar: AppBar(title: Text(strings.trash)),
        body: FutureBuilder<List<ShoppingList>>(
          future: _lists,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(strings.loadFailed),
                    TextButton(
                      onPressed: () => setState(() => _lists = widget.store.loadTrashedLists()),
                      child: Text(strings.retry),
                    ),
                  ],
                ),
              );
            }
            final lists = snapshot.data!;
            if (lists.isEmpty) return Center(child: Text(strings.trashEmpty));
            return SafeArea(
              child: Column(
                children: [
                  Expanded(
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
                  ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: FilledButton(
                      onPressed: _saving ? null : _emptyTrash,
                      child: Text(strings.emptyTrash),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
