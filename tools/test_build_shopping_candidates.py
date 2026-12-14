import json
import unittest
from collections import Counter

from build_shopping_candidates import (
    CANDIDATES, NAMES, REFINEMENTS, SHOPIFY, TAXONOMY, build_candidates,
    label_collisions, refine_candidates, review_candidates, unfiltered_candidates,
    RELEVANCE, RELEVANCE_CANDIDATES, RELEVANCE_OVERRIDES, GAP_REFINEMENTS, PROFILES,
)
from build_shopping_areas import AREAS, RULES, OVERRIDES, build_areas, encode_areas
from import_ingredient_atlas import DESTINATION, encode_vocabulary, git_blob_hash


class ConsolidationTest(unittest.TestCase):
    def setUp(self):
        self.source = [["apple", "Apple", "produce", None, ["pomme"]],
                       ["soap", "Soap", "personal", None, []]]
        self.curated = [["apple", "produce", ["piece", "kg"],
                         ["Apfel", "Äpfel"], ["Apple", "Apples"], []],
                        ["soap", "hygiene", ["piece"], ["Seife"], ["Soap"], []]]
        self.shopify = {
            "profiles": {"g": ["g"], "piece": ["piece"]},
            "rows": [["fb-1", "A\u0308PFEL", " apples ", "produce", "g"],
                     ["hb-1", "Seife", "Soap", "hygiene", "piece"],
                     ["hg-1", "Seife", "Soap", "household", "piece"],
                     ["hg-2", "Apfel", "Apple Cutter", "household", "piece"]],
        }

    def build(self):
        return build_candidates(self.source, self.curated, self.shopify)

    def test_bilingual_merge_and_curated_units(self):
        rows = self.build()
        self.assertEqual(rows[0], [["atlas:apple", "shopify:fb-1"],
                                  ["Apfel", "Äpfel"], ["Apple", "Apples"],
                                  "produce", ["piece", "kg"]])
        self.assertNotIn("pomme", rows[0][2])
        self.assertEqual(rows[1][0], ["atlas:soap", "shopify:hb-1"])
        self.assertEqual(rows[2][0], ["shopify:hg-1"])
        self.assertEqual(rows[3][0], ["shopify:hg-2"])
        self.assertEqual(label_collisions(rows), {"de": ["apfel", "seife"], "en": ["soap"]})

    def test_reviewed_link_does_not_import_bad_label(self):
        self.shopify["rows"][1][1] = "Unpassender Begriff"
        self.curated[1][-1] = ["hb-1"]
        row = self.build()[1]
        self.assertEqual(row[0], ["atlas:soap", "shopify:hb-1"])
        self.assertEqual(row[1], ["Seife"])

    def test_ambiguous_pair_is_not_merged(self):
        self.source.append(["other-apple", "Apple", "produce", None, []])
        self.curated.insert(1, ["other-apple", "produce", ["g"],
                                ["Äpfel"], ["Apples"], []])
        rows = self.build()
        self.assertEqual(rows[0][0], ["atlas:apple"])
        self.assertEqual(rows[1][0], ["atlas:other-apple"])
        self.assertIn(["shopify:fb-1"], [row[0] for row in rows])

    def test_rejects_cross_department_and_duplicate_links(self):
        for links in (["hg-1"], ["hb-1", "hb-1"], ["missing"]):
            with self.subTest(links=links):
                self.curated[1][-1] = links
                with self.assertRaises(ValueError):
                    self.build()

    def test_rejects_link_to_different_bilingual_match(self):
        self.source.append(["other-apple", "Pear", "produce", None, []])
        self.curated.insert(1, ["other-apple", "produce", ["piece"],
                                ["Birne"], ["Pear"], ["fb-1"]])
        with self.assertRaises(ValueError):
            self.build()

    def test_rejects_unknown_slug_invalid_unit_and_duplicate_name(self):
        for column, value in ((0, "missing"), (2, ["calories"]),
                              (3, ["Apfel", " APFEL "]), (4, "Apple"), (2, "g")):
            with self.subTest(column=column):
                original = self.curated[0][column]
                self.curated[0][column] = value
                with self.assertRaises(ValueError):
                    self.build()
                self.curated[0][column] = original


