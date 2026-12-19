import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import 'catalog_correction_page.dart';
import 'firestore_configuration.dart';
import 'firestore_shared_list_access.dart';
import 'keks_strings.dart';
import 'list_trash_page.dart';
import 'shared_list_access.dart';
import 'shared_list_invites.dart';
import 'sharing_page.dart';
import 'shopping_catalog.dart';
import 'shopping_list_store.dart';
import 'shopping_trip_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final store = LocalShoppingListStore(databaseFactory, 'keks.db');
  runApp(KeksApp.configured(
    store, const String.fromEnvironment('KEKS_FIREBASE_CONFIG'),
  ));
}

class KeksApp extends StatelessWidget {
  const KeksApp({
    super.key,
    required this.store,
    this.sharedLists,
    this.openSharing,
    this.onGenerateRoute,
  });

  factory KeksApp.configured(LocalShoppingListStore store, String config) {
    final options = cloudFirebaseOptions(config);
    if (options == null) return KeksApp(store: store);
    return KeksApp.withSharing(
      store: store,
      sharing: FirestoreSharedListAccess(store, () => connectCloudFirestore(options)),
    );
  }

  factory KeksApp.withSharing({
    required LocalShoppingListStore store,
    required FirestoreSharedListAccess sharing,
  }) => KeksApp(
    store: store,
    sharedLists: sharing,
    openSharing: (context, list) => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SharingPage(list: list, sharing: sharing),
      ),
    ),
    onGenerateRoute: (settings) {
      final link = settings.name;
      if (link == null || SharedListInvites.tokenFrom(link) == null) {
        return null;
      }
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => SharingPage(invitation: link, sharing: sharing),
      );
    },
  );

  final ShoppingListStore store;
  final SharedListAccess? sharedLists;
  final void Function(BuildContext, ShoppingList?)? openSharing;
  final RouteFactory? onGenerateRoute;

  @override
  Widget build(BuildContext context) {
    final home = ShoppingListPage(
      store: store,
      sharedLists: sharedLists,
      openSharing: openSharing,
    );
    return MaterialApp(
      title: 'K.E.K.S.',
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('en'), Locale('de')],
      routes: onGenerateRoute == null ? const {} : {'/': (_) => home},
      onGenerateRoute: onGenerateRoute,
      onGenerateInitialRoutes: onGenerateRoute == null ? null : (initialRoute) {
        final invitation = onGenerateRoute!(RouteSettings(name: initialRoute));
        return [
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: '/'),
            builder: (_) => home,
          ),
          ?invitation,
        ];
      },
      theme: ThemeData(colorSchemeSeed: const Color(0xFF2D6A4F)),
      darkTheme: ThemeData(
        colorSchemeSeed: const Color(0xFF2D6A4F),
        brightness: Brightness.dark,
      ),
      home: onGenerateRoute == null ? home : null,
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
  final void Function(BuildContext, ShoppingList?)? openSharing;

  @override
  State<ShoppingListPage> createState() => _ShoppingListPageState();
}

enum _ListAction { startTrip, tripHistory, correctCatalog, assortmentProfile, trashList, openTrash }

