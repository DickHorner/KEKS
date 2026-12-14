import 'package:material_ui/material_ui.dart';

import 'keks_strings.dart';
import 'shopping_catalog.dart';
import 'shopping_list_store.dart';

class ShoppingTripPage extends StatefulWidget {
  const ShoppingTripPage({
    super.key,
    required this.store,
    required this.listId,
    required this.title,
    required this.catalog,
    required this.profile,
  });

  final ShoppingListStore store;
  final String listId;
  final String title;
  final ShoppingCatalog? catalog;
  final String profile;

  @override
  State<ShoppingTripPage> createState() => _ShoppingTripPageState();
}

class _ShoppingTripPageState extends State<ShoppingTripPage> {
  ActiveTrip? _active;
  ItemPlacements _placements = {};
  bool _saving = false;
  Future<ActiveTrip?> Function()? _retry;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => _change(() async {
    _placements = await widget.store.loadItemPlacements(widget.listId);
    return widget.store.startTrip(widget.listId);
  });

  Future<void> _change(Future<ActiveTrip?> Function() action) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _retry = null;
    });
    try {
      final result = await action();
      if (!mounted) return;
      if (result == null) {
        Navigator.of(context).pop();
      } else {
        setState(() => _active = result);
      }
    } catch (_) {
      if (mounted) setState(() => _retry = action);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _finish(ActiveTrip session) async {
    if (session.pending.isNotEmpty) {
      final strings = KeksStrings.of(context);
      final finish = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(strings.finishTrip),
          content: Text(strings.finishEarly),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(strings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(strings.finishTrip),
            ),
          ],
        ),
      );
      if (!mounted || finish != true) return;
    }
    await _change(() async {
      await widget.store.finishTrip(session.trip.id);
      return null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = KeksStrings.of(context);
    final active = _active;
    final retry = _retry;
    final groups = <String, List<ShoppingItem>>{};
    for (final item in active?.pending ?? const <ShoppingItem>[]) {
      final department =
          widget.catalog?.groupFor(item.name, item.department, widget.profile,
            placement: _placements[item.name]) ??
          item.department ??
          'other';
      (groups[department] ??= []).add(item);
    }
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title),
          actions: [
            IconButton(
              tooltip: strings.undo,
              onPressed: _saving || active == null || !active.canUndo
                  ? null
                  : () =>
                        _change(() => widget.store.undoOutcome(active.trip.id)),
              icon: const Icon(Icons.undo),
            ),
          ],
        ),
        body: Column(
          children: [
            if (retry != null)
              ListTile(
                title: Text(
                  active == null ? strings.loadFailed : strings.tripSaveFailed,
                ),
                trailing: TextButton(
                  onPressed: () => _change(retry),
                  child: Text(strings.retry),
                ),
              ),
            if (active == null && retry == null)
              const Expanded(child: Center(child: CircularProgressIndicator())),
            if (active != null)
              Expanded(
                child: groups.isEmpty
                    ? Center(child: Text(strings.tripDone))
                    : ListView(
                        padding: const EdgeInsets.only(bottom: 8),
                        children: [
                          for (final department in widget.catalog?.groupOrder(widget.profile) ??
                              ShoppingCatalog.departments)
                            if (groups[department] case final items?) ...[
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  16,
                                  16,
                                  4,
                                ),
                                child: Text(
                                  strings.shoppingGroup(department, widget.catalog, widget.profile),
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ),
                              for (final item in items)
                                ListTile(
                                  key: ValueKey(item.name),
                                  title: Text(
                                    strings.itemName(item, widget.catalog),
                                  ),
                                  subtitle: _details(item, strings),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      for (final (outcome, icon) in const [
                                        (ShoppingOutcome.bought, Icons.check),
                                        (
                                          ShoppingOutcome.notFound,
                                          Icons.search_off,
                                        ),
                                        (
                                          ShoppingOutcome.soldOut,
                                          Icons.remove_shopping_cart_outlined,
                                        ),
                                      ])
                                        IconButton(
                                          tooltip: strings.outcome(outcome),
                                          onPressed: _saving
                                              ? null
                                              : () => _change(
                                                  () => widget.store
                                                      .recordOutcome(
                                                        active.trip.id,
                                                        item.name,
                                                        outcome,
                                                      ),
                                                ),
                                          icon: Icon(icon),
                                        ),
                                    ],
                                  ),
                                ),
                            ],
                        ],
                      ),
              ),
          ],
        ),
        bottomNavigationBar: active == null
            ? null
            : SafeArea(
                minimum: const EdgeInsets.all(12),
                child: FilledButton(
                  onPressed: _saving ? null : () => _finish(active),
                  child: Text(strings.finishTrip),
                ),
              ),
      ),
    );
  }
}

