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