class _ShoppingListPageState extends State<ShoppingListPage> {
  final _controller = TextEditingController();
  final _inputFocus = FocusNode();
  List<ShoppingList> _lists = [];
  String? _listId;
  List<ShoppingItem>? _items;
  ItemPlacements _placements = {};
  ShoppingCatalog? _catalog;
  bool _loadFailed = false;
  bool _saving = false;
  Map<String, SharedListReference> _references = {};
  SharedListReference? get _sharedReference => _references[_listId];
  String get _profile => _lists.where((list) => list.uuid == _listId).singleOrNull?.profile ??
      ShoppingCatalog.defaultProfile;
  SharedListSnapshot? _sharedSnapshot;
  StreamSubscription<SharedListSnapshot>? _sharedSubscription;
  int _viewGeneration = 0;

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
        // cancelOnError can defer this callback until async cleanup finishes.
        // Invalidate the view and hide the failed snapshot before cleanup.
        setState(() {
          _items = null;
          _sharedSnapshot = null;
          _loadFailed = true;
          _saving = false;
        });
        _stopWatching();
      },
    );
  }

  Future<void> _loadItems() async {
    _stopWatching();
    final generation = _viewGeneration;
    final previous = _listId;
    setState(() {
      _saving = true;
      _items = null;
      _placements = {};
      _lists = [];
      _listId = null;
      _references = {};
      _sharedSnapshot = null;
      _loadFailed = false;
    });
    try {
      ShoppingCatalog? catalog;
      try {
        catalog = _catalog ?? await ShoppingCatalog.load(
          corrections: await widget.store.loadCatalogCorrections(),
        );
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
          : lists.firstOrNull?.uuid;
      final reference = references[listId];
      final ItemPlacements placements = listId == null
          ? {} : await widget.store.loadItemPlacements(listId);
      final items = listId != null && reference == null
          ? await widget.store.loadItems(listId)
          : null;
      if (!mounted || generation != _viewGeneration) return;
      setState(() {
        _lists = lists;
        _listId = listId;
        _items = items;
        _placements = placements;
        _catalog = _catalog ?? catalog;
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
      final placements = await widget.store.loadItemPlacements(listId);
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
        _placements = placements;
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
    if (_saving || (_loadFailed && _lists.isEmpty)) return;
    _inputFocus.unfocus();
    final generation = _viewGeneration;
    final strings = KeksStrings.of(context);
    final formKey = GlobalKey<FormState>();
    var title = '';
    var profile = ShoppingCatalog.defaultProfile;
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.newList),
        scrollable: true,
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                autofocus: true,
                decoration: InputDecoration(labelText: strings.listName),
                validator: (value) => (value ?? '').trim().isEmpty
                    ? strings.enterListName
                    : null,
                onSaved: (value) => title = value!.trim(),
              ),
              DropdownButtonFormField<String>(
                initialValue: profile,
                isExpanded: true,
                decoration: InputDecoration(labelText: strings.assortmentProfile),
                items: [
                  for (final id in ShoppingCatalog.assortmentProfiles)
                    DropdownMenuItem(value: id, child: Text(strings.relevanceProfile(id))),
                ],
                onChanged: (value) => profile = value!,
              ),
            ],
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
      final list = await widget.store.createList(name, profile: profile);
      if (!mounted || generation != _viewGeneration) return;
      _stopWatching();
      setState(() {
        _lists.add(list);
        _listId = list.uuid;
        _items = [];
        _placements = {};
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

  Future<void> _changeProfile() async {
    if (_saving || _listId == null) return;
    _inputFocus.unfocus();
    final list = _lists.singleWhere((list) => list.uuid == _listId);
    final generation = _viewGeneration;
    final strings = KeksStrings.of(context);
    final profile = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(title: Text(strings.assortmentProfile)),
            for (final id in ShoppingCatalog.assortmentProfiles)
              ListTile(
                title: Text(strings.relevanceProfile(id)),
                trailing: id == list.profile ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(context, id),
              ),
          ],
        ),
      ),
    );
    if (!mounted || profile == null || profile == list.profile ||
        generation != _viewGeneration) {
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.store.setListProfile(list.uuid, profile);
      if (!mounted || generation != _viewGeneration) return;
      setState(() {
        final index = _lists.indexWhere((entry) => entry.uuid == list.uuid);
        _lists[index] = (uuid: list.uuid, title: list.title, profile: profile);
      });
    } catch (_) {
      if (mounted && generation == _viewGeneration) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(strings.saveFailed)),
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
  Future<void> _writeShared(
    SharedListReference reference,
    Future<void> Function() write,
    String failure, {
    String? restoreInput,
  }) async {
    try {
      await write();
    } catch (error) {
      if (!mounted) return;
      debugPrint('Shared shopping list write failed: $error');
      if (_listId == reference.localId &&
          restoreInput != null && _controller.text.isEmpty) {
        setState(() => _controller.text = restoreInput);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure)),
      );
    }
  }

  void _rememberPlacement(String name, ItemPlacement? placement) {
    if (placement == null) return;
    if (placement.conceptId == null && placement.areas.isEmpty) {
      _placements.remove(name);
    } else {
      _placements[name] = placement;
    }
  }

  // This local write must finish before queuing remote item details. It
  // does not wait for an acknowledgement or change the shared snapshot.
  Future<bool> _saveSharedPlacement(
    SharedListReference reference, String name, ItemPlacement? placement,
    int generation, String failure,
  ) async {
    if (placement == null) return true;
    setState(() => _saving = true);
    try {
      await widget.store.setSharedItemPlacement(reference.localId, name, placement);
      if (!mounted || generation != _viewGeneration) return false;
      setState(() => _rememberPlacement(name, placement));
      return true;
    } catch (_) {
      if (mounted && generation == _viewGeneration) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(failure)));
      }
      return false;
    } finally {
      if (mounted && generation == _viewGeneration) {
        setState(() => _saving = false);
      }
    }
  }

  ShoppingItem _withStatus(ShoppingItem item, ShoppingItemStatus status) => (
    name: item.name, status: status, quantity: item.quantity,
    unit: item.unit, department: item.department, note: item.note,
  );

  Future<void> _addItem(String name, {String? conceptId}) async {
    name = name.trim();
    if (_saving || _items == null || name.isEmpty) return;
    final input = _controller.text;
    final generation = _viewGeneration;
    final restoreFocus = _inputFocus.hasFocus;
    final original = _items!.where((item) => item.name == name).singleOrNull;
    final draft = original ?? (
      name: name,
      status: ShoppingItemStatus.visible,
      quantity: null,
      unit: '',
      department: null,
      note: '',
    );
    final edit = await _showDetails(draft, adding: true,
      conceptId: original == null ? conceptId : null);
    if (!mounted || generation != _viewGeneration || _items == null) return;
    if (restoreFocus) _inputFocus.requestFocus();
    if (edit == null) return;
    final edited = edit.item;
    final placement = edit.placement;
    final details = (
      quantity: edited.quantity, unit: edited.unit, note: edited.note,
    );
    final reference = _sharedReference;
    if (reference != null) {
      if (!await _saveSharedPlacement(reference, name, placement, generation,
          KeksStrings.of(context).saveFailed)) {
        return;
      }
      if (!mounted || generation != _viewGeneration) return;
      setState(() => _controller.clear());
      await _writeShared(
        reference,
        () => widget.sharedLists!.addItem(
          reference, name,
          department: edited.department, details: details, before: original,
        ),
        KeksStrings.of(context).saveFailed,
        restoreInput: input.isEmpty ? name : input,
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final item = await widget.store.addItem(
        _listId!, name, department: edited.department, details: details,
        placement: placement,
      );
      if (!mounted || generation != _viewGeneration) return;
      setState(() {
        _rememberPlacement(name, placement);
        final index = _items!.indexWhere((entry) => entry.name == item.name);
        if (index == -1) {
          _items!.add(item);
        } else {
          _items![index] = item;
        }
      });
      if (_controller.text == input) _controller.clear();
    } catch (_) {
      if (mounted && generation == _viewGeneration) {
        if (_controller.text.isEmpty) _controller.text = name;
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

  Future<({ShoppingItem item, ItemPlacement? placement})?> _showDetails(
    ShoppingItem item, {bool adding = false, String? conceptId}
  ) async {
    _inputFocus.unfocus();
    final strings = KeksStrings.of(context);
    final formKey = GlobalKey<FormState>();
    final unitField = GlobalKey<FormFieldState<String>>();
    var quantity = item.quantity;
    var unit = item.unit;
    final department = item.department;
    var note = item.note;
    final profile = _profile;
    final catalog = _catalog;
    final previous = _placements[item.name] ?? emptyItemPlacement;
    var selectedConcept = conceptId ?? previous.conceptId;
    var changed = selectedConcept != previous.conceptId;
    final areas = Map<String, String>.of(previous.areas);
    final choices = catalog?.areaChoices(profile) ?? ShoppingCatalog.departments;
    var selectedArea = areas[profile] ??
        (department == null ? ShoppingCatalog.automaticArea : 'legacy');
    final products = {
      for (final product in catalog?.matchingProducts(item.name) ?? <CatalogProduct>[])
        product.id: product,
    };
    if (selectedConcept != null) {
      final product = catalog?.resolveProduct(item.name, conceptId: selectedConcept);
      if (product != null) products[product.id] = product;
    }
    List<String> unitHints() =>
        catalog?.unitHints(item.name, department, conceptId: selectedConcept) ?? [];
    var automaticUnit = adding && unit.isEmpty;
    if (automaticUnit) {
      unit = strings.purchaseUnit(unitHints().firstOrNull ?? ShoppingCatalog.quickUnits.first);
    }
    return showDialog<({ShoppingItem item, ItemPlacement? placement})>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(item.name),
        scrollable: true,
        content: StatefulBuilder(
          builder: (context, setDialogState) {
            final hints = {
              ...ShoppingCatalog.quickUnits,
              ...unitHints(),
            };
            final automatic = catalog?.groupFor(item.name, null, profile,
              placement: (conceptId: selectedConcept, areas: const {})) ?? 'other';
            final effective = catalog?.groupFor(item.name, department, profile,
              placement: (conceptId: selectedConcept, areas: areas)) ??
                department ?? 'other';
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
                    onChanged: (_) => automaticUnit = false,
                    onSaved: (value) => unit = (value ?? '').trim(),
                  ),
                  Wrap(
                    spacing: 4,
                    children: [
                      for (final hint in hints)
                        TextButton(
                          key: ValueKey('unit:$hint'),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () {
                            automaticUnit = false;
                            unitField.currentState!.didChange(strings.purchaseUnit(hint));
                          },
                          child: Text(strings.purchaseUnit(hint)),
                        ),
                    ],
                  ),
                  if (products.length > 1 || selectedConcept != null)
                    DropdownButtonFormField<String>(
                      key: const ValueKey('item-concept'),
                      initialValue: selectedConcept ?? '',
                      isExpanded: true,
                      decoration: InputDecoration(labelText: strings.itemConcept),
                      items: [
                        DropdownMenuItem(value: '', child: Text(strings.unresolvedConcept)),
                        for (final product in products.values)
                          DropdownMenuItem(value: product.id,
                            child: Text(strings.catalogName(product))),
                        if (selectedConcept != null && !products.containsKey(selectedConcept))
                          DropdownMenuItem(value: selectedConcept,
                            child: Text(strings.unavailableConcept)),
                      ],
                      onChanged: catalog == null ? null : (value) {
                        setDialogState(() {
                          selectedConcept = value == '' ? null : value;
                          changed = true;
                          if (automaticUnit) {
                            unitField.currentState!.didChange(strings.purchaseUnit(
                              unitHints().firstOrNull ?? ShoppingCatalog.quickUnits.first,
                            ));
                          }
                        });
                      },
                    ),
                  DropdownButtonFormField<String>(
                    key: const ValueKey('item-area'),
                    initialValue: selectedArea,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: strings.departmentLabel),
                    items: [
                      DropdownMenuItem(value: ShoppingCatalog.automaticArea,
                        child: Text(strings.automaticGroup(strings.shoppingGroup(automatic, catalog, profile)))),
                      if (department != null)
                        DropdownMenuItem(value: 'legacy',
                          child: Text(strings.legacyGroup(strings.shoppingGroup(department, catalog, profile)))),
                      for (final id in choices)
                        DropdownMenuItem(value: id, child: Text(strings.shoppingGroup(id, catalog, profile))),
                      if (selectedArea != ShoppingCatalog.automaticArea &&
                          selectedArea != 'legacy' && !choices.contains(selectedArea))
                        DropdownMenuItem(value: selectedArea,
                          child: Text('${strings.unavailableArea}: ${strings.shoppingGroup(effective, catalog, profile)}')),
                    ],
                    onChanged: catalog == null ? null : (value) {
                      if (value == null) return;
                      setDialogState(() {
                        selectedArea = value;
                        changed = true;
                        if (value == 'legacy' ||
                            (value == ShoppingCatalog.automaticArea && department == null)) {
                          areas.remove(profile);
                        } else {
                          areas[profile] = value;
                        }
                      });
                    },
                  ),
                  if (_sharedReference != null) Text(strings.localPlacement),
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
                item: (
                  name: item.name, status: item.status,
                  quantity: quantity, unit: unit, department: department, note: note,
                ),
                placement: changed ? (conceptId: selectedConcept, areas: areas) : null,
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
    final edit = await _showDetails(item);
    if (!mounted || edit == null || _items == null ||
        generation != _viewGeneration) {
      return;
    }
    final edited = edit.item;
    final placement = edit.placement;
    final reference = _sharedReference;
    if (reference != null) {
      if (!await _saveSharedPlacement(reference, item.name, placement, generation,
          KeksStrings.of(context).detailsFailed)) {
        return;
      }
      if (!mounted || generation != _viewGeneration || edited == item) return;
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
        _listId!, item.name, edited.quantity, edited.unit,
        department: edited.department,
        note: edited.note,
        placement: placement,
      );
      if (!mounted || generation != _viewGeneration) return;
      setState(() {
        _rememberPlacement(item.name, placement);
        _items![index] = edited;
      });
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
        profile: list.profile,
      ),
    ));
    if (!mounted) return;
    await _loadItems();
  }

  void _openCatalogCorrections() {
    final catalog = _catalog;
    if (_saving || catalog == null) return;
    _inputFocus.unfocus();
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (context) => CatalogCorrectionPage(
        store: widget.store,
        catalog: catalog,
        initialQuery: _controller.text,
        onChanged: (updated) {
          if (mounted) setState(() => _catalog = updated);
        },
      ),
    ));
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
    if (_saving || (_loadFailed && _lists.isEmpty)) return;
    _inputFocus.unfocus();
    widget.openSharing!(
      context, _lists.where((list) => list.uuid == _listId).singleOrNull,
    );
  }

  Future<void> _trashList() async {
    final listId = _listId;
    if (_saving || listId == null) return;
    _inputFocus.unfocus();
    setState(() => _saving = true);
    try {
      await widget.store.trashList(listId);
      if (!mounted) return;
      await _loadItems();
    } catch (error) {
      debugPrint('Could not move shopping list to trash: $error');
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(KeksStrings.of(context).trashFailed)),
      );
    }
  }

  Future<void> _openTrash() async {
    if (_saving) return;
    _inputFocus.unfocus();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (context) => ListTrashPage(store: widget.store),
    ));
    if (mounted) await _loadItems();
  }

  Widget _itemRow(BuildContext context, ShoppingItem item, KeksStrings strings) {
    final theme = Theme.of(context);
    final checked = item.status == ShoppingItemStatus.confirmed;
    final amount = strings.amountText(item);
    return Column(
      children: [
        ListTile(
          key: ValueKey('item:${item.name}'),
          leading: Checkbox(
            value: checked,
            onChanged: _saving ? null : (value) => _setChecked(item, value ?? false),
          ),
          title: Text(
            strings.itemName(item, _catalog),
            style: theme.textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w500,
              color: checked ? theme.colorScheme.onSurfaceVariant : null,
              decoration: checked ? TextDecoration.lineThrough : null,
            ),
          ),
          subtitle: item.note.isEmpty ? null : Text(item.note),
          contentPadding: const EdgeInsets.only(left: 4, right: 8),
          horizontalTitleGap: 8,
          dense: true,
          onTap: _saving ? null : () => _editDetails(item),
          trailing: Tooltip(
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
    final canManageLists = !_saving && (!_loadFailed || _lists.isNotEmpty);
    final createList = canManageLists ? _createList : null;
    final shared = _sharedReference != null;
    final sharedSnapshot = _sharedSnapshot;
    final profile = _profile;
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
      profile: profile,
      excludedNames: {
        for (final item in items ?? <ShoppingItem>[])
          ShoppingCatalog.normalizeName(item.name),
      },
    ) ?? <CatalogSuggestion>[];

    final groups = <String, List<ShoppingItem>>{};
    for (final item in pending) {
      final group = _catalog?.groupFor(item.name, item.department, profile,
        placement: _placements[item.name]) ?? _departmentOf(item);
      (groups[group] ??= []).add(item);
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
              onPressed: canManageLists ? _openSharing : null,
            ),
          if (useIconActions)
            IconButton(
              onPressed: createList,
              tooltip: strings.newList,
              icon: const Icon(Icons.playlist_add),
            )
          else
            TextButton(onPressed: createList, child: Text(strings.newList)),
          PopupMenuButton<_ListAction>(
            key: const ValueKey('list-actions'),
            enabled: canManageLists,
            onSelected: (action) {
              switch (action) {
                case _ListAction.startTrip:
                  _openTrip();
                case _ListAction.tripHistory:
                  _openTripHistory();
                case _ListAction.correctCatalog:
                  _openCatalogCorrections();
                case _ListAction.assortmentProfile:
                  _changeProfile();
                case _ListAction.trashList:
                  _trashList();
                case _ListAction.openTrash:
                  _openTrash();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: _ListAction.startTrip,
                enabled: _lists.any((list) => !_references.containsKey(list.uuid)),
                child: Text(strings.startTrip),
              ),
              PopupMenuItem(value: _ListAction.tripHistory,
                enabled: items != null && _listId != null, child: Text(strings.tripHistory)),
              PopupMenuItem(
                value: _ListAction.assortmentProfile,
                enabled: items != null && _listId != null,
                child: Text(strings.assortmentProfile),
              ),
              PopupMenuItem(
                value: _ListAction.correctCatalog,
                enabled: items != null && _catalog != null,
                child: Text(strings.correctCatalog),
              ),
              PopupMenuItem(
                value: _ListAction.trashList,
                enabled: _listId != null,
                child: Text(strings.moveToTrash),
              ),
              PopupMenuItem(value: _ListAction.openTrash, child: Text(strings.trash)),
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
                    : Text(canManageLists && _lists.isEmpty ? strings.noLists : strings.loading),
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
                                subtitle: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (ambiguous) Text(strings.catalogName(product)),
                                    Text(strings.shoppingGroup(
                                      _catalog!.groupFor(suggestion.name, null, profile,
                                        placement: (conceptId: product.id, areas: const {})),
                                      _catalog, profile,
                                    )),
                                  ],
                                ),
                                trailing: ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 112),
                                  child: Text(
                                    ambiguous
                                        ? product.units.map(strings.purchaseUnit).join(' / ')
                                        : strings.purchaseUnit(product.units.first),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                onTap: _saving ? null : () => _addItem(
                                  suggestion.name,
                                  conceptId: ambiguous ? product.id : null,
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
                        for (final department in _catalog?.groupOrder(profile) ??
                            ShoppingCatalog.departments)
                          if (groups.containsKey(department)) ...[
                            SliverToBoxAdapter(
                              child: sectionTitle(strings.shoppingGroup(department, _catalog, profile)),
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
                                suffixIcon: _catalog == null || query.isEmpty
                                    ? null
                                    : IconButton(
                                        tooltip: strings.correctCatalog,
                                        icon: const Icon(Icons.tune),
                                        onPressed: _saving ? null : _openCatalogCorrections,
                                      ),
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
