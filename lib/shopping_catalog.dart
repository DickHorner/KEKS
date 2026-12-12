import 'dart:convert';

import 'package:flutter/services.dart';

typedef CatalogProduct = ({
  String id,
  List<String> german,
  List<String> english,
  String department,
  List<String> units,
});

typedef CatalogSuggestion = ({String name, CatalogProduct product});

/// Bundled read-only shopping metadata; never changes a stored item name.
class ShoppingCatalog {
  ShoppingCatalog._(this._aliases, this._germanNumberForms)
      : _sortedAliases = _aliases.keys.toList()..sort();

  static const asset = 'catalog/shopping-candidates.json';
  static const _numberAsset = 'catalog/german-number-forms.json';

  static const departments = [
    'produce', 'bakery', 'grains', 'baking', 'breakfast', 'preserved',
    'seasoning', 'coffee_tea', 'snacks', 'household', 'hygiene', 'baby',
    'pet', 'meat_fish', 'deli', 'convenience', 'dairy', 'frozen', 'drinks', 'non_food',
    'other',
  ];

  static const commonUnits = ['piece', 'pack', 'kg', 'l', 'ml', 'g'];

  static const units = {
    'piece', 'pack', 'g', 'kg', 'ml', 'l', 'bottle', 'roll', 'pair',
    'sheet', 'tube', 'jar', 'can', 'm', 'bar', 'bag', 'cup', 'sachet',
    'bunch', 'pot', 'cube',
  };

  final Map<String, List<CatalogProduct>> _aliases;
  final List<String> _sortedAliases;
  final Map<String, (String, String)> _germanNumberForms;

  static Future<ShoppingCatalog> load() async {
    final catalogBytes = await rootBundle.load(asset);
    final numberBytes = await rootBundle.load(_numberAsset);
    return ShoppingCatalog.fromJson(
      utf8.decode(catalogBytes.buffer.asUint8List(
        catalogBytes.offsetInBytes, catalogBytes.lengthInBytes,
      )),
      germanNumberForms: utf8.decode(numberBytes.buffer.asUint8List(
        numberBytes.offsetInBytes, numberBytes.lengthInBytes,
      )),
    );
  }

  static String normalizeName(String name) {
    var normalized = name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    // Compose common decomposed Latin accents in the bilingual vocabulary.
    // This is not a general Unicode normalization implementation.
    const accents = {
      'a\u0302': 'â', 'a\u0308': 'ä', 'c\u0327': 'ç',
      'e\u0300': 'è', 'e\u0301': 'é', 'e\u0302': 'ê',
      'i\u0301': 'í', 'i\u0302': 'î', 'n\u0303': 'ñ',
      'o\u0308': 'ö', 'u\u0302': 'û', 'u\u0308': 'ü',
    };
    for (final entry in accents.entries) {
      normalized = normalized.replaceAll(entry.key, entry.value);
    }
    return normalized;
  }

  factory ShoppingCatalog.fromJson(String source, {String? germanNumberForms}) {
    final decoded = jsonDecode(source);
    if (decoded is! List) throw const FormatException('Expected catalog rows');
    final ids = <String>{};
    final aliases = <String, List<CatalogProduct>>{};

    List<String> strings(Object? value) {
      if (value is! List || value.isEmpty ||
          value.any((entry) => entry is! String || entry.trim().isEmpty)) {
        throw const FormatException('Invalid catalog string list');
      }
      return List<String>.unmodifiable(value.cast<String>());
    }

    for (final row in decoded) {
      if (row is! List || row.length != 5) {
        throw const FormatException('Invalid catalog row');
      }
      final refs = strings(row[0]);
      for (final ref in refs) {
        if (!ids.add(ref)) throw FormatException('Duplicate catalog ID: $ref');
      }
      final german = strings(row[1]);
      final english = strings(row[2]);
      final department = row[3];
      final profile = strings(row[4]);
      if (department is! String ||
          !departments.contains(department) || department == 'other' ||
          !units.containsAll(profile) || profile.toSet().length != profile.length) {
        throw FormatException('Invalid purchase metadata: ${refs.first}');
      }
      final product = (
        id: refs.first,
        german: german,
        english: english,
        department: department,
        units: profile,
      );
      final names = {...german.map(normalizeName), ...english.map(normalizeName)};
      for (final name in names) {
        (aliases[name] ??= []).add(product);
      }
    }
    final forms = <String, (String, String)>{};
    if (germanNumberForms != null) {
      final rows = jsonDecode(germanNumberForms) as List;
      for (final row in rows) {
        final id = row[0] as String;
        for (final pair in row[1] as List) {
          final singular = pair[0] as String;
          final plural = pair[1] as String;
          for (final form in [singular, plural]) {
            final key = normalizeName(form);
            final matches = aliases[key];
            if (matches != null && matches.length == 1 && matches.single.id == id) {
              forms[key] = (singular, plural);
            }
          }
        }
      }
    }
    return ShoppingCatalog._(aliases, forms);
  }

  String germanName(String name, {required bool plural}) {
    final forms = _germanNumberForms[normalizeName(name)];
    if (forms == null) return name;
    return plural ? forms.$2 : forms.$1;
  }

  /// A shared alias is ambiguous even if one match is in the system locale.
  CatalogProduct? lookup(String name) {
    final matches = _aliases[normalizeName(name)];
    return matches != null && matches.length == 1 ? matches.single : null;
  }

  /// Unit alternatives for an explicit department; no guesses for unresolved names.
  List<String> unitHints(String name, String? department) {
    if (department == null) return lookup(name)?.units ?? [];
    final matches = _aliases[normalizeName(name)] ?? [];
    return [
      ...{
        for (final product in matches)
          if (product.department == department) ...product.units,
      },
    ];
  }

  /// Exact shared aliases retain their literal name with one choice per
  /// department. Longer prefixes offer localized, uniquely resolving names.
  List<CatalogSuggestion> suggest(
    String input,
    String languageCode, {
    int limit = 5,
    Set<String> excludedNames = const {},
  }) {
    final query = normalizeName(input);
    if (query.isEmpty || limit <= 0) return [];
    final seen = <String>{};
    final displayed = <(String, String)>{};
    final result = <CatalogSuggestion>[];
    for (final alias in _sortedAliases) {
      if (alias.compareTo(query) < 0) continue;
      if (!alias.startsWith(query)) break;
      for (final product in _aliases[alias]!) {
        if (seen.contains(product.id)) continue;
        final names = languageCode == 'de' ? product.german : product.english;
        final sharedExact = alias == query && _aliases[alias]!.length > 1;
        final name = sharedExact ? input.trim() : names.firstWhere(
          (name) => lookup(name)?.id == product.id,
          orElse: () => '',
        );
        final normalized = normalizeName(name);
        if (name.isEmpty || excludedNames.contains(normalized)) continue;
        seen.add(product.id);
        if (!displayed.add((normalized, product.department))) continue;
        result.add((name: name, product: product));
        if (result.length == limit) return result;
      }
    }
    return result;
  }
}
