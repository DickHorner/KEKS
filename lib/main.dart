import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import 'keks_strings.dart';
import 'shopping_catalog.dart';
import 'shopping_list_store.dart';
import 'shopping_trip_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(KeksApp(store: LocalShoppingListStore(databaseFactory, 'keks.db')));
}

class KeksApp extends StatelessWidget {
  const KeksApp({super.key, required this.store, this.openSharing, this.onGenerateRoute});

  final ShoppingListStore store;
  final void Function(BuildContext, ShoppingList)? openSharing;
  final RouteFactory? onGenerateRoute;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'K.E.K.S.',
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('en'), Locale('de')],
      onGenerateRoute: onGenerateRoute,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF2D6A4F)),
      darkTheme: ThemeData(
        colorSchemeSeed: const Color(0xFF2D6A4F),
        brightness: Brightness.dark,
      ),
      home: ShoppingListPage(store: store, openSharing: openSharing),
    );
  }
}

class ShoppingListPage extends StatefulWidget {
  const ShoppingListPage({super.key, required this.store, this.openSharing});

  final ShoppingListStore store;
  final void Function(BuildContext, ShoppingList)? openSharing;

  @override
  State<ShoppingListPage> createState() => _ShoppingListPageState();
}

class _ShoppingListPageState extends State<ShoppingListPage> {
  final _controller = TextEditingController();
  final _inputFocus = FocusNode();
  List<ShoppingList> _lists = [];
  String? _listId;
  List<ShoppingItem>? _items;
  ShoppingCatalog? _catalog;
  bool _loadFailed = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _inputFocus.addListener(_inputFocusChanged);
    _loadItems();
  }

  void _inputFocusChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadItems() async {
    try {
      ShoppingCatalog? catalog;
      try {
        catalog = _catalog ?? await ShoppingCatalog.load();
      } catch (error) {
        debugPrint('Could not load shopping catalog: $error');
      }
      final lists = await widget.store.loadLists();
      final selection = await widget.store.selectedListId();
      final listId = lists.any((list) => list.uuid == selection)
          ? selection!
          : lists.first.uuid;
      final items = await widget.store.loadItems(listId);
      if (!mounted) return;
      setState(() {
        _loadFailed = false;
        _lists = lists;
        _listId = listId;
        _items = items;
        _catalog = catalog;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadFailed = true);
    }
  }

  Future<void> _selectList(String listId) async {
    if (_saving || listId == _listId) return;
    _inputFocus.unfocus();
    final input = _controller.text;
    setState(() => _saving = true);
    try {
      final items = await widget.store.selectList(listId);
      if (!mounted) return;
      setState(() {
        _listId = listId;
        _items = items;
      });
      if (_controller.text == input) _controller.clear();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(KeksStrings.of(context).loadFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _createList() async {
    if (_saving || _items == null) return;
    _inputFocus.unfocus();
    final strings = KeksStrings.of(context);
    final formKey = GlobalKey<FormState>();
    var title = '';
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.newList),
        content: Form(
          key: formKey,
          child: TextFormField(
            autofocus: true,
            decoration: InputDecoration(labelText: strings.listName),
            validator: (value) => (value ?? '').trim().isEmpty
                ? strings.enterListName
                : null,
            onSaved: (value) => title = value!.trim(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(strings.cancel),
          ),
          TextButton(
            onPressed: () {
              final form = formKey.currentState!;
              if (!form.validate()) return;
              form.save();
              Navigator.of(dialogContext).pop(title);
            },
            child: Text(strings.create),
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
          SnackBar(content: Text(KeksStrings.of(context).createFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addItem(String name, {String? department}) async {
    if (_saving || name.trim().isEmpty) return;
    final input = _controller.text;
    setState(() => _saving = true);
    try {
      final item = await widget.store.addItem(_listId!, name, department: department);
      if (!mounted) return;
      setState(() {
        final index = _items!.indexWhere((entry) => entry.name == item.name);
        if (index == -1) {
          _items!.add(item);
        } else {
          _items![index] = item;
        }
      });
      if (_controller.text == input) _controller.clear();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(KeksStrings.of(context).saveFailed)),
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
          department: item.department,
          note: item.note,
        );
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(KeksStrings.of(context).saveFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _departmentOf(ShoppingItem item) => item.department ??
      _catalog?.lookup(item.name)?.department ?? 'other';

  Future<void> _editDetails(ShoppingItem item) async {
    if (_saving) return;
    _inputFocus.unfocus();
    final strings = KeksStrings.of(context);
    final formKey = GlobalKey<FormState>();
    final unitField = GlobalKey<FormFieldState<String>>();
    var quantity = item.quantity;
    var unit = item.unit;
    var department = item.department;
    var note = item.note;
    final amount = await showDialog<
        ({int? quantity, String unit, String? department, String note})>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(item.name),
        scrollable: true,
        content: StatefulBuilder(
          builder: (context, setDialogState) {
            final hints = _catalog?.unitHints(item.name, department) ?? [];
            return Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    initialValue: quantity?.toString() ?? '',
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: strings.quantityOptional),
                    validator: (value) {
                      final input = (value ?? '').trim();
                      if (input.isEmpty) return null;
                      final number = int.tryParse(input, radix: 10);
                      return number == null || number <= 0
                          ? strings.positiveQuantity
                          : null;
                    },
                    onSaved: (value) => quantity = int.tryParse((value ?? '').trim(), radix: 10),
                  ),
                  TextFormField(
                    key: unitField,
                    initialValue: unit,
                    decoration: InputDecoration(labelText: strings.unit),
                    onSaved: (value) => unit = (value ?? '').trim(),
                  ),
                  if (hints.isNotEmpty)
                    Wrap(
                      spacing: 4,
                      children: [
                        for (final hint in hints)
                          TextButton(
                            key: ValueKey('unit:$hint'),
                            onPressed: () => unitField.currentState!.didChange(
                              strings.purchaseUnit(hint),
                            ),
                            child: Text(strings.purchaseUnit(hint)),
                          ),
                      ],
                    ),
                  DropdownButtonFormField<String>(
                    initialValue: department ?? _departmentOf(item),
                    isExpanded: true,
                    decoration: InputDecoration(labelText: strings.departmentLabel),
                    items: [
                      for (final id in ShoppingCatalog.departments)
                        DropdownMenuItem(value: id, child: Text(strings.department(id))),
                    ],
                    onChanged: (value) => setDialogState(() => department = value),
                  ),
                  TextFormField(
                    key: const ValueKey('item-note'),
                    initialValue: note,
                    decoration: InputDecoration(labelText: strings.note),
                    textCapitalization: TextCapitalization.sentences,
                    minLines: 1,
                    maxLines: 3,
                    onSaved: (value) => note = (value ?? '').trim(),
                  ),
                ],
              ),
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(strings.cancel),
          ),
          TextButton(
            onPressed: () {
              final form = formKey.currentState!;
              if (!form.validate()) return;
              form.save();
              Navigator.of(dialogContext).pop((
                quantity: quantity, unit: unit, department: department, note: note,
              ));
            },
            child: Text(strings.save),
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
        department: amount.department,
        note: amount.note,
      );
      if (!mounted) return;
      setState(() {
        _items![index] = (
          name: item.name,
          status: item.status,
          quantity: amount.quantity,
          unit: amount.unit,
          department: amount.department,
          note: amount.note,
        );
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(KeksStrings.of(context).detailsFailed)),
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
                department: item.department,
                note: item.note,
              )
            else
              item,
        ];
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(KeksStrings.of(context).clearFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _inputFocus.removeListener(_inputFocusChanged);
    _inputFocus.dispose();
    _controller.dispose();
    super.dispose();
  }


  String _listTitle(ShoppingList list, KeksStrings strings) {
    // The existing database creates its first list with this fixed title.
    // Localize its display only; never translate a user's own list names.
    if (list.uuid == _lists.first.uuid && list.title == 'Shopping list') {
      return strings.shoppingList;
    }
    return list.title;
  }

  Future<void> _openTrip() async {
    _inputFocus.unfocus();
    final strings = KeksStrings.of(context);
    final list = await showModalBottomSheet<ShoppingList>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(title: Text(strings.chooseTripList)),
            for (final list in _lists)
              ListTile(
                title: Text(_listTitle(list, strings)),
                onTap: () => Navigator.pop(context, list),
              ),
          ],
        ),
      ),
    );
    if (!mounted || list == null) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (context) => ShoppingTripPage(
        store: widget.store,
        listId: list.uuid,
        title: _listTitle(list, KeksStrings.of(context)),
        catalog: _catalog,
      ),
    ));
    if (!mounted) return;
    setState(() => _items = null);
    await _loadItems();
  }

  void _openTripHistory() {
    _inputFocus.unfocus();
    final list = _lists.singleWhere((list) => list.uuid == _listId);
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (context) => ShoppingTripHistoryPage(
        store: widget.store,
        listId: list.uuid,
        catalog: _catalog,
      ),
    ));
  }

  Widget _itemRow(BuildContext context, ShoppingItem item, KeksStrings strings) {
    final theme = Theme.of(context);
    final checked = item.status == ShoppingItemStatus.confirmed;
    final amount = strings.amountText(item);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: CheckboxListTile(
                title: Text(
                  strings.itemName(item, _catalog),
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: checked ? theme.colorScheme.onSurfaceVariant : null,
                    decoration: checked ? TextDecoration.lineThrough : null,
                  ),
                ),
                subtitle: item.note.isEmpty ? null : Text(item.note),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: const EdgeInsets.only(left: 4, right: 8),
                dense: true,
                value: checked,
                onChanged: _saving
                    ? null
                    : (value) => _setChecked(item, value ?? false),
              ),
            ),
            Tooltip(
              message: strings.editDetails(item.name),
              child: TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: _saving ? null : () => _editDetails(item),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 112),
                  child: Text(
                    amount.isEmpty ? strings.details : amount,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
        const Divider(height: 1, indent: 16, endIndent: 16),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = KeksStrings.of(context);
    final theme = Theme.of(context);
    final items = _items;
    final useIconActions =
        MediaQuery.sizeOf(context).width <
        20 * MediaQuery.textScalerOf(context).scale(14);
    final createList = _saving || items == null ? null : _createList;
    final pending = items
        ?.where((item) => item.status == ShoppingItemStatus.visible)
        .toList() ?? <ShoppingItem>[];
    final completed = items
        ?.where((item) => item.status == ShoppingItemStatus.confirmed)
        .toList() ?? <ShoppingItem>[];
    final query = ShoppingCatalog.normalizeName(_controller.text);
    final addItem = _saving || query.isEmpty
        ? null
        : () => _addItem(_controller.text);
    final suggestions = items == null || (!_inputFocus.hasFocus && query.isEmpty)
        ? <ShoppingItem>[]
        : (items
            .where((item) =>
                item.status == ShoppingItemStatus.hidden &&
                ShoppingCatalog.normalizeName(item.name).startsWith(query))
            .toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())))
            .take(5)
            .toList();

    final catalogSuggestions = _catalog?.suggest(
      _controller.text,
      Localizations.localeOf(context).languageCode,
      limit: 5 - suggestions.length,
      excludedNames: {
        for (final item in items ?? <ShoppingItem>[])
          ShoppingCatalog.normalizeName(item.name),
      },
    ) ?? <CatalogSuggestion>[];

    final groups = <String, List<ShoppingItem>>{};
    for (final item in pending) {
      (groups[_departmentOf(item)] ??= []).add(item);
    }

    Widget sectionTitle(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: items == null
            ? const Text('K.E.K.S.')
            : DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: _listId,
                  style: theme.textTheme.titleLarge,
                  items: [
                    for (final list in _lists)
                      DropdownMenuItem(
                        value: list.uuid,
                        child: Text(
                          _listTitle(list, strings),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: _saving
                      ? null
                      : (value) {
                          if (value != null) _selectList(value);
                        },
                ),
              ),
        actions: [
          if (widget.openSharing != null)
            IconButton(
              icon: const Icon(Icons.share),
              tooltip: strings.listSharing,
              onPressed: _saving || items == null
                  ? null
                  : () => widget.openSharing!(
                      context,
                      _lists.singleWhere((list) => list.uuid == _listId),
                    ),
            ),
          if (useIconActions)
            IconButton(
              onPressed: createList,
              tooltip: strings.newList,
              icon: const Icon(Icons.playlist_add),
            )
          else
            TextButton(onPressed: createList, child: Text(strings.newList)),
          PopupMenuButton<bool>(
            enabled: !_saving && items != null,
            onSelected: (start) {
              if (start) {
                _openTrip();
              } else {
                _openTripHistory();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(value: true, child: Text(strings.startTrip)),
              PopupMenuItem(value: false, child: Text(strings.tripHistory)),
            ],
          ),
        ],
      ),
      body: items == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: _loadFailed
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(strings.loadFailed, textAlign: TextAlign.center),
                          TextButton(
                            onPressed: () {
                              setState(() => _loadFailed = false);
                              _loadItems();
                            },
                            child: Text(strings.retry),
                          ),
                        ],
                      )
                    : Text(strings.loading),
              ),
            )
          : SafeArea(
              top: false,
              child: Column(
                children: [
                  Expanded(
                    child: CustomScrollView(
                      slivers: [
                        if (suggestions.isNotEmpty) ...[
                          SliverToBoxAdapter(
                            child: sectionTitle(strings.previousPurchases),
                          ),
                          SliverList.builder(
                            itemCount: suggestions.length,
                            itemBuilder: (context, index) {
                              final item = suggestions[index];
                              return ListTile(
                                key: ValueKey('history:${item.name}'),
                                dense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                title: Text(strings.itemName(item, _catalog)),
                                subtitle: item.note.isEmpty ? null : Text(item.note),
                                trailing: Text(
                                  strings.amountText(item),
                                  style: theme.textTheme.bodyMedium,
                                ),
                                onTap: _saving ? null : () => _addItem(item.name),
                              );
                            },
                          ),
                        ],
                        if (_catalog == null)
                          SliverToBoxAdapter(
                            child: sectionTitle(strings.catalogUnavailable),
                          ),
                        if (catalogSuggestions.isNotEmpty) ...[
                          SliverToBoxAdapter(
                            child: sectionTitle(strings.catalogSuggestions),
                          ),
                          SliverList.builder(
                            itemCount: catalogSuggestions.length,
                            itemBuilder: (context, index) {
                              final suggestion = catalogSuggestions[index];
                              final product = suggestion.product;
                              final ambiguous = _catalog!.lookup(suggestion.name) == null;
                              return ListTile(
                                key: ValueKey('catalog:${product.id}'),
                                dense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                title: Text(suggestion.name),
                                subtitle: Text(strings.department(product.department)),
                                trailing: ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 112),
                                  child: Text(
                                    ambiguous
                                        ? _catalog!.unitHints(suggestion.name, product.department)
                                            .map(strings.purchaseUnit).join(' / ')
                                        : strings.purchaseUnit(product.units.first),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                onTap: _saving ? null : () => _addItem(
                                  suggestion.name,
                                  department: ambiguous ? product.department : null,
                                ),
                              );
                            },
                          ),
                        ],
                        SliverToBoxAdapter(
                          child: sectionTitle(strings.openCount(pending.length)),
                        ),
                        if (pending.isEmpty)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    completed.isEmpty
                                        ? strings.emptyList
                                        : strings.allDone,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  if (completed.isEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(strings.emptyHint),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        for (final department in ShoppingCatalog.departments)
                          if (groups.containsKey(department)) ...[
                            SliverToBoxAdapter(
                              child: sectionTitle(strings.department(department)),
                            ),
                            SliverList.builder(
                              itemCount: groups[department]!.length,
                              itemBuilder: (context, index) =>
                                  _itemRow(context, groups[department]![index], strings),
                            ),
                          ],
                        if (completed.isNotEmpty) ...[
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(20, 16, 12, 0),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      strings.completedCount(completed.length),
                                      style: theme.textTheme.titleSmall?.copyWith(
                                        color: theme.colorScheme.onSurfaceVariant,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Tooltip(
                                    message: strings.clearCompleted,
                                    child: TextButton(
                                      onPressed: _saving ? null : _clearConfirmed,
                                      child: Text(strings.clear),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          SliverList.builder(
                            itemCount: completed.length,
                            itemBuilder: (context, index) =>
                                _itemRow(context, completed[index], strings),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
      bottomNavigationBar: items == null
          ? null
          : Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _controller,
                              focusNode: _inputFocus,
                              textInputAction: TextInputAction.done,
                              textCapitalization: TextCapitalization.sentences,
                              onChanged: (_) => setState(() {}),
                              onEditingComplete: () {},
                              onSubmitted: _addItem,
                              decoration: InputDecoration(
                                hintText: strings.addItem,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (useIconActions)
                            IconButton.filled(
                              onPressed: addItem,
                              tooltip: strings.add,
                              icon: const Icon(Icons.add),
                            )
                          else
                            FilledButton(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(64, 48),
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                              ),
                              onPressed: addItem,
                              child: Text(strings.add),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
