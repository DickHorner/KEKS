import copy
import json
import unittest
from collections import Counter

from build_shopping_candidates import PROFILES, RELEVANCE_CANDIDATES
from build_shopping_areas import AREAS, RULES, OVERRIDES, build_areas, encode_areas


class ShoppingAreasTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.rows = json.loads(RELEVANCE_CANDIDATES.read_bytes())
        cls.rules = json.loads(RULES.read_bytes())
        cls.overrides = json.loads(OVERRIDES.read_bytes())
        cls.areas = build_areas(cls.rows, cls.rules, cls.overrides, PROFILES)
        cls.by_id = {row[0]: row[1] for row in cls.areas["rows"]}
        cls.products = {row[0][0]: row for row in cls.rows}

    def test_complete_reproducible_bilingual_projection(self):
        self.assertEqual(AREAS.read_bytes(), encode_areas(self.areas))
        self.assertEqual(encode_areas(self.areas), encode_areas(
            build_areas(self.rows, self.rules, self.overrides, PROFILES)))
        self.assertEqual([row[0] for row in self.areas["rows"]],
                         [row[0][0] for row in self.rows])
        self.assertEqual(len(self.by_id), len(self.rows))
        for identifier, areas, reasons in self.areas["rows"]:
            self.assertEqual(len(areas), len(PROFILES))
            self.assertEqual(len(reasons), len(PROFILES))
            for profile, area, reason in zip(PROFILES, areas, reasons):
                self.assertIn(area, self.areas["profiles"][profile])
                self.assertEqual(len(self.areas["labels"][area]), 2)
                self.assertTrue(reason, identifier)
        for i, profile in enumerate(PROFILES):
            counts = Counter(self.by_id[row[0][0]][i] for row in self.rows
                             if row[5][i] == "KEEP")
            self.assertEqual(sum(counts.values()),
                             sum(row[5][i] == "KEEP" for row in self.rows))
            self.assertIn("other", self.areas["profiles"][profile])

    def test_supermarket_product_form_contrasts(self):
        cases = {
            "atlas:flour": "baking",
            "atlas:baking-powder": "baking",
            "shopify:fb-2-5-36-1#dry": "baking",
            "atlas:fresh-yeast": "chilled_dairy",
            "atlas:egg": "eggs",
            "shopify:fb-2-12-1-4": "eggs",
            "atlas:milk": "chilled_dairy",
            "shopify:fb-2-6-9#fresh": "chilled_dairy",
            "shopify:fb-2-6-9#uht": "shelf_stable_milk",
            "atlas:oat-milk": "shelf_stable_milk",
            "atlas:pasta": "grains",
            "atlas:fresh-egg-pasta": "chilled_convenience",
            "shopify:fb-2-14#fresh-ravioli": "chilled_convenience",
            "shopify:fb-2-14#fresh-tortellini": "chilled_convenience",
            "shopify:fb-2-15-2#lasagne": "frozen",
            "atlas:pizza-dough": "chilled_convenience",
            "atlas:frozen-pizza-dough": "frozen",
            "atlas:puff-pastry": "chilled_convenience",
            "shopify:fb-2-5-16-1#frozen-puff": "frozen",
            "atlas:tomato": "produce",
            "atlas:canned-tomatoes": "preserved",
            "atlas:green-bean": "produce",
            "shopify:fb-2-10-8-4#frozen-green": "frozen",
            "atlas:laundry-detergent": "cleaning",
            "shopify:hg-11-2-3-13-1": "household_goods",
            "atlas:parchment-paper": "paper_wrap",
            "atlas:paper-towels": "paper_wrap",
            "atlas:beer": "alcohol",
            "atlas:apple-juice": "drinks",
            "shopify:fb-2-19-6": "grains",
            "atlas:salami": "cold_cuts",
            "atlas:canned-tuna-water": "preserved",
        }
        for identifier, expected in cases.items():
            with self.subTest(identifier=identifier):
                self.assertEqual(self.by_id[identifier][0], expected)
                self.assertEqual(self.products[identifier][5][0], "KEEP")

    def test_drugstore_and_hardware_are_not_supermarket_departments(self):
        cases = {
            "drugstore": {
                "atlas:shampoo": "hair_care",
                "atlas:toothpaste": "oral_care",
                "atlas:body-lotion": "body_care",
                "atlas:face-cream": "face_cosmetics",
                "atlas:tampons": "menstrual_care",
                "atlas:hand-sanitizer": "health",
                "atlas:laundry-detergent": "cleaning",
                "atlas:paper-towels": "paper_wrap",
                "shopify:os-4-9-11": "stationery",
                "shopify:hg-12-1-18-2": "garden",
            },
            "hardware": {
                "shopify:ha-6-14-6-15": "fasteners",
                "shopify:ha-15-20": "tools",
                "shopify:hg-13-7-4": "electrical",
                "shopify:ha-1-6-1": "paint",
                "shopify:ha-15-42-2": "paint",
                "shopify:ha-1-2#wood-glue": "adhesives",
                "shopify:hg-12-1-18-2": "garden",
                "atlas:zip-ties": "fasteners",
                "atlas:laundry-detergent": "cleaning",
                "shopify:hb-3-2-5-1-6": "bathroom",
            },
        }
        for profile, products in cases.items():
            i = PROFILES.index(profile)
            for identifier, expected in products.items():
                with self.subTest(profile=profile, identifier=identifier):
                    self.assertEqual(self.by_id[identifier][i], expected)
                    self.assertEqual(self.products[identifier][5][i], "KEEP")

    def test_restored_products_and_approved_corrections_keep_identity(self):
        identifier = "shopify:el-13-3-1-6#refill-ink"  # excluded printer refill ink
        self.assertEqual(self.products[identifier][5], ["EXCLUDE"] * 3)
        self.assertEqual(self.by_id[identifier][0], "stationery")
        revised = copy.deepcopy(self.rows)
        item = next(row for row in revised if row[0][0] == identifier)
        item[1][0], item[2][0] = "Druckernachfülltinte", "Printer refill"
        item[5][0] = "KEEP"
        areas = build_areas(revised, self.rules, {
            identifier: {"supermarket": "other"},
            "atlas:egg": {"supermarket": "chilled_dairy"},
        }, PROFILES)
        by_id = {row[0]: row[1:] for row in areas["rows"]}
        self.assertEqual(by_id[identifier],
                         [["other", *self.by_id[identifier][1:]],
                          [f"override:{identifier}", "craft_and_office", "craft_and_office"]])
        self.assertEqual(by_id["atlas:egg"][0][0], "chilled_dairy")
        self.assertEqual(self.by_id["atlas:egg"][0], "eggs")
        self.assertEqual(self.by_id[identifier][0], "stationery")

    def test_rejects_bad_overrides_and_unresolved_source_conflicts(self):
        for overrides in (
            {"atlas:missing": {"supermarket": "produce"}},
            {"atlas:egg": {"mixed": "eggs"}},
            {"atlas:egg": {"drugstore": "eggs"}},
            {"atlas:egg": {}},
        ):
            with self.subTest(overrides=overrides):
                with self.assertRaises(ValueError):
                    build_areas(self.rows, self.rules, overrides, PROFILES)

        # The existing consolidated tape has a hardware and an office source.
        # Removing its exact default makes the following source conflict explicit.
        rules = copy.deepcopy(self.rules)
        rules["concepts"] = [rule for rule in rules["concepts"]
                             if rule[0] != "all_purpose_tape_default"]
        with self.assertRaisesRegex(ValueError, "Conflicting shopping areas: shopify:ha-1-3/hardware"):
            build_areas(self.rows, rules, {}, PROFILES)
        fixed = build_areas(self.rows, rules, {
            "shopify:ha-1-3": {"hardware": "adhesives"},
        }, PROFILES)
        row = next(row for row in fixed["rows"] if row[0] == "shopify:ha-1-3")
        self.assertEqual(row[1][2], "adhesives")
        self.assertEqual(row[2][2], "override:shopify:ha-1-3")


if __name__ == "__main__":
    unittest.main()
