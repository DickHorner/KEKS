import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keks/shopping_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sample = ShoppingCatalog.fromJson(jsonEncode([
    [['one'], ['Milch'], ['Milk'], 'dairy', ['l', 'ml']],
    [['two'], ['Küchenzange', 'Zange'], ['Tongs'], 'household', ['piece']],
    [['three'], ['Zange', 'Kombizange'], ['Pliers'], 'non_food', ['piece']],
    [['four'], ['Äpfel', 'Apfel'], ['Apples', 'Apple'], 'produce', ['piece', 'kg']],
  ]));

  test('Normalizes literal names, without guessing unknown or shared aliases', () {
    expect(sample.lookup('  MILCH ')?.units, ['l', 'ml']);
    expect(sample.lookup('milk')?.department, 'dairy');
    expect(sample.lookup('A\u0308PFEL')?.department, 'produce');
    expect(sample.lookup('Zange'), isNull);
    expect(sample.lookup('Milhc'), isNull);
    expect(sample.lookup(''), isNull);
  });

  test('Offers localized, deterministic choices for an ambiguous alias', () {
    final choices = sample.suggest('zange', 'de');
    expect(choices.map((choice) => choice.name), ['zange', 'zange']);
    expect(choices.map((choice) => choice.product.department), ['household', 'non_food']);
    expect(sample.suggest('Zange', 'en').map((choice) => choice.name), ['Zange', 'Zange']);
    expect(sample.suggest('zange', 'de', limit: 1), [choices.first]);
    expect(sample.suggest('zange', 'de', excludedNames: {'zange'}), isEmpty);
    expect(sample.unitHints('Zange', null), isEmpty);
    expect(sample.unitHints('Zange', 'household'), ['piece']);
    expect(sample.unitHints('Zange', 'other'), isEmpty);
    expect(sample.suggest('', 'de'), isEmpty);
  });

  test('Loads the actual bundled catalog with validated metadata', () async {
    final catalog = await ShoppingCatalog.load();
    expect(catalog.lookup('Milch')?.units.first, 'l');
    expect(catalog.lookup('Rice')?.department, 'grains');
    expect(catalog.lookup('Zange'), isNull);
    expect(catalog.suggest('Zange', 'de').map((choice) => choice.product.department),
        containsAll(['household', 'non_food']));
  });

  test('Applies profile corrections by concept identity and retains item metadata', () async {
    final catalog = await ShoppingCatalog.load();
    const milk = 'atlas:milk';
    const refill = 'shopify:el-13-3-1-6#refill-ink';
    expect(catalog.defaultRelevance(milk), ['KEEP', 'EXCLUDE', 'EXCLUDE']);
    expect(catalog.defaultRelevance(refill), ['EXCLUDE', 'EXCLUDE', 'EXCLUDE']);
    expect(catalog.reviewProducts('Nachfülltinte').first.id, refill);
    expect(catalog.lookup('Nachfülltinte'), isNull);
    final corrected = catalog.withCorrections({
      milk: {'supermarket': 'EXCLUDE'},
      refill: {'hardware': 'KEEP'},
    });
    expect(corrected.isSuggested(milk), isFalse);
    expect(corrected.lookup('Milk')?.id, milk);
    expect(corrected.suggest('Milk', 'en').any((choice) => choice.product.id == milk), isFalse);
    expect(corrected.effectiveRelevance(refill), ['EXCLUDE', 'EXCLUDE', 'KEEP']);
    expect(corrected.suggest('Nachfülltinte', 'de').first.product.id, refill);
    expect(corrected.suggest('Printer Refill Ink', 'en').first.product.id, refill);
    expect(corrected.lookup('Nachfülltinte')?.department, 'non_food');
    expect(corrected.reviewProducts('').map((product) => product.id),
        unorderedEquals([milk, refill]));
    expect(corrected.withCorrections({}).isSuggested(milk), isTrue);
    expect(corrected.withCorrections({}).lookup('Nachfülltinte'), isNull);
    expect(catalog.isSuggested(milk), isTrue);
  });

  test('Keeps explicit decisions through a revised catalog with the same stable ID', () {
    const corrections = {
      'atlas:one': {'supermarket': 'KEEP', 'hardware': 'EXCLUDE'},
    };
    final revised = ShoppingCatalog.fromJson(jsonEncode([
      [['atlas:one'], ['Neuer Name'], ['New name'], 'dairy', ['l'],
        ['EXCLUDE', 'UNCLEAR', 'KEEP']],
    ]), corrections: corrections);
    expect(revised.effectiveRelevance('atlas:one'), ['KEEP', 'UNCLEAR', 'EXCLUDE']);
    expect(revised.suggest('New name', 'en').single.product.id, 'atlas:one');
    expect(revised.corrections, corrections);
    expect(revised.withCorrections({}).effectiveRelevance('atlas:one'),
        ['EXCLUDE', 'UNCLEAR', 'KEEP']);
    expect(() => revised.withCorrections({'atlas:one': {'other': 'KEEP'}}),
        throwsArgumentError);
  });

  test('Uses the generated profile areas for mixed baskets in both locales', () async {
    final catalog = await ShoppingCatalog.load();
    const cases = [
      ('Milch', 'Milk', 'supermarket', 'chilled_dairy'),
      ('Eier', 'Eggs', 'supermarket', 'eggs'),
      ('Maultaschen', 'Maultaschen', 'supermarket', 'chilled_convenience'),
      ('TK-Nudeln', 'Frozen Pasta', 'supermarket', 'frozen'),
      ('Shampoo', 'Shampoo', 'drugstore', 'hair_care'),
      ('Zahnpasta', 'Toothpaste', 'drugstore', 'oral_care'),
      ('Pflaster', 'Adhesive Bandages', 'drugstore', 'health'),
      ('Schraube', 'Screw', 'hardware', 'fasteners'),
      ('Bohrmaschine', 'Drill', 'hardware', 'tools'),
      ('Steckdosenleiste', 'Power Strip', 'hardware', 'electrical'),
      ('Milch', 'Milk', 'hardware', 'other'),
    ];
    for (final (de, en, profile, expected) in cases) {
      expect(catalog.groupFor(de, null, profile), expected, reason: de);
      expect(catalog.groupFor(en, null, profile), expected, reason: en);
      expect(catalog.groupOrder(profile), contains(expected));
      expect(catalog.areaLabel(expected, profile, 'de'), isNotEmpty);
      expect(catalog.areaLabel(expected, profile, 'en'), isNotEmpty);
    }
    expect(catalog.groupFor('Milk', null, 'general'), 'dairy');
    expect(catalog.groupFor('Milk', 'household', 'drugstore'), 'household');
    expect(catalog.groupFor('Zange', null, 'hardware'), 'other');
    expect(catalog.groupFor('Zange', 'non_food', 'hardware'), 'non_food');
    expect(catalog.groupFor('Spezialteil XYZ', null, 'drugstore'), 'other');
    expect(catalog.groupOrder('general'), ShoppingCatalog.departments);
    for (final profile in ShoppingCatalog.assortmentProfiles) {
      final order = catalog.groupOrder(profile);
      expect(order, orderedEquals(order.toSet()));
      expect(order.last, 'other');
      expect(order, containsAll(ShoppingCatalog.departments));
    }
  });

  test('Separates explicit concept, local profile areas and legacy departments', () async {
    final catalog = await ShoppingCatalog.load();
    final combs = catalog.matchingProducts('Kamm');
    final hair = combs.singleWhere((product) => product.department == 'hygiene');
    final pet = combs.singleWhere((product) => product.department == 'pet');
    final choice = (conceptId: hair.id, areas: const <String, String>{});
    expect(catalog.lookup('Kamm'), isNull);
    expect(catalog.resolveProduct('Kamm', conceptId: hair.id), hair);
    expect(catalog.resolveProduct('Comb', conceptId: pet.id), pet);
    expect(catalog.unitHints('Kamm', 'household', conceptId: hair.id), hair.units);
    expect(catalog.groupFor('Kamm', null, 'general', placement: choice), 'hygiene');
    expect(catalog.groupFor('Kamm', null, 'drugstore', placement: choice), 'hair_care');
    expect(catalog.groupFor('Kamm', null, 'supermarket', placement: choice), 'personal_care');
    expect(catalog.groupFor('Kamm', null, 'hardware', placement: choice), 'other');
    expect(catalog.groupFor('Kamm', 'household', 'drugstore', placement: choice), 'household');
    final manual = (conceptId: hair.id, areas: const {'drugstore': 'oral_care'});
    expect(catalog.groupFor('Kamm', 'household', 'drugstore', placement: manual), 'oral_care');
    expect(catalog.groupFor('Kamm', 'household', 'hardware', placement: manual), 'household');
    final automatic = (conceptId: hair.id, areas: const {'drugstore': ShoppingCatalog.automaticArea});
    expect(catalog.groupFor('Kamm', 'household', 'drugstore', placement: automatic), 'hair_care');
    expect(catalog.groupFor('Kamm', 'household', 'general', placement: automatic), 'household');
    expect(catalog.groupFor('Unknown', null, 'hardware',
      placement: (conceptId: null, areas: const {'hardware': 'tools'})), 'tools');
    expect(catalog.groupFor('Kamm', 'household', 'drugstore',
      placement: (conceptId: hair.id, areas: const {'drugstore': 'removed_area'})), 'household');
    expect(catalog.groupFor('Milk', null, 'supermarket',
      placement: (conceptId: 'removed:id', areas: const {})), 'other');
    expect(catalog.groupFor('Renamed alias', null, 'drugstore', placement: choice), 'hair_care');
    for (final profile in ShoppingCatalog.assortmentProfiles) {
      expect(catalog.groupOrder(profile), containsAll(catalog.areaChoices(profile)));
      for (final area in catalog.areaChoices(profile)) {
        expect(catalog.groupFor('Unknown', null, profile,
          placement: (conceptId: null, areas: {profile: area})), area);
        if (profile != 'general') {
          expect(catalog.areaLabel(area, profile, 'de'), isNotEmpty);
          expect(catalog.areaLabel(area, profile, 'en'), isNotEmpty);
        }
      }
    }
  });

  test('Prefers profile relevance without removing cross-profile items or overrides', () async {
    final catalog = await ShoppingCatalog.load();
    final choices = catalog.suggest('Kamm', 'de', profile: 'hardware', limit: 50);
    expect(choices.first.product.department, 'pet');
    expect(choices.where((choice) => choice.name == 'Kamm')
        .map((choice) => choice.product.department), unorderedEquals(['pet', 'hygiene']));
    expect(catalog.suggest('Milk', 'en', profile: 'hardware')
        .any((choice) => choice.product.id == 'atlas:milk'), isTrue);
    final corrected = catalog.withCorrections({
      'atlas:milk': {'hardware': 'EXCLUDE'},
      'shopify:el-13-3-1-6#refill-ink': {'hardware': 'KEEP'},
    });
    expect(corrected.suggest('Milk', 'en', profile: 'hardware')
        .any((choice) => choice.product.id == 'atlas:milk'), isFalse);
    expect(corrected.lookup('Milk')?.id, 'atlas:milk');
    expect(corrected.groupFor('Nachfülltinte', null, 'hardware'), 'stationery');
    expect(corrected.withCorrections({}).lookup('Nachfülltinte'), isNull);
  });

  test('Rejects an incomplete area projection rather than silently dropping items', () {
    final source = File('catalog/relevance-candidates.json').readAsStringSync();
    final areas = jsonDecode(File('catalog/shopping-areas.json').readAsStringSync())
        as Map<String, dynamic>;
    (areas['rows'] as List).removeLast();
    expect(() => ShoppingCatalog.fromJson(source, shoppingAreas: jsonEncode(areas)),
        throwsFormatException);
  });

  test('Offers literal comb choices for personal and pet care', () async {
    final catalog = await ShoppingCatalog.load();
    for (final name in ['Kamm', 'Kämme', 'Comb', 'Combs']) {
      expect(catalog.lookup(name), isNull);
      final choices = catalog.suggest(name, 'de');
      expect(choices.where((choice) => choice.name == name)
          .map((choice) => choice.product.department),
          unorderedEquals(['hygiene', 'pet']));
    }
    expect(catalog.lookup('Fellkamm')?.department, 'pet');
    expect(catalog.lookup('Haarkamm')?.department, 'hygiene');
  });

  test('Distinguishes cleaning and hygiene forms in both locales', () async {
    final catalog = await ShoppingCatalog.load();
    final powder = catalog.lookup('Waschpulver');
    final pods = catalog.lookup('Laundry Pods');
    expect(powder?.department, 'household');
    expect(powder?.units.first, 'kg');
    expect(pods?.department, 'household');
    expect(pods?.units.first, 'pack');
    expect(powder?.id, isNot(pods?.id));

    expect(catalog.suggest('sonnenschutzst', 'de').first.name, 'Sonnenstick');
    expect(catalog.suggest('emery bo', 'en').first.name, 'Emery Board');
    expect(catalog.lookup('Duschöl')?.department, 'hygiene');
    expect(catalog.lookup('Nail Polish Remover')?.units.first, 'ml');
    expect(catalog.lookup('Feuchttücher'), isNull);
  });

  test('Distinguishes source-linked food and gardening variants', () async {
    final catalog = await ShoppingCatalog.load();
    final dry = catalog.lookup('Hundetrockenfutter');
    final wet = catalog.lookup('Wet Dog Food');
    expect(dry?.department, 'pet');
    expect(dry?.units.first, 'kg');
    expect(wet?.units.first, 'can');
    expect(dry?.id, isNot(wet?.id));
    expect(catalog.lookup('Kakteenerde')?.units.first, 'l');
    expect(catalog.lookup('Carrot Seeds')?.units.first, 'pack');
    expect(catalog.lookup('Folgemilch')?.department, 'baby');
    expect(catalog.lookup('Pre-Nahrung')?.id,
        isNot(catalog.lookup('1er-Milch')?.id));
    expect(catalog.suggest('kakteener', 'de').first.name, 'Kakteenerde');
  });

  test('Offers localized hardware and stationery variants', () async {
    final catalog = await ShoppingCatalog.load();
    final drill = catalog.lookup('Bohrmaschine');
    final bit = catalog.lookup('HSS Drill Bit');
    expect(bit?.department, 'non_food');
    expect(bit?.units.first, 'piece');
    expect(bit?.id, isNot(drill?.id));

    expect(catalog.suggest('aquarellbl', 'de').first.name, 'Aquarellblock');
    expect(catalog.suggest('watercolor pa', 'en').first.name, 'Watercolor Pad');

    // #37 intentionally excludes these stationery concepts by default.
    // Their original identities and purchase metadata remain correctable.
    expect(catalog.lookup('Toner Cartridge'), isNull);
    expect(catalog.lookup('Nachfülltinte'), isNull);
    final restored = catalog.withCorrections({
      'shopify:el-13-3-1-7#toner': {'hardware': 'KEEP'},
      'shopify:el-13-3-1-6#refill-ink': {'hardware': 'KEEP'},
    });
    final toner = restored.lookup('Toner Cartridge');
    final ink = restored.lookup('Nachfülltinte');
    expect(toner?.units.first, 'piece');
    expect(ink?.units.first, 'bottle');
    expect(toner?.id, isNot(ink?.id));
  });

  test('Separates hardware coatings from art supplies and sealant', () async {
    final catalog = await ShoppingCatalog.load();
    final coating = catalog.lookup('Acryl-Anstrichfarbe');
    final art = catalog.lookup('Craft Acrylic Paint');
    expect(coating?.department, 'non_food');
    expect(coating?.units.first, 'l');
    expect(art?.units.first, 'ml');
    expect(art?.id, isNot(coating?.id));
    expect(catalog.lookup('Acrylic Sealant')?.units.first, 'tube');
    expect(catalog.suggest('acryltin', 'de'), isEmpty);
    final restored = catalog.withCorrections({
      'shopify:ae-2-1-2-3-3-1': {'hardware': 'KEEP'},
    });
    expect(restored.suggest('acryltin', 'de').first.name, 'Acryltinte');
    expect(catalog.lookup('Woodworking Glue')?.units,
        ['bottle', 'g', 'ml']);
  });

  test('Offers grocery forms with different purchase units', () async {
    final catalog = await ShoppingCatalog.load();
    final dry = catalog.lookup('Weiße Bohnen');
    final tinned = catalog.lookup('Tinned White Beans');
    expect(dry?.department, 'grains');
    expect(dry?.units.first, 'g');
    expect(tinned?.department, 'preserved');
    expect(tinned?.units.first, 'can');
    expect(tinned?.id, isNot(dry?.id));

    expect(catalog.suggest('dinkelmeh', 'de').first.name, 'Dinkelmehl');
    expect(catalog.suggest('blueberry ja', 'en').first.name, 'Blueberry Jam');
    expect(catalog.lookup('Kaffeekapseln')?.units.first, 'pack');
    expect(catalog.lookup('Frozen Pizza Dough')?.department, 'frozen');
    expect(catalog.lookup('Pizzateig')?.department, 'deli');
  });

  test('Separates butcher, deli and frozen purchase forms', () async {
    final catalog = await ShoppingCatalog.load();
    final cases = {
      'Entenkeulen': ('meat_fish', 'piece'),
      'Ox Cheeks': ('meat_fish', 'g'),
      'Räuchermakrelenfilet': ('deli', 'g'),
      'Deli Chicken Breast': ('deli', 'g'),
      'Chilled Ravioli': ('deli', 'pack'),
      'TK-Blätterteig': ('frozen', 'pack'),
    };
    for (final entry in cases.entries) {
      final product = catalog.lookup(entry.key);
      expect((product?.department, product?.units.first), entry.value,
          reason: entry.key);
    }
    expect(catalog.lookup('Ham')?.id, isNot(catalog.lookup('Cooked Ham')?.id));
    expect(catalog.lookup('Cod')?.id, isNot(catalog.lookup('Cod Fillet')?.id));
  });

  test('Resolves everyday gap additions and aliases in both languages', () async {
    final catalog = await ShoppingCatalog.load();
    final cases = {
      'Vanillezucker': ('Vanilla Sugar', 'baking', 'sachet'),
      'Cornflakes': ('Corn Flakes', 'breakfast', 'g'),
      'Trinkkakao': ('Hot Chocolate Mix', 'coffee_tea', 'g'),
      'Instantnudeln': ('Instant Noodles', 'grains', 'pack'),
      'Ravioli (Dose)': ('Canned Ravioli', 'preserved', 'can'),
      'Frischer Nudelteig': ('Fresh Pasta Dough', 'deli', 'pack'),
      'Maultaschen': ('Fresh Maultaschen', 'deli', 'pack'),
      'Gekühlte Fertigsuppe': ('Chilled Soup', 'deli', 'pack'),
      'TK-Nudeln': ('Frozen Pasta', 'frozen', 'pack'),
      'TK-Kräuter': ('Frozen Herbs', 'frozen', 'pack'),
      'Pflaster': ('Adhesive Bandages', 'hygiene', 'pack'),
      'Mullbinde': ('Gauze Bandage', 'hygiene', 'roll'),
      'Arbeitshandschuhe': ('Work Gloves', 'non_food', 'pair'),
      'Mehrfachsteckdose': ('Power Strip', 'non_food', 'piece'),
      'Dichtungsring': ('O-Ring', 'non_food', 'piece'),
      'Duschkopf': ('Shower Head', 'non_food', 'piece'),
      'Limonade': ('Lemonade', 'drinks', 'l'),
      'Spülung': ('Hair Conditioner', 'hygiene', 'ml'),
    };
    for (final entry in cases.entries) {
      final (english, department, unit) = entry.value;
      final product = catalog.lookup(entry.key);
      expect(product, isNotNull, reason: entry.key);
      expect(catalog.lookup(english)?.id, product!.id, reason: english);
      expect((product.department, product.units.first), (department, unit),
          reason: entry.key);
      expect(catalog.isSuggested(product.id), isTrue);
    }
    expect(catalog.lookup('Frische Ravioli')?.id,
        isNot(catalog.lookup('Ravioli (Dose)')?.id));
    expect(catalog.lookup('Nudeln')?.id,
        isNot(catalog.lookup('TK-Nudeln')?.id));
    expect(catalog.germanName('Maultaschen', plural: false), 'Maultasche');
    expect(catalog.germanName('TK-Pasta', plural: true), 'TK-Pasta');
    expect(catalog.germanName('Gehörschutz', plural: true), 'Gehörschutz');
    expect(catalog.germanName('Baugips', plural: true), 'Baugips');
  });

  test('Leaves generic filters open and resolves qualified household supplies',
      () async {
    final catalog = await ShoppingCatalog.load();
    for (final name in ['Filter', 'Filters', 'Starter Kits']) {
      expect(catalog.lookup(name), isNull, reason: name);
    }
    expect(catalog.lookup('Staubsaugerfilter')?.department, 'household');
    expect(catalog.lookup('Vacuum Filters')?.units.first, 'pack');
    expect(catalog.lookup('Aquarium Filter')?.department, 'pet');
    expect(catalog.lookup('Kaffeefilter')?.department, 'coffee_tea');
  });

  test('Inflects known German names throughout the catalog', () async {
    final catalog = await ShoppingCatalog.load();
    final cases = {
      'Apfel': 'Äpfel',
      'Ei': 'Eier',
      'Kartoffel': 'Kartoffeln',
      'Brot': 'Brote',
      'Bratwurst': 'Bratwürste',
      'Zahnbürste': 'Zahnbürsten',
      'Windel': 'Windeln',
      'Kerze': 'Kerzen',
    };
    for (final entry in cases.entries) {
      expect(catalog.germanName(entry.key, plural: true), entry.value,
          reason: entry.key);
    }
    expect(catalog.lookup('Apfel')?.department, 'produce');
    expect(catalog.germanName('Äpfel', plural: false), 'Apfel');
    expect(catalog.germanName('Ganze Tomaten (Dose)', plural: false),
        'Ganze Tomate (Dose)');
    for (final name in ['Mehl', 'Milch', 'Magermilch', 'Backpapier', 'Blumenkohl',
      'Äpfel vom Markt', 'Zange']) {
      expect(catalog.germanName(name, plural: true), name);
    }
  });

  test('Keeps canned tomato variants distinct with the can unit', () async {
    final catalog = await ShoppingCatalog.load();
    final names = [
      'Dosentomaten',
      'Ganze Tomaten (Dose)',
      'Cherrytomaten (Dose)',
      'Fein stückige Tomaten (Dose)',
      'Passierte Tomaten (Dose)',
    ];
    final ids = <String>{};
    for (final name in names) {
      final item = catalog.lookup(name);
      expect(item?.department, 'preserved', reason: name);
      expect(item?.units.first, 'can', reason: name);
      expect(ids.add(item!.id), isTrue, reason: name);
    }
    expect(catalog.lookup('Passierte Tomaten')?.units.first, 'pack');
  });

  test('Reports the separate department sample through runtime lookup',
      () async {
    final catalog = await ShoppingCatalog.load();
    final sample = jsonDecode(
      File('catalog/department-quality-sample.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    for (final entry in sample.entries) {
      final rows = entry.value as List;
      var departments = 0;
      var firstUnits = 0;
      var offeredUnits = 0;
      for (final List row in rows) {
        final locale = row[0] as String;
        final name = row[1] as String;
        final unit = row[2] as String;
        final product = catalog.lookup(name);
        final correctDepartment = product?.department == entry.key;
        final units = product?.units ?? const <String>[];
        final correctFirstUnit = correctDepartment && units.first == unit;
        if (correctDepartment) departments++;
        if (correctFirstUnit) firstUnits++;
        if (correctDepartment && units.contains(unit)) offeredUnits++;
        if (!correctFirstUnit) {
          debugPrintSynchronously('AUDIT MISS ${entry.key}/$locale $name: '
              '${product?.department}/${product?.units.first} '
              'expected ${entry.key}/$unit');
        }
      }
      debugPrintSynchronously('AUDIT ${entry.key} ${rows.length}: '
          'department $departments, first unit $firstUnits, offered unit $offeredUnits');
    }
  });

  test('Evaluates the frozen benchmark through runtime exact lookup', () async {
    final catalog = await ShoppingCatalog.load();
    final benchmark = jsonDecode(File('catalog/semantic-benchmark.json').readAsStringSync())
        as Map<String, dynamic>;
    final domains = benchmark['domains'] as Map<String, dynamic>;
    for (final domain in domains.entries) {
      final rows = domain.value as List;
      var categories = 0;
      var units = 0;
      final counts = {'de': [0, 0, 0], 'en': [0, 0, 0]};
      for (final row in rows) {
        final locale = row[0] as String;
        final name = row[1] as String;
        final product = catalog.lookup(name);
        final categoryCorrect = product?.department == row[2];
        final unitCorrect = product?.units.first == row[3];
        counts[locale]![0]++;
        if (categoryCorrect) {
          categories++;
          counts[locale]![1]++;
        }
        if (unitCorrect) {
          units++;
          counts[locale]![2]++;
        }
        if (!categoryCorrect || !unitCorrect) {
          debugPrintSynchronously('MISS ${domain.key}/$locale $name: '
              '${product?.department}/${product?.units.first} '
              'expected ${row[2]}/${row[3]}');
        }
      }
      debugPrintSynchronously('${domain.key}: category $categories/${rows.length}, '
          'unit $units/${rows.length}; locale [total, category, unit]: $counts');
    }
    for (final row in benchmark['abstain'] as List) {
      expect(catalog.lookup(row[1] as String), isNull, reason: row[1] as String);
    }
    // The positive >=95% per-domain gate remains a draft-PR acceptance
    // criterion; this test reports every miss without modifying the fixture.
  });
}