class RefinementTest(unittest.TestCase):
    def setUp(self):
        self.rows = [
            [["atlas:brush", "shopify:hb-1"], ["Bürste"], ["Brush"], "hygiene", ["piece"]],
            [["shopify:ap-1"], ["Bürste"], ["Brush"], "pet", ["piece"]],
            [["shopify:ha-1"], ["Werkzeug"], ["Tool"], "non_food", ["piece"]],
            [["atlas:paper"], ["Papier"], ["Paper"], "non_food", ["pack"]],
        ]
        self.taxonomy = [["os-1", "Schreibpapier", "Writing Paper"]]
        self.refinements = [
            [["atlas:brush", "shopify:hb-1"], ["Haarbürste", "Bürste"],
             ["Hair Brush", "Brush"], "hygiene", ["piece"]],
            [["shopify:ap-1"], ["Fellbürste", "Bürste"],
             ["Pet Brush", "Brush"], "pet", ["piece"]],
            [["shopify:os-1"], ["Schreibpapier"], ["Writing Paper"], "non_food", ["pack"]],
        ]

    def test_selection_and_qualified_ambiguity(self):
        rows = refine_candidates(self.rows, self.taxonomy, self.refinements)
        self.assertEqual(rows, [self.rows[3], *self.refinements])
        self.assertEqual(label_collisions(rows), {"de": ["bürste"], "en": ["brush"]})

    def test_rejects_partial_or_split_consolidated_row(self):
        row = self.refinements[0]
        for replacements in ([[["atlas:brush"], *row[1:]]],
                             [[["atlas:brush"], *row[1:]], [["shopify:hb-1"], *row[1:]]]):
            with self.subTest(replacements=replacements):
                with self.assertRaises(ValueError):
                    refine_candidates(self.rows, self.taxonomy, replacements)

    def test_rejects_unknown_or_duplicate_source(self):
        row = self.refinements[2]
        for refs in (["shopify:missing"], ["shopify:os-1", "shopify:os-1"], []):
            with self.subTest(refs=refs):
                with self.assertRaises(ValueError):
                    refine_candidates(self.rows, self.taxonomy, [[refs, *row[1:]]])
        with self.assertRaises(ValueError):
            refine_candidates(self.rows, self.taxonomy, [row, row])

    def test_authored_variants_keep_their_pinned_parent_and_distinct_identity(self):
        generic = self.refinements[2]
        variant = [["shopify:os-1#graph"], ["Millimeterpapier"],
                   ["Graph Paper"], "non_food", ["pack", "sheet"]]
        self.assertEqual(refine_candidates(
            self.rows, self.taxonomy, [generic, variant]),
            [self.rows[0], self.rows[1], self.rows[3], generic, variant])
        for refs in (["shopify:missing#graph"], ["shopify:os-1#"],
                     ["shopify:os-1#Bad/slug"], ["shopify:os-1#graph#other"],
                     ["atlas:brush#variant"],
                     ["shopify:os-1#graph", "shopify:os-1"]):
            with self.subTest(refs=refs):
                with self.assertRaises(ValueError):
                    refine_candidates(self.rows, self.taxonomy, [[refs, *variant[1:]]])
        with self.assertRaises(ValueError):
            refine_candidates(self.rows, self.taxonomy, [variant, variant])

    def test_authored_variants_do_not_implicitly_select_non_food_parent(self):
        parent = self.rows[2]
        taxonomy = [*self.taxonomy, ["ha-1", "Werkzeug", "Tool"]]
        variants = [
            [["shopify:ha-1#hand"], ["Handwerkzeug"], ["Hand Tool"],
             "non_food", ["piece"]],
            [["shopify:ha-1#power"], ["Elektrowerkzeug"], ["Power Tool"],
             "non_food", ["piece"]],
        ]
        retained = [self.rows[0], self.rows[1], self.rows[3]]
        self.assertEqual(refine_candidates(self.rows, taxonomy, variants),
                         [*retained, *variants])
        self.assertEqual(refine_candidates(self.rows, taxonomy, [parent, *variants]),
                         [*retained, parent, *variants])

    def test_rejects_invalid_semantics(self):
        row = self.refinements[2]
        with self.assertRaises(ValueError):
            refine_candidates(self.rows, self.taxonomy, [[*row[:4], ["calories"]]])


