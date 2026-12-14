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
typedef CatalogCorrections = Map<String, Map<String, String>>;

// Local item metadata, independent of stored departments and the item name.
typedef ItemPlacement = ({String? conceptId, Map<String, String> areas});
typedef ItemPlacements = Map<String, ItemPlacement>;
const ItemPlacement emptyItemPlacement = (conceptId: null, areas: {});

typedef _ShoppingAreas = ({
  Map<String, List<String>> orders,
  Map<String, (String, String)> labels,
  Map<String, List<String>> products,
});

/// Bundled read-only shopping metadata; never changes a stored item name.
class ShoppingCatalog {
  ShoppingCatalog._(
    this._products, this._defaultRelevance, this._numberSource, this._areas,
    CatalogCorrections corrections,
  ) : corrections = Map<String, Map<String, String>>.unmodifiable({
        for (final entry in corrections.entries)
          if (entry.value.isNotEmpty)
            entry.key: Map<String, String>.unmodifiable(entry.value),
      }) {
    for (final entry in corrections.entries) {
      validateCorrection(entry.key, entry.value);
    }
    for (final product in _products) {
      _productsById[product.id] = product;
      final defaults = _defaultRelevance[product.id];
      final suggested = defaults == null || effectiveRelevance(product.id).contains('KEEP');
      if (suggested) _suggestedIds.add(product.id);
      // A local relevance correction affects standard suggestions, not the
      // metadata of an already known item or its manually saved details.
      if (!suggested && !defaults.contains('KEEP')) continue;
      final names = {
        ...product.german.map(normalizeName),
        ...product.english.map(normalizeName),
      };
      for (final name in names) {
        (_aliases[name] ??= []).add(product);
      }
    }
    _sortedAliases = _aliases.keys.toList()..sort();
    final numberSource = _numberSource;
    if (numberSource != null) {
      final rows = jsonDecode(numberSource) as List;
      for (final row in rows) {
        final id = row[0] as String;
        for (final pair in row[1] as List) {
          final singular = pair[0] as String;
          final plural = pair[1] as String;
          for (final form in [singular, plural]) {
            final key = normalizeName(form);
            final matches = _aliases[key];
            if (matches != null && matches.length == 1 && matches.single.id == id) {
              _germanNumberForms[key] = (singular, plural);
            }
          }
        }
      }
    }
  }

  static const asset = 'catalog/relevance-candidates.json';
  static const relevanceProfiles = ['supermarket', 'drugstore', 'hardware'];
  static const defaultProfile = 'general';
  static const automaticArea = 'automatic';
  static const assortmentProfiles = [defaultProfile, ...relevanceProfiles];
  static const _numberAsset = 'catalog/german-number-forms.json';
  static const _areaAsset = 'catalog/shopping-areas.json';

  static const departments = [
    'produce', 'bakery', 'grains', 'baking', 'breakfast', 'preserved',
    'seasoning', 'coffee_tea', 'snacks', 'household', 'hygiene', 'baby',
    'pet', 'meat_fish', 'deli', 'dairy', 'frozen', 'drinks', 'non_food',
    'other',
  ];

  static const quickUnits = ['piece', 'pack', 'kg', 'l', 'ml', 'g'];

  static const units = {
    'piece', 'pack', 'g', 'kg', 'ml', 'l', 'bottle', 'roll', 'pair',
    'sheet', 'tube', 'jar', 'can', 'm', 'bar', 'bag', 'cup', 'sachet',
    'bunch', 'pot', 'cube',
  };

  final List<CatalogProduct> _products;
  final Map<String, List<String>> _defaultRelevance;
  final String? _numberSource;
  final _ShoppingAreas? _areas;
  final CatalogCorrections corrections;
  final Map<String, CatalogProduct> _productsById = {};
  final Set<String> _suggestedIds = {};
  final Map<String, List<CatalogProduct>> _aliases = {};
  late final List<String> _sortedAliases;
  final Map<String, (String, String)> _germanNumberForms = {};

  static void validateCorrection(String id, Map<String, String> decisions) {
    if (id.isEmpty || id != id.trim() ||
        decisions.keys.any((profile) => !relevanceProfiles.contains(profile)) ||
        decisions.values.any((decision) => decision != 'KEEP' && decision != 'EXCLUDE')) {
      throw ArgumentError.value(id, 'id', 'Invalid catalog correction');
    }
  }

  List<String> defaultRelevance(String id) => _defaultRelevance[id]!;

  List<String> effectiveRelevance(String id) {
    final defaults = defaultRelevance(id);
    return [
      for (var i = 0; i < relevanceProfiles.length; i++)
        corrections[id]?[relevanceProfiles[i]] ?? defaults[i],
    ];
  }

