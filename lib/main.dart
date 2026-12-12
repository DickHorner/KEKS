import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import 'keks_strings.dart';
import 'shared_list_access.dart';
import 'shopping_catalog.dart';
import 'shopping_list_store.dart';
import 'shopping_trip_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(KeksApp(store: LocalShoppingListStore(databaseFactory, 'keks.db')));
}

class KeksApp extends StatelessWidget {
  const KeksApp({
    super.key,
    required this.store,
    this.sharedLists,
    this.openSharing,
    this.onGenerateRoute,
  });

  final ShoppingListStore store;
  final SharedListAccess? sharedLists;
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
      home: ShoppingListPage(
        store: store,
        sharedLists: sharedLists,
        openSharing: openSharing,
      ),
    );
  }
}

class ShoppingListPage extends StatefulWidget {
  const ShoppingListPage({
    super.key,
    required this.store,
    this.sharedLists,
    this.openSharing,
  });

  final ShoppingListStore store;
  final SharedListAccess? sharedLists;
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
  Map<String, SharedListReference> _references = {};
  SharedListReference? get _sharedReference => _references[_listId];
  SharedListSnapshot? _sharedSnapshot;
  StreamSubscription<SharedListSnapshot>? _sharedSubscription;
  int _viewGeneration = 0;
  ({
    String listId,
    String name,
    ShoppingItemDetails details,
    ShoppingItem? before,
  })? _failedAdd;

  @override
  void initState() {
    super.initState();
    _inputFocus.addListener(_inputFocusChanged);
    widget.sharedLists?.addListener(_loadItems);
    _loadItems();
  }

