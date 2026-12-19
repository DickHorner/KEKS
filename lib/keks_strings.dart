import 'package:material_ui/material_ui.dart';

import 'shopping_catalog.dart';
import 'shopping_list_store.dart';

/// App-specific text. Material widgets use their upstream locale delegates.
class KeksStrings {
  const KeksStrings._(this._de);

  final bool _de;

  static KeksStrings of(BuildContext context) =>
      KeksStrings._(Localizations.localeOf(context).languageCode == 'de');

  String get startTrip => _de ? 'Jetzt einkaufen' : 'Start shopping';
  String get listSharing => _de ? 'Liste teilen oder beitreten' : 'Share or join a list';
  String sharedListTitle(String title) => _de ? '$title (geteilt)' : '$title (shared)';
  String get sharedPending => _de ? 'Änderungen ausstehend' : 'Changes pending';
  String get sharedCached => _de ? 'Lokaler Stand – Serverabgleich ausstehend' : 'Cached – awaiting server';
  String get sharedConnected => _de ? 'Geteilte Liste' : 'Shared list';
  String get sharedUnavailable => _de
      ? 'Geteilte Liste nicht verfügbar. Prüfe Verbindung und Zugriffsrechte.'
      : 'Shared list unavailable. Check your connection and access.';
  String get chooseTripList => _de ? 'Welche Liste möchtest Du einkaufen?' : 'Which list are you shopping for?';
  String get tripHistory => _de ? 'Einkaufshistorie' : 'Shopping trips';
  String get noTrips => _de ? 'Noch keine abgeschlossenen Einkäufe.' : 'No completed trips yet.';
  String get noTripEntries => _de ? 'Keine Artikel bearbeitet.' : 'No items processed.';
  String get tripDone => _de ? 'Für diesen Einkauf ist alles bearbeitet.' : 'You’ve worked through this trip.';
  String get finishTrip => _de ? 'Einkauf abschließen' : 'Finish shopping';
  String get finishEarly => _de ? 'Offene Artikel bleiben auf der Einkaufsliste.' : 'Remaining items stay on your shopping list.';
  String get undo => _de ? 'Rückgängig' : 'Undo';
  String get tripSaveFailed => _de ? 'Änderung nicht gespeichert.' : 'Change could not be saved.';

  String outcome(ShoppingOutcome outcome) => switch (outcome) {
    ShoppingOutcome.bought => _de ? 'Gekauft' : 'Bought',
    ShoppingOutcome.notFound => _de ? 'Nicht gefunden' : 'Not found',
    ShoppingOutcome.soldOut => _de ? 'Ausverkauft' : 'Sold out',
  };

