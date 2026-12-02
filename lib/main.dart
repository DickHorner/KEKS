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
      final items = await widget.store.loadItems();
      if (!mounted) return;
      setState(() => _items = items);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadFailed = true);
    }
  }

  Future<void> _addItem() async {
    if (_saving || _controller.text.trim().isEmpty) return;
    setState(() => _saving = true);
    try {
      final item = await widget.store.addItem(_controller.text);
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
      await widget.store.setStatus(item.name, status);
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
      appBar: AppBar(title: const Text('K.E.K.S.')),
      body: items == null
          ? Center(
              child: Text(_loadFailed
                  ? 'Could not open shopping list. Restart the app to try again.'
                  : 'Loading shopping list…'),
            )
          : Column(
            children: [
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