class RelevanceCorrectionTest(unittest.TestCase):
    def setUp(self):
        self.rows = [
            [["atlas:one"], ["Milch"], ["Milk"], "dairy", ["l"]],
            [["atlas:two"], ["Limonade"], ["Lemonade"], "drinks", ["l"]],
        ]
        self.audit = {
            "profiles": PROFILES,
            "rows": [
                [["atlas:one"], "Milch", "Milk", ["KEEP", "EXCLUDE", "EXCLUDE"]],
                [["atlas:two"], "Limonade", "Lemonade", ["EXCLUDE", "UNCLEAR", "EXCLUDE"]],
            ],
        }

    def test_explicit_decisions_win_only_for_the_chosen_profile(self):
        reviewed = review_candidates(self.rows, self.audit, {
            "atlas:one": {"supermarket": "EXCLUDE"},
            "atlas:two": {"supermarket": "KEEP"},
        })
        self.assertEqual([row[:5] for row in reviewed], self.rows)
        self.assertEqual([row[5] for row in reviewed],
                         [["EXCLUDE", "EXCLUDE", "EXCLUDE"], ["KEEP", "UNCLEAR", "EXCLUDE"]])
        self.assertEqual(self.audit["rows"][0][3][0], "KEEP")
        self.assertEqual(self.audit["rows"][1][3][0], "EXCLUDE")

    def test_rejects_unknown_ids_profiles_and_non_explicit_decisions(self):
        for overrides in (
            {"atlas:missing": {"supermarket": "KEEP"}},
            {"atlas:one": {"other": "KEEP"}},
            {"atlas:one": {"supermarket": "UNCLEAR"}},
            {"atlas:one": {}},
            {"atlas:one": ["KEEP"]},
            [],
        ):
            with self.subTest(overrides=overrides):
                with self.assertRaises(ValueError):
                    review_candidates(self.rows, self.audit, overrides)