  @override
  void didUpdateWidget(covariant ShoppingListPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sharedLists != widget.sharedLists) {
      oldWidget.sharedLists?.removeListener(_loadItems);
      widget.sharedLists?.addListener(_loadItems);
      _loadItems();
    }
  }

  void _inputFocusChanged() {
    if (mounted) setState(() {});
  }

  void _stopWatching() {
    _viewGeneration++;
    unawaited(_sharedSubscription?.cancel());
    _sharedSubscription = null;
  }

  void _watchShared(SharedListReference reference) {
    final generation = _viewGeneration;
    _sharedSubscription = widget.sharedLists!.watch(reference).listen(
      (snapshot) {
        if (!mounted || generation != _viewGeneration) return;
        setState(() {
          _sharedSnapshot = snapshot;
          _items = snapshot.items;
          _loadFailed = false;
        });
      },
      onError: (Object error) {
        if (!mounted || generation != _viewGeneration) return;
        debugPrint('Could not open shared shopping list: $error');
        setState(() {
          _items = null;
          _sharedSnapshot = null;
          _loadFailed = true;
        });
      },
      cancelOnError: true,
    );
  }

  Future<void> _loadItems() async {
    _stopWatching();
    final generation = _viewGeneration;
    final previous = _listId;
    setState(() {
      _saving = true;
      _items = null;
      _lists = [];
      _listId = null;
      _references = {};
      _sharedSnapshot = null;
      _loadFailed = false;
    });
    try {
      ShoppingCatalog? catalog;
      try {
        catalog = _catalog ?? await ShoppingCatalog.load();
      } catch (error) {
        debugPrint('Could not load shopping catalog: $error');
      }
      final lists = await widget.store.loadLists();
      final sharedReferences = await widget.sharedLists?.loadReferences() ??
          <SharedListReference>[];
      final references = {
        for (final reference in sharedReferences) reference.localId: reference,
      };
      final selection = await widget.store.selectedListId();
      final listId = lists.any((list) => list.uuid == selection)
          ? selection!
          : lists.first.uuid;
      final reference = references[listId];
      final items = reference == null
          ? await widget.store.loadItems(listId)
          : null;
      if (!mounted || generation != _viewGeneration) return;
      setState(() {
        _lists = lists;
        _listId = listId;
        _items = items;
        _catalog = catalog;
        _references = references;
      });
      if (previous != null && previous != listId) _controller.clear();
      if (reference != null) _watchShared(reference);
    } catch (error) {
      if (!mounted || generation != _viewGeneration) return;
      debugPrint('Could not load shopping lists: $error');
      setState(() => _loadFailed = true);
    } finally {
      if (mounted && generation == _viewGeneration) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _selectList(String listId) async {
    if (_saving || listId == _listId) return;
    _inputFocus.unfocus();
    final input = _controller.text;
    final generation = _viewGeneration;
    setState(() => _saving = true);
    try {
      final reference = _references[listId];
      List<ShoppingItem>? items;
      if (reference == null) {
        items = await widget.store.selectList(listId);
      } else {
        await widget.sharedLists!.selectList(listId);
      }
      if (!mounted || generation != _viewGeneration) return;
      _stopWatching();
      setState(() {
        _listId = listId;
        _items = items;
        _sharedSnapshot = null;
        _loadFailed = false;
        _saving = false;
      });
      if (_controller.text == input) _controller.clear();
      if (reference != null) _watchShared(reference);
    } catch (_) {
      if (mounted && generation == _viewGeneration) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(KeksStrings.of(context).loadFailed)),
        );
      }
    } finally {
      if (mounted && generation == _viewGeneration) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _createList() async {
    if (_saving || _lists.isEmpty) return;
    _inputFocus.unfocus();
    final generation = _viewGeneration;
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
    if (!mounted || name == null || generation != _viewGeneration) return;
    setState(() => _saving = true);
    try {
      final list = await widget.store.createList(name);
      if (!mounted || generation != _viewGeneration) return;
      _stopWatching();
      setState(() {
        _lists.add(list);
        _listId = list.uuid;
        _items = [];
        _sharedSnapshot = null;
        _loadFailed = false;
        _saving = false;
      });
      _controller.clear();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(KeksStrings.of(context).createFailed)),
        );
      }
    } finally {
      if (mounted && generation == _viewGeneration) {
        setState(() => _saving = false);
      }
    }
  }

  // Shared writes may await a server acknowledgement while offline. The
  // Firestore listener, not this future, owns the visible item snapshot.
  Future<bool> _writeShared(
    SharedListReference reference,
    Future<void> Function() write,
    String failure, {
    String? restoreInput,
  }) async {
    try {
      await write();
      return true;
    } catch (error) {
      if (!mounted) return false;
      debugPrint('Shared shopping list write failed: $error');
      if (_listId == reference.localId &&
          restoreInput != null && _controller.text.isEmpty) {
        setState(() => _controller.text = restoreInput);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure)),
      );
      return false;
    }
  }

  ShoppingItem _withStatus(ShoppingItem item, ShoppingItemStatus status) => (
    name: item.name, status: status, quantity: item.quantity,
    unit: item.unit, department: item.department, note: item.note,
  );

  Future<void> _addItem(String name, {String? department}) async {
    name = name.trim();
    if (_saving || _items == null || name.isEmpty) return;
    final listId = _listId!;
    final generation = _viewGeneration;
    final current = _items!.where((item) => item.name == name).singleOrNull;
    final failed = _failedAdd;
    final retry = failed?.listId == listId && failed?.name == name
        ? failed : null;
    final before = retry == null ? current : retry.before;
    final initial = (
      name: name,
      status: ShoppingItemStatus.visible,
      quantity: retry != null ? retry.details.quantity : before?.quantity,
      unit: retry?.details.unit ?? before?.unit ?? '',
      department: retry != null
          ? retry.details.department : before?.department ?? department,
      note: retry?.details.note ?? before?.note ?? '',
    );
    final focused = _inputFocus.hasFocus;
    final details = await _showDetails(initial, suggestMissingUnit: retry == null);
    if (!mounted || generation != _viewGeneration || _items == null) return;
    if (focused) _inputFocus.requestFocus();
    if (details == null) return;
    _failedAdd = null;
    final reference = _sharedReference;
    if (reference != null) {
      setState(() => _controller.clear());
      final saved = await _writeShared(
        reference,
        () => widget.sharedLists!.addItem(
          reference, name, details: details, before: before,
        ),
        KeksStrings.of(context).saveFailed,
        restoreInput: name,
      );
      if (!saved && mounted && generation == _viewGeneration &&
          _controller.text == name) {
        _failedAdd = (listId: listId, name: name, details: details, before: before);
      }
      return;
    }
    setState(() => _saving = true);
    try {
      final item = await widget.store.addItem(listId, name, details: details);
      if (!mounted || generation != _viewGeneration) return;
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
      if (mounted && generation == _viewGeneration) {
        _failedAdd = (listId: listId, name: name, details: details, before: before);
        setState(() => _controller.text = name);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(KeksStrings.of(context).saveFailed)),
        );
      }
    } finally {
      if (mounted && generation == _viewGeneration) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _setChecked(ShoppingItem item, bool checked) async {
    if (_saving || _items == null) return;
    final status = checked
        ? ShoppingItemStatus.confirmed
        : ShoppingItemStatus.visible;
    final reference = _sharedReference;
    if (reference != null) {
      await _writeShared(
        reference,
        () => widget.sharedLists!.updateItem(reference, item, _withStatus(item, status)),
        KeksStrings.of(context).saveFailed,
      );
      return;
    }
    final generation = _viewGeneration;
    final index = _items!.indexOf(item);
    setState(() => _saving = true);
    try {
      await widget.store.setStatus(_listId!, item.name, status);
      if (!mounted || generation != _viewGeneration) return;
      setState(() => _items![index] = _withStatus(item, status));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(KeksStrings.of(context).saveFailed)),
        );
      }
    } finally {
      if (mounted && generation == _viewGeneration) {
        setState(() => _saving = false);
      }
    }
  }

  String _departmentOf(ShoppingItem item) => item.department ??
      _catalog?.lookup(item.name)?.department ?? 'other';

  Future<ShoppingItemDetails?> _showDetails(
    ShoppingItem item, {bool suggestMissingUnit = true}
  ) async {
    _inputFocus.unfocus();
    final strings = KeksStrings.of(context);
    final formKey = GlobalKey<FormState>();
    final unitField = GlobalKey<FormFieldState<String>>();
    var quantity = item.quantity;
    var department = item.department;
    String suggestedUnit() => strings.purchaseUnit(
      _catalog?.unitHints(item.name, department).firstOrNull ?? 'piece',
    );
    var unit = suggestMissingUnit && item.unit.isEmpty ? suggestedUnit() : item.unit;
    var unitEdited = !suggestMissingUnit || item.unit.isNotEmpty;
    var note = item.note;
    return showDialog<ShoppingItemDetails>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(item.name),
        scrollable: true,
        content: StatefulBuilder(
          builder: (context, setDialogState) {
            final choices = <String>{
              ...ShoppingCatalog.commonUnits,
              ...?_catalog?.unitHints(item.name, department),
            };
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
                    onChanged: (value) => setDialogState(() {
                      unit = value;
                      unitEdited = true;
                    }),
                    onSaved: (value) => unit = (value ?? '').trim(),
                  ),
                  Wrap(
                    spacing: 4,
                    children: [
                      for (final choice in choices)
                        ChoiceChip(
                          key: ValueKey('unit:$choice'),
                          label: Text(strings.purchaseUnit(choice)),
                          selected: strings.amountUnit(unit.trim(), 1) ==
                              strings.purchaseUnit(choice),
                          onSelected: (_) {
                            setDialogState(() {
                              unit = strings.purchaseUnit(choice);
                              unitEdited = true;
                              unitField.currentState!.didChange(unit);
                            });
                          },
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
                    onChanged: (value) => setDialogState(() {
                      department = value;
                      if (!unitEdited) {
                        unit = suggestedUnit();
                        unitField.currentState!.didChange(unit);
                      }
                    }),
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
  }

  Future<void> _editDetails(ShoppingItem item) async {
    if (_saving || _items == null) return;
    final generation = _viewGeneration;
    final amount = await _showDetails(item);
    if (!mounted || amount == null || _items == null ||
        generation != _viewGeneration) {
      return;
    }
    final edited = (
      name: item.name,
      status: item.status,
      quantity: amount.quantity,
      unit: amount.unit,
      department: amount.department,
      note: amount.note,
    );
    final reference = _sharedReference;
    if (reference != null) {
      await _writeShared(
        reference,
        () => widget.sharedLists!.updateItem(reference, item, edited),
        KeksStrings.of(context).detailsFailed,
      );
      return;
    }
    final index = _items!.indexOf(item);
    if (index < 0) return;
    setState(() => _saving = true);
    try {
      await widget.store.setQuantity(
        _listId!, item.name, amount.quantity, amount.unit,
        department: amount.department,
        note: amount.note,
      );
      if (!mounted || generation != _viewGeneration) return;
      setState(() => _items![index] = edited);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(KeksStrings.of(context).detailsFailed)),
        );
      }
    } finally {
      if (mounted && generation == _viewGeneration) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _clearConfirmed() async {
    if (_saving || _items == null) return;
    final reference = _sharedReference;
    if (reference != null) {
      final confirmed = _items!.where(
        (item) => item.status == ShoppingItemStatus.confirmed,
      ).toList();
      await _writeShared(
        reference,
        () async {
          await Future.wait([
            for (final item in confirmed)
              widget.sharedLists!.updateItem(
                reference, item, _withStatus(item, ShoppingItemStatus.hidden),
              ),
          ], eagerError: true);
        },
        KeksStrings.of(context).clearFailed,
      );
      return;
    }
    final generation = _viewGeneration;
    setState(() => _saving = true);
    try {
      await widget.store.clearConfirmed(_listId!);
      if (!mounted || generation != _viewGeneration) return;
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
      if (mounted && generation == _viewGeneration) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  void dispose() {
    widget.sharedLists?.removeListener(_loadItems);
    _stopWatching();
    _inputFocus.removeListener(_inputFocusChanged);
    _inputFocus.dispose();
    _controller.dispose();
    super.dispose();
  }


  String _listTitle(ShoppingList list, KeksStrings strings) {
    // The existing database creates its first list with this fixed title.
    // Localize its display only; never translate a user's own list names.
    final title = list.uuid == _lists.firstOrNull?.uuid && list.title == 'Shopping list'
        ? strings.shoppingList
        : list.title;
    return _references.containsKey(list.uuid)
        ? strings.sharedListTitle(title)
        : title;
  }

  Future<void> _openTrip() async {
    if (_saving || _lists.isEmpty) return;
    _inputFocus.unfocus();
    final strings = KeksStrings.of(context);
    final generation = _viewGeneration;
    final list = await showModalBottomSheet<ShoppingList>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(title: Text(strings.chooseTripList)),
            for (final list in _lists)
              if (!_references.containsKey(list.uuid))
                ListTile(
                  title: Text(_listTitle(list, strings)),
                  onTap: () => Navigator.pop(context, list),
                ),
          ],
        ),
      ),
    );
    if (!mounted || list == null || generation != _viewGeneration ||
        _references.containsKey(list.uuid)) {
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (context) => ShoppingTripPage(
        store: widget.store,
        listId: list.uuid,
        title: _listTitle(list, KeksStrings.of(context)),
        catalog: _catalog,
      ),
    ));
    if (!mounted) return;
    await _loadItems();
  }

  void _openTripHistory() {
    if (_saving || _listId == null) return;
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

  void _openSharing() {
    if (_saving || _listId == null) return;
    _inputFocus.unfocus();
    widget.openSharing!(
      context, _lists.singleWhere((list) => list.uuid == _listId),
    );
  }

  Widget _itemRow(BuildContext context, ShoppingItem item, KeksStrings strings) {
    final theme = Theme.of(context);
    final checked = item.status == ShoppingItemStatus.confirmed;
    final amount = strings.amountText(item);
    return Column(
      children: [
        Row(
          children: [
            Tooltip(
              message: strings.checkItem(item.name, checked),
              child: Checkbox(
                key: ValueKey('item-check:${item.name}'),
                value: checked,
                onChanged: _saving
                    ? null
                    : (value) => _setChecked(item, value ?? false),
              ),
            ),
            Expanded(
              child: ListTile(
                key: ValueKey('item:${item.name}'),
                title: Text(
                  strings.itemName(item, _catalog),
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: checked ? theme.colorScheme.onSurfaceVariant : null,
                    decoration: checked ? TextDecoration.lineThrough : null,
                  ),
                ),
                subtitle: item.note.isEmpty ? null : Text(item.note),
                contentPadding: const EdgeInsets.only(right: 8),
                dense: true,
                onTap: _saving ? null : () => _editDetails(item),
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
    final createList = _saving || _lists.isEmpty ? null : _createList;
    final shared = _sharedReference != null;
    final sharedSnapshot = _sharedSnapshot;
    final pending = items
        ?.where((item) => item.status == ShoppingItemStatus.visible)
        .toList() ?? <ShoppingItem>[];
    final completed = items
        ?.where((item) => item.status == ShoppingItemStatus.confirmed)
        .toList() ?? <ShoppingItem>[];
    final query = ShoppingCatalog.normalizeName(_controller.text);
    final addItem = _saving || items == null || query.isEmpty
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
        title: _lists.isEmpty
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
              onPressed: _saving || _lists.isEmpty ? null : _openSharing,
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
              PopupMenuItem(
                value: true,
                enabled: _lists.any((list) => !_references.containsKey(list.uuid)),
                child: Text(strings.startTrip),
              ),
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
                          Text(
                            shared ? strings.sharedUnavailable : strings.loadFailed,
                            textAlign: TextAlign.center,
                          ),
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
                  if (shared && sharedSnapshot != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Text(
                        sharedSnapshot.pendingWrites
                            ? strings.sharedPending
                            : sharedSnapshot.fromCache
                                ? strings.sharedCached
                                : strings.sharedConnected,
                        key: const ValueKey('shared-sync-state'),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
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
