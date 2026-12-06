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

  Future<void> _addItem(String name) async {
    if (_saving || name.trim().isEmpty) return;
    setState(() => _saving = true);
    try {
      final item = await widget.store.addItem(_listId!, name);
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

  Future<void> _setChecked(ShoppingItem item, bool checked) async {
    if (_saving) return;
    final index = _items!.indexOf(item);
    setState(() => _saving = true);
    try {
      final status = checked
          ? ShoppingItemStatus.confirmed
          : ShoppingItemStatus.visible;
      await widget.store.setStatus(_listId!, item.name, status);
      if (!mounted) return;
      setState(() {
        _items![index] = (
          name: item.name,
          status: status,
          quantity: item.quantity,
          unit: item.unit,
        );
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

  Future<void> _editQuantity(ShoppingItem item) async {
    if (_saving) return;
    final formKey = GlobalKey<FormState>();
    var quantity = item.quantity;
    var unit = item.unit;
    final amount = await showDialog<({int quantity, String unit})>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(item.name),
        scrollable: true,
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: quantity.toString(),
                autofocus: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Quantity'),
                validator: (value) {
                  final number = int.tryParse(value ?? '', radix: 10);
                  return number == null || number <= 0
                      ? 'Enter a positive whole number.'
                      : null;
                },
                onSaved: (value) => quantity = int.parse(value!, radix: 10),
              ),
              TextFormField(
                initialValue: unit,
                decoration: const InputDecoration(labelText: 'Unit (optional)'),
                onSaved: (value) => unit = (value ?? '').trim(),
              ),
            ],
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
              Navigator.of(dialogContext).pop((quantity: quantity, unit: unit));
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (!mounted || amount == null) return;
    final index = _items!.indexOf(item);
    setState(() => _saving = true);
    try {
      await widget.store.setQuantity(
        _listId!, item.name, amount.quantity, amount.unit,
      );
      if (!mounted) return;
      setState(() {
        _items![index] = (
          name: item.name,
          status: item.status,
          quantity: amount.quantity,
          unit: amount.unit,
        );
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save quantity. Try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _clearConfirmed() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.store.clearConfirmed(_listId!);
      if (!mounted) return;
      setState(() {
        _items = [
          for (final item in _items!)
            if (item.status == ShoppingItemStatus.confirmed)
              (
                name: item.name,
                status: ShoppingItemStatus.hidden,
                quantity: item.quantity,
                unit: item.unit,
              )
            else
              item,
        ];
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not clear completed items. Try again.')),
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
    final activeItems = items
        ?.where((item) => item.status != ShoppingItemStatus.hidden)
        .toList();
    final query = _controller.text.trim().toLowerCase();
    final suggestions = query.isEmpty || items == null
        ? <String>[]
        : (items
            .where((item) =>
                item.status == ShoppingItemStatus.hidden &&
                item.name.toLowerCase().startsWith(query))
            .map((item) => item.name)
            .toList()
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())));
    return Scaffold(
      appBar: AppBar(
        title: const Text('K.E.K.S.'),
        actions: [
          IconButton(
            onPressed: _saving || items == null ||
                    !items.any((item) => item.status == ShoppingItemStatus.confirmed)
                ? null
                : _clearConfirmed,
            tooltip: 'Clear completed items',
            icon: const Icon(Icons.done_all),
          ),
          IconButton(
            onPressed: _saving || items == null ? null : _createList,
            tooltip: 'New list',
            icon: const Icon(Icons.playlist_add),
          ),
        ],
      ),
      body: activeItems == null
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
                  onChanged: (_) => setState(() {}),
                  onSubmitted: _addItem,
                  decoration: InputDecoration(
                    labelText: 'Add item',
                    suffixIcon: IconButton(
                      onPressed: _saving ? null : () => _addItem(_controller.text),
                      tooltip: 'Add item',
                      icon: const Icon(Icons.add),
                    ),
                  ),
                ),
              ),
              if (suggestions.isNotEmpty)
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (final name in suggestions.take(5))
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            label: Text(name),
                            onPressed: _saving ? null : () => _addItem(name),
                          ),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child: ListView.builder(
                  itemCount: activeItems.length,
                  itemBuilder: (context, index) {
                    final item = activeItems[index];
                    return Row(
                      children: [
                        Expanded(
                          child: CheckboxListTile(
                            title: Text(item.name),
                            value: item.status == ShoppingItemStatus.confirmed,
                            onChanged: _saving
                                ? null
                                : (value) => _setChecked(item, value ?? false),
                          ),
                        ),
                        Tooltip(
                          message: 'Edit quantity for ${item.name}',
                          child: TextButton(
                            onPressed: _saving ? null : () => _editQuantity(item),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 96),
                              child: Text(
                                '${item.quantity} ${item.unit}'.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
    );
  }
}
