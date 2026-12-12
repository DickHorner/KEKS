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

    final toner = catalog.lookup('Toner Cartridge');
    final ink = catalog.lookup('Nachfülltinte');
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
    expect(catalog.suggest('acryltin', 'de').first.name, 'Acryltinte');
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
    expect(catalog.lookup('Pizzateig')?.department, 'convenience');
  });

  test('Separates butcher, deli and frozen purchase forms', () async {
    final catalog = await ShoppingCatalog.load();
    final cases = {
      'Entenkeulen': ('meat_fish', 'piece'),
      'Ox Cheeks': ('meat_fish', 'g'),
      'Räuchermakrelenfilet': ('deli', 'g'),
      'Deli Chicken Breast': ('deli', 'g'),
      'Chilled Ravioli': ('convenience', 'pack'),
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

  test('Separates convenience from dried, canned and frozen products', () async {
    final catalog = await ShoppingCatalog.load();
    final cases = {
      'Fertignudelteig': ('convenience', 'pack'),
      'Tortellini': ('convenience', 'pack'),
      'Fresh Pasta': ('convenience', 'pack'),
      'Frische Eiernudeln': ('convenience', 'pack'),
      'Frische Gnocchi': ('convenience', 'pack'),
      'Fertigsuppe': ('convenience', 'pack'),
      'Chilled Lentil Soup': ('convenience', 'pack'),
      'Tütensuppe': ('preserved', 'pack'),
      'Canned Soup': ('preserved', 'can'),
      'Pasta': ('grains', 'g'),
      'Frozen Lasagna': ('frozen', 'piece'),
    };
    for (final entry in cases.entries) {
      final item = catalog.lookup(entry.key);
      expect((item?.department, item?.units.first), entry.value, reason: entry.key);
    }
    expect(catalog.suggest('fertignudel', 'de').first.product.department, 'convenience');
    expect(catalog.lookup('Fertigsuppe')?.id, isNot(catalog.lookup('Tütensuppe')?.id));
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
