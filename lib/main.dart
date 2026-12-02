import 'package:material_ui/material_ui.dart';

void main() => runApp(const KeksApp());

class KeksApp extends StatelessWidget {
  const KeksApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'K.E.K.S.',
      theme: ThemeData(colorSchemeSeed: Colors.orange),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.orange,
        brightness: Brightness.dark,
      ),
      home: const ShoppingListPage(),
    );
  }
}

class ShoppingListPage extends StatefulWidget {
  const ShoppingListPage({super.key});

  @override
  State<ShoppingListPage> createState() => _ShoppingListPageState();
}

class _ShoppingListPageState extends State<ShoppingListPage> {
  final _controller = TextEditingController();
  final _items = <({String name, bool checked})>[];

  void _addItem() {
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    setState(() => _items.add((name: name, checked: false)));
    _controller.clear();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('K.E.K.S.')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _controller,
              onSubmitted: (_) => _addItem(),
              decoration: InputDecoration(
                labelText: 'Add item',
                suffixIcon: IconButton(
                  onPressed: _addItem,
                  tooltip: 'Add item',
                  icon: const Icon(Icons.add),
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _items.length,
              itemBuilder: (context, index) {
                final item = _items[index];
                return CheckboxListTile(
                  title: Text(item.name),
                  value: item.checked,
                  onChanged: (value) => setState(() {
                    _items[index] = (name: item.name, checked: value ?? false);
                  }),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