  bool isSuggested(String id) => _suggestedIds.contains(id);

  ShoppingCatalog withCorrections(CatalogCorrections corrections) =>
      ShoppingCatalog._(_products, _defaultRelevance, _numberSource, _areas, corrections);

  /// Review the complete audited catalog, including excluded concepts.
  /// With no search, only concepts with personal corrections are shown.
  List<CatalogProduct> reviewProducts(String input) {
    final query = normalizeName(input);
    final exact = <CatalogProduct>[];
    final other = <CatalogProduct>[];
    for (final product in _products) {
      if (!_defaultRelevance.containsKey(product.id)) continue;
      if (query.isEmpty) {
        if (corrections.containsKey(product.id)) exact.add(product);
        continue;
      }
      final names = [...product.german, ...product.english].map(normalizeName);
      if (names.contains(query)) {
        exact.add(product);
      } else if (names.any((name) => name.contains(query))) {
        other.add(product);
      }
    }
    return [...exact, ...other];
  }

  static Future<ShoppingCatalog> load({CatalogCorrections corrections = const {}}) async {
    final catalogBytes = await rootBundle.load(asset);
    final numberBytes = await rootBundle.load(_numberAsset);
    final areaBytes = await rootBundle.load(_areaAsset);
    return ShoppingCatalog.fromJson(
      utf8.decode(catalogBytes.buffer.asUint8List(
        catalogBytes.offsetInBytes, catalogBytes.lengthInBytes,
      )),
      germanNumberForms: utf8.decode(numberBytes.buffer.asUint8List(
        numberBytes.offsetInBytes, numberBytes.lengthInBytes,
      )),
      shoppingAreas: utf8.decode(areaBytes.buffer.asUint8List(
        areaBytes.offsetInBytes, areaBytes.lengthInBytes,
      )),
      corrections: corrections,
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

  factory ShoppingCatalog.fromJson(
    String source, {
    String? germanNumberForms,
    String? shoppingAreas,
    CatalogCorrections corrections = const {},
  }) {
    final decoded = jsonDecode(source);
    if (decoded is! List) throw const FormatException('Expected catalog rows');
    final ids = <String>{};
    final products = <CatalogProduct>[];
    final relevance = <String, List<String>>{};

    List<String> strings(Object? value) {
      if (value is! List || value.isEmpty ||
          value.any((entry) => entry is! String || entry.trim().isEmpty)) {
        throw const FormatException('Invalid catalog string list');
      }
      return List<String>.unmodifiable(value.cast<String>());
    }

    for (final row in decoded) {
      if (row is! List || (row.length != 5 && row.length != 6)) {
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
      products.add((
        id: refs.first,
        german: german,
        english: english,
        department: department,
        units: profile,
      ));
      if (row.length == 6) {
        final statuses = strings(row[5]);
        if (statuses.length != relevanceProfiles.length ||
            statuses.any((status) => !const {'KEEP', 'EXCLUDE', 'UNCLEAR'}.contains(status))) {
          throw FormatException('Invalid relevance: ${refs.first}');
        }
        relevance[refs.first] = statuses;
      }
    }
    _ShoppingAreas? areas;
    if (shoppingAreas != null) {
      final data = jsonDecode(shoppingAreas);
      if (data is! Map<String, dynamic> ||
          data['labels'] is! Map<String, dynamic> ||
          data['profiles'] is! Map<String, dynamic> ||
          data['rows'] is! List) {
        throw const FormatException('Invalid shopping area data');
      }
      final rawLabels = data['labels'] as Map<String, dynamic>;
      final rawOrders = data['profiles'] as Map<String, dynamic>;
      if (rawOrders.keys.join(',') != relevanceProfiles.join(',')) {
        throw const FormatException('Invalid shopping area profiles');
      }
      final labels = <String, (String, String)>{};
      for (final entry in rawLabels.entries) {
        final names = strings(entry.value);
        if (names.length != 2 || entry.key.trim().isEmpty) {
          throw const FormatException('Invalid shopping area label');
        }
        labels[entry.key] = (names[0], names[1]);
      }
      final orders = <String, List<String>>{};
      for (final profile in relevanceProfiles) {
        final order = strings(rawOrders[profile]);
        if (order.last != 'other' || order.toSet().length != order.length ||
            !labels.keys.toSet().containsAll(order)) {
          throw FormatException('Invalid shopping area order: $profile');
        }
        orders[profile] = order;
      }
      if (orders.values.expand((order) => order).toSet().length != labels.length) {
        throw const FormatException('Unused shopping area label');
      }
      final productIds = products.map((product) => product.id).toSet();
      final assignments = <String, List<String>>{};
      for (final row in data['rows'] as List) {
        if (row is! List || row.length != 3 || row[0] is! String) {
          throw const FormatException('Invalid shopping area row');
        }
        final id = row[0] as String;
        final choices = strings(row[1]);
        final reasons = strings(row[2]);
        if (!productIds.contains(id) || assignments.containsKey(id) ||
            choices.length != relevanceProfiles.length ||
            reasons.length != relevanceProfiles.length) {
          throw FormatException('Invalid shopping area identity: $id');
        }
        for (var i = 0; i < relevanceProfiles.length; i++) {
          if (!orders[relevanceProfiles[i]]!.contains(choices[i])) {
            throw FormatException('Invalid shopping area assignment: $id');
          }
        }
        assignments[id] = choices;
      }
      if (assignments.length != products.length) {
        throw const FormatException('Incomplete shopping area data');
      }
      areas = (orders: orders, labels: labels, products: assignments);
    }
    return ShoppingCatalog._(products, relevance, germanNumberForms, areas, corrections);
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

  List<CatalogProduct> matchingProducts(String name) =>
      List.unmodifiable(_aliases[normalizeName(name)] ?? const <CatalogProduct>[]);

  CatalogProduct? resolveProduct(String name, {String? conceptId}) =>
      conceptId == null ? lookup(name) : _productsById[conceptId];

  List<String> areaChoices(String profile) => _areas?.orders[profile] ?? departments;

  /// A valid local area wins in its own profile. Automatic explicitly
  /// bypasses the legacy department; stale area IDs never hide items.
  String groupFor(String name, String? department, String profile, {
    ItemPlacement? placement,
  }) {
    final area = placement?.areas[profile];
    if (area != null && areaChoices(profile).contains(area)) return area;
    if (area != automaticArea && department != null) return department;
    final product = resolveProduct(name, conceptId: placement?.conceptId);
    if (product == null) return 'other';
    final index = relevanceProfiles.indexOf(profile);
    if (index >= 0) {
      final areas = _areas?.products[product.id];
      if (areas != null) return areas[index];
    }
    return product.department;
  }

  List<String> groupOrder(String profile) {
    final order = _areas?.orders[profile];
    if (order == null) return departments;
    // Explicit legacy categories absent from this profile remain visible.
    return [
      ...order.take(order.length - 1),
      for (final department in departments)
        if (!order.contains(department)) department,
      'other',
    ];
  }

  String? areaLabel(String id, String profile, String languageCode) {
    if (_areas?.orders[profile]?.contains(id) != true) return null;
    final label = _areas!.labels[id]!;
    return languageCode == 'de' ? label.$1 : label.$2;
  }

  /// Unit alternatives for an explicit department; no guesses for unresolved names.
  List<String> unitHints(String name, String? department, {String? conceptId}) {
    if (conceptId != null) return _productsById[conceptId]?.units ?? [];
    if (department == null) return lookup(name)?.units ?? [];
    final matches = _aliases[normalizeName(name)] ?? [];
    return [
      ...{
        for (final product in matches)
          if (product.department == department) ...product.units,
      },
    ];
  }

  /// Exact shared aliases retain their literal name with explicit concept
  /// choices. Longer prefixes offer localized, uniquely resolving names.
  List<CatalogSuggestion> suggest(
    String input,
    String languageCode, {
    int limit = 5,
    Set<String> excludedNames = const {},
    String profile = defaultProfile,
  }) {
    final query = normalizeName(input);
    if (query.isEmpty || limit <= 0) return [];
    final seen = <String>{};
    final result = <CatalogSuggestion>[];
    final profileIndex = relevanceProfiles.indexOf(profile);
    for (final preferred in profileIndex < 0 ? [false] : [true, false]) {
      for (final alias in _sortedAliases) {
        if (alias.compareTo(query) < 0) continue;
        if (!alias.startsWith(query)) break;
        for (final product in _aliases[alias]!) {
          if (!_suggestedIds.contains(product.id) || seen.contains(product.id)) continue;
          if (profileIndex >= 0) {
            final correction = corrections[product.id]?[profile];
            if (correction == 'EXCLUDE') continue;
            final status = correction ?? _defaultRelevance[product.id]?[profileIndex];
            if ((status == null || status == 'KEEP') != preferred) continue;
          }
          final names = languageCode == 'de' ? product.german : product.english;
          final sharedExact = alias == query && _aliases[alias]!.length > 1;
          final name = sharedExact ? input.trim() : names.firstWhere(
            (name) => lookup(name)?.id == product.id,
            orElse: () => '',
          );
          final normalized = normalizeName(name);
          if (name.isEmpty || excludedNames.contains(normalized)) continue;
          seen.add(product.id);
          result.add((name: name, product: product));
          if (result.length == limit) return result;
        }
      }
    }
    return result;
  }
}