  String tripDate(BuildContext context, DateTime date) {
    final material = MaterialLocalizations.of(context);
    return '${material.formatShortDate(date)} · ${material.formatTimeOfDay(
      TimeOfDay.fromDateTime(date),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    )}';
  }

  String itemName(ShoppingItem item, ShoppingCatalog? catalog) {
    final plural = germanItemPlural(item.unit, item.quantity);
    if (plural == null) return item.name;
    return catalog?.germanName(item.name, plural: plural) ?? item.name;
  }

  String amountText(ShoppingItem item) => [
    ?item.quantity?.toString(),
    if (item.unit.isNotEmpty) amountUnit(item.unit, item.quantity),
  ].join(' ');

  String get shoppingList => _de ? 'Einkaufsliste' : 'Shopping list';
  String get newList => _de ? 'Neue Liste' : 'New list';
  String get noLists => _de ? 'Keine aktiven Listen.' : 'No active lists.';
  String get trash => _de ? 'Papierkorb' : 'Trash';
  String get moveToTrash => _de ? 'In den Papierkorb verschieben' : 'Move to trash';
  String get restoreList => _de ? 'Wiederherstellen' : 'Restore';
  String get emptyTrash => _de ? 'Papierkorb leeren' : 'Empty trash';
  String get trashEmpty => _de ? 'Der Papierkorb ist leer.' : 'Trash is empty.';
  String get trashFailed => _de
      ? 'Liste konnte nicht entfernt werden. Beende ggf. den laufenden Einkauf.'
      : 'Could not remove the list. Finish the active shopping trip if necessary.';
  String get emptyTrashWarning => _de
      ? 'Alle Listen im Papierkorb und ihre lokalen Daten werden endgültig gelöscht. Geteilte Listen bleiben für andere Mitglieder erhalten. Zum erneuten Hinzufügen brauchst Du eine gültige Einladung.'
      : 'All lists in trash and their local data will be permanently deleted. Shared lists remain available to other members. You need a valid invitation to add them again.';
  String get listName => _de ? 'Listenname' : 'List name';
  String get enterListName =>
      _de ? 'Gib einen Listennamen ein.' : 'Enter a list name.';
  String get cancel => _de ? 'Abbrechen' : 'Cancel';
  String get create => _de ? 'Erstellen' : 'Create';
  String get save => _de ? 'Speichern' : 'Save';
  String get details => 'Details';
  String get quantityOptional => _de ? 'Menge (optional)' : 'Quantity (optional)';
  String get note => _de ? 'Variante oder Bemerkung (optional)' : 'Variant or note (optional)';
  String get unit => _de ? 'Einheit (optional)' : 'Unit (optional)';
  String get positiveQuantity => _de
      ? 'Gib eine positive ganze Zahl ein.'
      : 'Enter a positive whole number.';
  String get addItem => _de ? 'Artikel hinzufügen' : 'Add item';
  String get add => _de ? 'Hinzufügen' : 'Add';
  String get emptyList => _de ? 'Deine Liste ist leer.' : 'Your list is empty.';
  String get emptyHint => _de
      ? 'Füge unten einen Artikel hinzu.'
      : 'Add an item below.';
  String get allDone => _de ? 'Alles eingekauft.' : 'All items checked off.';
  String get previousPurchases =>
      _de ? 'Schon einmal gekauft' : 'Previously purchased';
  String get catalogSuggestions => _de ? 'Vorschläge' : 'Suggestions';
  String get catalogUnavailable => _de
      ? 'Katalog nicht verfügbar – freie Eingabe möglich.'
      : 'Catalog unavailable – free text is still available.';

  String get correctCatalog => _de ? 'Katalog korrigieren' : 'Correct catalog';
  String get catalogSearch => _de ? 'Artikel im Katalog suchen' : 'Search catalog products';
  String get catalogCorrectionsEmpty => _de
      ? 'Noch keine Korrekturen. Suche einen Artikel, um ihn zu korrigieren.'
      : 'No corrections yet. Search for a product to correct it.';
  String get catalogNoMatch => _de
      ? 'Kein bekanntes Katalogkonzept. Freie Eingabe bleibt möglich.'
      : 'No known catalog concept. Free text remains available.';
  String get catalogIncluded => _de ? 'In Vorschlägen' : 'In suggestions';
  String get catalogExcluded => _de ? 'Nicht in Vorschlägen' : 'Not in suggestions';
  String get catalogChanged => _de ? 'Korrigiert' : 'Corrected';
  String get catalogReset => _de ? 'Standard übernehmen' : 'Use defaults';
  String get catalogExcludeAll => _de ? 'Überall ausblenden' : 'Hide in all suggestions';
  String get catalogExport => _de ? 'Korrekturen kopieren' : 'Copy corrections';
  String get catalogExported => _de
      ? 'Katalogkorrekturen als JSON kopiert.'
      : 'Catalog corrections copied as JSON.';
  String get catalogCorrectionFailed => _de
      ? 'Katalogkorrektur nicht gespeichert. Versuche es erneut.'
      : 'Catalog correction not saved. Try again.';
  String get catalogExportFailed => _de
      ? 'Korrekturen konnten nicht kopiert werden.'
      : 'Could not copy corrections.';
  String catalogName(CatalogProduct product) => (_de ? product.german : product.english).first;
  String catalogAlternateName(CatalogProduct product) => (_de ? product.english : product.german).first;

  String get assortmentProfile => _de ? 'Sortimentsprofil' : 'Assortment profile';

  String shoppingGroup(String id, ShoppingCatalog? catalog, String profile) =>
      catalog?.areaLabel(id, profile, _de ? 'de' : 'en') ?? department(id);

  String relevanceProfile(String id) => switch (id) {
    ShoppingCatalog.defaultProfile => _de ? 'Allgemein (Standard)' : 'General (default)',
    'supermarket' => _de ? 'Supermarkt' : 'Supermarket',
    'drugstore' => _de ? 'Drogeriemarkt' : 'Drugstore',
    'hardware' => _de ? 'Baumarkt' : 'Hardware store',
    _ => id,
  };

  String relevanceDecision(String decision) => switch (decision) {
    'KEEP' => _de ? 'Vorschlagen' : 'Include',
    'EXCLUDE' => _de ? 'Nicht vorschlagen' : 'Exclude',
    _ => _de ? 'Unklar' : 'Unclear',
  };

  String relevanceDefault(String decision) =>
      '${_de ? 'Standard' : 'Default'}: ${relevanceDecision(decision)}';

  String get departmentLabel => _de ? 'Einkaufsbereich' : 'Shopping area';
  String get itemConcept => _de ? 'Gemeinter Artikel' : 'Intended product';
  String get unresolvedConcept => _de ? 'Nicht festgelegt' : 'Unspecified';
  String get unavailableConcept => _de ? 'Katalogartikel nicht verfügbar' : 'Catalog product unavailable';
  String automaticGroup(String group) => _de ? 'Automatisch: $group' : 'Automatic: $group';
  String legacyGroup(String group) => _de ? 'Gespeichert: $group' : 'Saved: $group';
  String get unavailableArea => _de ? 'Gespeicherter Bereich nicht verfügbar' : 'Saved area unavailable';
  String get localPlacement => _de ? 'Artikelwahl und Einkaufsbereich gelten nur auf diesem Gerät.' : 'Product choice and shopping area apply only on this device.';

  String department(String id) => switch (id) {
    'produce' => _de ? 'Obst und Gemüse' : 'Produce',
    'bakery' => _de ? 'Backwaren' : 'Bakery',
    'grains' => _de ? 'Reis, Nudeln und Getreide' : 'Rice, pasta and grains',
    'baking' => _de ? 'Backzutaten' : 'Baking',
    'breakfast' => _de ? 'Frühstück und Aufstriche' : 'Breakfast and spreads',
    'preserved' => _de ? 'Konserven' : 'Preserved food',
    'seasoning' => _de ? 'Gewürze und Saucen' : 'Seasoning and sauces',
    'coffee_tea' => _de ? 'Kaffee und Tee' : 'Coffee and tea',
    'snacks' => _de ? 'Snacks und Süßwaren' : 'Snacks and sweets',
    'household' => _de ? 'Haushalt' : 'Household',
    'hygiene' => _de ? 'Drogerie und Pflege' : 'Personal care',
    'baby' => _de ? 'Baby' : 'Baby',
    'pet' => _de ? 'Tierbedarf' : 'Pet supplies',
    'meat_fish' => _de ? 'Fleisch und Fisch' : 'Meat and fish',
    'deli' => _de ? 'Wurst und Feinkost' : 'Deli',
    'dairy' => _de ? 'Milchprodukte und Eier' : 'Dairy and eggs',
    'frozen' => _de ? 'Tiefkühlkost' : 'Frozen',
    'drinks' => _de ? 'Getränke' : 'Drinks',
    'non_food' => _de ? 'Sonstige Waren' : 'General merchandise',
    _ => _de ? 'Andere' : 'Other',
  };

  static const _units = <String, (String, String, String, String)>{
    'piece': ('Stück', 'Stück', 'piece', 'pieces'),
    'pack': ('Packung', 'Packungen', 'pack', 'packs'),
    'bottle': ('Flasche', 'Flaschen', 'bottle', 'bottles'),
    'roll': ('Rolle', 'Rollen', 'roll', 'rolls'),
    'pair': ('Paar', 'Paar', 'pair', 'pairs'),
    'sheet': ('Blatt', 'Blatt', 'sheet', 'sheets'),
    'tube': ('Tube', 'Tuben', 'tube', 'tubes'),
    'jar': ('Glas', 'Gläser', 'jar', 'jars'),
    'can': ('Dose', 'Dosen', 'can', 'cans'),
    'bar': ('Tafel', 'Tafeln', 'bar', 'bars'),
    'bag': ('Beutel', 'Beutel', 'bag', 'bags'),
    'cup': ('Becher', 'Becher', 'cup', 'cups'),
    'sachet': ('Päckchen', 'Päckchen', 'sachet', 'sachets'),
    'bunch': ('Bund', 'Bund', 'bunch', 'bunches'),
    'pot': ('Topf', 'Töpfe', 'pot', 'pots'),
    'cube': ('Würfel', 'Würfel', 'cube', 'cubes'),
  };

  String purchaseUnit(String id, {int? quantity}) {
    final forms = _units[id];
    if (forms == null) return id;
    final plural = quantity != null && quantity != 1;
    return switch ((_de, plural)) {
      (true, false) => forms.$1,
      (true, true) => forms.$2,
      (false, false) => forms.$3,
      (false, true) => forms.$4,
    };
  }

  String? _knownUnitId(String unit) {
    final key = unit.toLowerCase();
    for (final entry in _units.entries) {
      final (de, dePlural, en, enPlural) = entry.value;
      if (key == entry.key ||
          key == de.toLowerCase() ||
          key == dePlural.toLowerCase() ||
          key == en ||
          key == enPlural) {
        return entry.key;
      }
    }
    return null;
  }

  /// Older lists store the label that was visible when a unit was selected.
  /// Only known unit names are inflected. Custom units and symbols are literal.
  String amountUnit(String unit, int? quantity) {
    if (quantity == null) return unit;
    final id = _knownUnitId(unit);
    return id == null ? unit : purchaseUnit(id, quantity: quantity);
  }

  /// Null means the quantity does not determine the name's grammatical number.
  bool? germanItemPlural(String unit, int? quantity) {
    if (!_de || quantity == null) return null;
    if (unit.isEmpty) return quantity != 1;
    return switch (_knownUnitId(unit)) {
      'piece' => quantity != 1,
      'pack' || 'bag' || 'pair' || 'can' => true,
      _ => null,
    };
  }

  String get clear => _de ? 'Entfernen' : 'Clear';
  String get clearCompleted =>
      _de ? 'Erledigte Artikel entfernen' : 'Clear completed items';
  String get loading => _de ? 'Einkaufsliste wird geladen…' : 'Loading shopping list…';
  String get loadFailed => _de
      ? 'Die Einkaufsliste konnte nicht geladen werden. Versuche es erneut.'
      : 'Could not open shopping list. Try again.';
  String get retry => _de ? 'Erneut versuchen' : 'Retry';
  String get createFailed => _de
      ? 'Liste konnte nicht erstellt werden. Versuche es erneut.'
      : 'Could not create list. Try again.';
  String get saveFailed => _de
      ? 'Artikel konnte nicht gespeichert werden. Versuche es erneut.'
      : 'Could not save item. Try again.';
  String get detailsFailed => _de
      ? 'Details konnten nicht gespeichert werden. Versuche es erneut.'
      : 'Could not save item details. Try again.';
  String get clearFailed => _de
      ? 'Erledigte Artikel konnten nicht entfernt werden. Versuche es erneut.'
      : 'Could not clear completed items. Try again.';

  String openCount(int count) => _de ? 'Offen · $count' : 'To buy · $count';
  String completedCount(int count) =>
      _de ? 'Erledigt · $count' : 'Completed · $count';
  String editDetails(String name) =>
      _de ? 'Details für $name ändern' : 'Edit details for $name';
}