class ShoppingTripHistoryPage extends StatefulWidget {
  const ShoppingTripHistoryPage({
    super.key,
    required this.store,
    required this.listId,
    required this.catalog,
  });

  final ShoppingListStore store;
  final String listId;
  final ShoppingCatalog? catalog;

  @override
  State<ShoppingTripHistoryPage> createState() =>
      _ShoppingTripHistoryPageState();
}

class _ShoppingTripHistoryPageState extends State<ShoppingTripHistoryPage> {
  late Future<List<ShoppingTrip>> _history = widget.store.tripHistory(
    widget.listId,
  );
  Future<List<TripEntry>>? _entries;
  ShoppingTrip? _selected;

  @override
  Widget build(BuildContext context) {
    final strings = KeksStrings.of(context);
    final entries = _entries;
    final selected = _selected;
    return PopScope(
      canPop: entries == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _entries != null) {
          setState(() {
            _entries = null;
            _selected = null;
          });
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            selected == null
                ? strings.tripHistory
                : strings.tripDate(context, selected.startedAt),
          ),
        ),
        body: entries == null
            ? FutureBuilder(
                future: _history,
                builder: (context, snapshot) => _historyBody(
                  snapshot,
                  strings,
                  () => setState(
                    () => _history = widget.store.tripHistory(widget.listId),
                  ),
                  (trips) => trips.isEmpty
                      ? Center(child: Text(strings.noTrips))
                      : ListView(
                          children: [
                            for (final trip in trips)
                              ListTile(
                                title: Text(
                                  strings.tripDate(context, trip.startedAt),
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => setState(() {
                                  _selected = trip;
                                  _entries = widget.store.tripEntries(trip.id);
                                }),
                              ),
                          ],
                        ),
                ),
              )
            : FutureBuilder(
                future: entries,
                builder: (context, snapshot) => _historyBody(
                  snapshot,
                  strings,
                  () => setState(
                    () => _entries = widget.store.tripEntries(selected!.id),
                  ),
                  (items) => items.isEmpty
                      ? Center(child: Text(strings.noTripEntries))
                      : ListView(
                          children: [
                            for (final entry in items)
                              ListTile(
                                title: Text(
                                  strings.itemName(entry.item, widget.catalog),
                                ),
                                subtitle: _details(entry.item, strings),
                                trailing: Text(strings.outcome(entry.outcome)),
                              ),
                          ],
                        ),
                ),
              ),
      ),
    );
  }

  Widget _historyBody<T>(
    AsyncSnapshot<List<T>> snapshot,
    KeksStrings strings,
    VoidCallback retry,
    Widget Function(List<T>) render,
  ) {
    if (snapshot.hasError) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(strings.loadFailed, textAlign: TextAlign.center),
            TextButton(onPressed: retry, child: Text(strings.retry)),
          ],
        ),
      );
    }
    final data = snapshot.data;
    return data == null
        ? const Center(child: CircularProgressIndicator())
        : render(data);
  }
}

Widget? _details(ShoppingItem item, KeksStrings strings) {
  final amount = strings.amountText(item);
  final lines = [
    if (amount.isNotEmpty) amount,
    if (item.note.isNotEmpty) item.note,
  ];
  return lines.isEmpty ? null : Text(lines.join(' · '));
}
