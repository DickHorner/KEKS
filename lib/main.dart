import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import 'shopping_list_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(KeksApp(store: LocalShoppingListStore(databaseFactory, 'keks.db')));
}

class KeksApp extends StatelessWidget {
  const KeksApp({super.key, required this.store});

  final ShoppingListStore store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'K.E.K.S.',
      theme: ThemeData(colorSchemeSeed: Colors.orange),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.orange,
        brightness: Brightness.dark,
      ),
      home: ShoppingListPage(store: store),
    );
  }
}

class ShoppingListPage extends StatefulWidget {
  const ShoppingListPage({super.key, required this.store});

  final ShoppingListStore store;

  @override
  State<ShoppingListPage> createState() => _ShoppingListPageState();
}

class _ShoppingListPageState extends State<ShoppingListPage> {
  final _controller = TextEditingController();
  List<ShoppingList> _lists = [];
  String? _listId;
  List<ShoppingItem>? _items;
  bool _loadFailed = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  Future<void> _loadItems() async {
    try {
      final lists = await widget.store.loadLists();
      final listId = lists.first.uuid;
      final items = await widget.store.loadItems(listId);
      if (!mounted) return;
      setState(() {
        _lists = lists;
        _listId = listId;
        _items = items;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadFailed = true);
    }
  }

  Future<void> _selectList(String listId) async {
    if (_saving || listId == _listId) return;
    setState(() => _saving = true);
    try {
      final items = await widget.store.loadItems(listId);
      if (!mounted) return;
      setState(() {
        _listId = listId;
        _items = items;
      });
      _controller.clear();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open shopping list. Try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _createList() async {
    if (_saving || _items == null) return;
    final formKey = GlobalKey<FormState>();
    var title = '';
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('New list'),
        content: Form(
          key: formKey,
          child: TextFormField(
            autofocus: true,
            decoration: const InputDecoration(labelText: 'List name'),
            validator: (value) => (value ?? '').trim().isEmpty
                ? 'Enter a list name.'
                : null,
            onSaved: (value) => title = value!.trim(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final form = formKey.currentState!;
              if (!form.validate()) return;
              form.save();
              Navigator.of(dialogContext).pop(title);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (!mounted || name == null) return;
    setState(() => _saving = true);
    try {
      final list = await widget.store.createList(name);
      if (!mounted) return;
      setState(() {
        _lists.add(list);
        _listId = list.uuid;
        _items = [];
      });
      _controller.clear();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not create list. Try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addItem() async {
    if (_saving || _controller.text.trim().isEmpty) return;
    setState(() => _saving = true);
    try {
      final item = await widget.store.addItem(_listId!, _controller.text);
      if (!mounted) return;
      setState(() {
        final index = _items!.indexWhere((entry) => entry.name == item.name);
        if (index == -1) {
          _items!.add(item);
        } else {
          _items![index] = item;
        }
      });
      _controller.clear();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save item. Try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _setChecked(int index, bool checked) async {
    if (_saving) return;
    final item = _items![index];
    setState(() => _saving = true);
    try {
      final status = checked
          ? ShoppingItemStatus.confirmed
          : ShoppingItemStatus.visible;
      await widget.store.setStatus(_listId!, item.name, status);
      if (!mounted) return;
      setState(() {
        _items![index] = (name: item.name, status: status);
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save item. Try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: AppBar(
        title: const Text('K.E.K.S.'),
        actions: [
          IconButton(
            onPressed: _saving || items == null ? null : _createList,
            tooltip: 'New list',
            icon: const Icon(Icons.playlist_add),
          ),
        ],
      ),
      body: items == null
          ? Center(
              child: Text(_loadFailed
                  ? 'Could not open shopping list. Restart the app to try again.'
                  : 'Loading shopping list…'),
            )
          : Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: _listId,
                  items: [
                    for (final list in _lists)
                      DropdownMenuItem(
                        value: list.uuid,
                        child: Text(list.title, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: _saving
                      ? null
                      : (value) {
                          if (value != null) _selectList(value);
                        },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  controller: _controller,
                  enabled: !_saving,
                  onSubmitted: (_) => _addItem(),
                  decoration: InputDecoration(
                    labelText: 'Add item',
                    suffixIcon: IconButton(
                      onPressed: _saving ? null : _addItem,
                      tooltip: 'Add item',
                      icon: const Icon(Icons.add),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return CheckboxListTile(
                      title: Text(item.name),
                      value: item.status == ShoppingItemStatus.confirmed,
                      onChanged: _saving
                          ? null
                          : (value) => _setChecked(index, value ?? false),
                    );
                  },
                ),
              ),
            ],
          ),
    );
  }
}
