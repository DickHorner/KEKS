import 'package:material_ui/material_ui.dart';

/// App-specific text. Material widgets use their upstream locale delegates.
class KeksStrings {
  const KeksStrings._(this._de);

  final bool _de;

  static KeksStrings of(BuildContext context) =>
      KeksStrings._(Localizations.localeOf(context).languageCode == 'de');

  String get shoppingList => _de ? 'Einkaufsliste' : 'Shopping list';
  String get newList => _de ? 'Neue Liste' : 'New list';
  String get listName => _de ? 'Listenname' : 'List name';
  String get enterListName =>
      _de ? 'Gib einen Listennamen ein.' : 'Enter a list name.';
  String get cancel => _de ? 'Abbrechen' : 'Cancel';
  String get create => _de ? 'Erstellen' : 'Create';
  String get save => _de ? 'Speichern' : 'Save';
  String get quantity => _de ? 'Menge' : 'Quantity';
  String get quantityOptional => _de ? 'Menge (optional)' : 'Quantity (optional)';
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

  String get departmentLabel => _de ? 'Warengruppe' : 'Department';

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

  String purchaseUnit(String id) => switch (id) {
    'piece' => _de ? 'Stück' : 'piece',
    'pack' => _de ? 'Packung' : 'pack',
    'bottle' => _de ? 'Flasche' : 'bottle',
    'roll' => _de ? 'Rolle' : 'roll',
    'pair' => _de ? 'Paar' : 'pair',
    'sheet' => _de ? 'Blatt' : 'sheet',
    'tube' => _de ? 'Tube' : 'tube',
    'jar' => _de ? 'Glas' : 'jar',
    'can' => _de ? 'Dose' : 'can',
    'bar' => _de ? 'Tafel' : 'bar',
    'bag' => _de ? 'Beutel' : 'bag',
    'cup' => _de ? 'Becher' : 'cup',
    'sachet' => _de ? 'Päckchen' : 'sachet',
    'bunch' => _de ? 'Bund' : 'bunch',
    'pot' => _de ? 'Topf' : 'pot',
    'cube' => _de ? 'Würfel' : 'cube',
    _ => id,
  };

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
  String get quantityFailed => _de
      ? 'Menge konnte nicht gespeichert werden. Versuche es erneut.'
      : 'Could not save quantity. Try again.';
  String get clearFailed => _de
      ? 'Erledigte Artikel konnten nicht entfernt werden. Versuche es erneut.'
      : 'Could not clear completed items. Try again.';

  String openCount(int count) => _de ? 'Offen · $count' : 'To buy · $count';
  String completedCount(int count) =>
      _de ? 'Erledigt · $count' : 'Completed · $count';
  String editQuantity(String name) =>
      _de ? 'Menge für $name ändern' : 'Edit quantity for $name';
}