class InventoryTest(unittest.TestCase):
    def test_everyday_cleaning_and_personal_care_families(self):
        rows = unfiltered_candidates()
        for name, department, unit in (
            ("Fliesenreiniger", "household", "ml"),
            ("Wäschenetz", "household", "piece"),
            ("Mop Refill", "household", "piece"),
            ("Duster Refill", "household", "pack"),
            ("Bath Bombs", "hygiene", "piece"),
            ("Haarwachs", "hygiene", "g"),
            ("Rasierhobel", "hygiene", "piece"),
            ("Interdental Brush", "hygiene", "pack"),
        ):
            with self.subTest(name=name):
                matches = [row for row in rows
                           if name in row[1] or name in row[2]]
                self.assertEqual(len(matches), 1)
                self.assertEqual((matches[0][3], matches[0][4][0]),
                                 (department, unit))

    def test_cleaning_and_hygiene_forms_have_distinct_catalog_identities(self):
        rows = unfiltered_candidates()
        for first, second, department, units in (
            ("Waschpulver", "Laundry Pods", "household", ("kg", "pack")),
            ("Drain Cleaner Gel", "Rohrreiniger-Granulat", "household", ("ml", "g")),
            ("Microfiber Cloth", "Surface Cleaning Wipes", "household", ("pack", "pack")),
            ("Sun Protection Stick", "Sonnenschutzspray", "hygiene", ("piece", "ml")),
            ("Handzahnbürsten", "Aufsteckbürste", "hygiene", ("piece", "pack")),
            ("Nagelknipser", "Emery Board", "hygiene", ("piece", "pack")),
        ):
            with self.subTest(first=first, second=second):
                matches = [[row for row in rows if name in row[1] or name in row[2]]
                           for name in (first, second)]
                self.assertEqual(list(map(len, matches)), [1, 1])
                left, right = (match[0] for match in matches)
                self.assertNotEqual(left[0], right[0])
                self.assertEqual((left[3], right[3]), (department, department))
                self.assertEqual((left[4][0], right[4][0]), units)

    def test_garden_and_pet_variants_are_separate_concepts(self):
        rows = unfiltered_candidates()
        for name, department, unit in (
            ("Kakteenerde", "non_food", "l"),
            ("Cucumber Seeds", "non_food", "pack"),
            ("Gartensprüher", "non_food", "piece"),
            ("Orchid Fertilizer", "non_food", "ml"),
            ("Dry Cat Food", "pet", "kg"),
            ("Wet Dog Food", "pet", "can"),
            ("Guinea Pig Food", "pet", "kg"),
            ("Katzentoilettenbeutel", "pet", "pack"),
            ("Folgemilch", "baby", "g"),
            ("Spucktuch", "baby", "piece"),
        ):
            with self.subTest(name=name):
                matches = [row for row in rows
                           if name in row[1] or name in row[2]]
                self.assertEqual(len(matches), 1)
                self.assertEqual((matches[0][3], matches[0][4][0]),
                                 (department, unit))

    def test_hardware_and_stationery_variants_keep_distinct_purchase_profiles(self):
        rows = unfiltered_candidates()
        for first, second, first_unit, second_unit in (
            ("Bohrmaschine", "Metal Drill Bit", "piece", "piece"),
            ("Farbroller", "Paint Roller Sleeve", "piece", "piece"),
            ("Holzbeize", "Kontaktklebstoff", "l", "tube"),
            ("Aquarellblock", "Craft Tissue Paper", "piece", "pack"),
            ("Nachfülltinte", "Tonerkartusche", "bottle", "piece"),
            ("Mignonbatterie", "Microbatterie", "pack", "pack"),
        ):
            with self.subTest(first=first, second=second):
                matches = [[row for row in rows if name in row[1] or name in row[2]]
                           for name in (first, second)]
                self.assertEqual(list(map(len, matches)), [1, 1])
                left, right = (match[0] for match in matches)
                self.assertNotEqual(left[0], right[0])
                self.assertEqual((left[3], right[3]), ("non_food", "non_food"))
                self.assertEqual((left[4][0], right[4][0]), (first_unit, second_unit))

    def test_grocery_families_preserve_distinct_forms_and_purchase_units(self):
        rows = unfiltered_candidates()
        for first, second, first_profile, second_profile in (
            ("Weiße Bohnen", "Tinned White Beans",
             ("grains", "g"), ("preserved", "can")),
            ("Spelt Flour", "Sushi Rice", ("baking", "kg"), ("grains", "g")),
            ("Zimtstangen", "Zimtpulver", ("seasoning", "g"), ("seasoning", "g")),
            ("Espressopulver", "Coffee Capsules",
             ("coffee_tea", "g"), ("coffee_tea", "pack")),
            ("Pizzateig", "Frozen Pizza Dough",
             ("deli", "pack"), ("frozen", "pack")),
        ):
            with self.subTest(first=first, second=second):
                matches = [[row for row in rows if name in row[1] or name in row[2]]
                           for name in (first, second)]
                self.assertEqual(list(map(len, matches)), [1, 1])
                left, right = (match[0] for match in matches)
                self.assertNotEqual(left[0], right[0])
                self.assertEqual((left[3], left[4][0]), first_profile)
                self.assertEqual((right[3], right[4][0]), second_profile)

    def test_reproducible_projection(self):
        source = (DESTINATION / "vocabulary.json").read_bytes()
        taxonomy = TAXONOMY.read_bytes()
        self.assertEqual(git_blob_hash(source), "886020810af63b933cc1c3fe89af98704b9b624b")
        self.assertEqual(git_blob_hash(taxonomy), "33ec55cb9819219832dfeac78fcbae2e99453eaf")
        curated = json.loads(NAMES.read_bytes())
        shopify = json.loads(SHOPIFY.read_bytes())
        candidates = build_candidates(json.loads(source), curated, shopify)
        original_refs = [ref for row in candidates for ref in row[0]]
        self.assertEqual(Counter(original_refs), Counter(
            [f"atlas:{row[0]}" for row in curated]
            + [f"shopify:{row[0]}" for row in shopify["rows"]]))

        refinements = json.loads(REFINEMENTS.read_bytes())
        rows = refine_candidates(candidates, json.loads(taxonomy), refinements)
        payload = CANDIDATES.read_bytes()
        audit = json.loads(RELEVANCE.read_bytes())
        baseline = review_candidates(rows, audit, {})
        self.assertEqual(sum("KEEP" in row[5] for row in baseline), 1801)
        reviewed = review_candidates(
            rows, audit, json.loads(RELEVANCE_OVERRIDES.read_bytes()),
            gaps=json.loads(GAP_REFINEMENTS.read_bytes()), taxonomy=json.loads(taxonomy),
        )
        self.assertEqual(RELEVANCE_CANDIDATES.read_bytes(), encode_vocabulary(reviewed))
        areas = build_areas(reviewed, json.loads(RULES.read_bytes()),
                            json.loads(OVERRIDES.read_bytes()), PROFILES)
        self.assertEqual(AREAS.read_bytes(), encode_areas(areas))
        filtered = [row[:5] for row in reviewed if "KEEP" in row[5]]
        self.assertEqual(payload, encode_vocabulary(filtered))
        for locale, names in label_collisions(filtered).items():
            self.assertLessEqual(set(names), set(label_collisions(rows)[locale]))
        refs = [ref for row in rows for ref in row[0]]
        self.assertEqual(len(refs), len(set(refs)))
        row_by_ref = {ref: row for row in rows for ref in row[0]}
        for refinement in refinements:
            for ref in refinement[0]:
                self.assertEqual(row_by_ref.get(ref), refinement, ref)

        # Only unselected Shopify-only non-food rows may disappear. Derive
        # the check from source selection, so enrichment cannot stale a count.
        selected = {ref for row in refinements for ref in row[0]}
        required = {ref for row in candidates
                    if row[3] != "non_food" or any(ref.startswith("atlas:") for ref in row[0])
                    for ref in row[0]}
        self.assertEqual(set(refs), required | selected)
        taxonomy_ids = {f"shopify:{row[0]}" for row in json.loads(taxonomy)}
        self.assertTrue(all(ref.split("#")[0] in taxonomy_ids
                            for ref in refs if "#" in ref))
        self.assertTrue(any(ref not in row_by_ref for ref in original_refs))
        self.assertEqual(len({row[3] for row in rows}), 19)
        self.assertLessEqual(len(payload), 1024 * 1024)
        collisions = label_collisions(rows)
        self.assertEqual(collisions, {
            "de": ["brezeln","brotbeutel","feuchttücher","kamm","kämme","trimmer","zange"],
            "en": ["celery","comb","combs","pretzels","trimmers"],
        })
        print(f"\nCombined candidates: {len(rows)} rows; {len(payload)} bytes; "
              f"unresolved labels: {collisions}")


if __name__ == "__main__":
    unittest.main()
