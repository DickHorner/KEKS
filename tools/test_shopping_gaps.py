import copy
import json
import unittest

from build_shopping_candidates import (
    GAP_REFINEMENTS, RELEVANCE, RELEVANCE_CANDIDATES, RELEVANCE_OVERRIDES,
    TAXONOMY, PROFILES, review_candidates, unfiltered_candidates,
)
from build_shopping_areas import AREAS


class ShoppingGapTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.baseline = unfiltered_candidates()
        cls.audit = json.loads(RELEVANCE.read_bytes())
        cls.gaps = json.loads(GAP_REFINEMENTS.read_bytes())
        cls.taxonomy = json.loads(TAXONOMY.read_bytes())
        cls.overrides = json.loads(RELEVANCE_OVERRIDES.read_bytes())
        cls.reviewed = json.loads(RELEVANCE_CANDIDATES.read_bytes())
        cls.by_id = {row[0][0]: row for row in cls.reviewed}
        cls.areas = {row[0]: row[1] for row in json.loads(AREAS.read_bytes())["rows"]}

    def compile(self, gaps, overrides=None):
        return review_candidates(
            self.baseline, self.audit, self.overrides if overrides is None else overrides,
            gaps=gaps, taxonomy=self.taxonomy,
        )

    def test_preserves_frozen_audit_and_product_semantics(self):
        old = review_candidates(self.baseline, self.audit, {})
        reviewed = self.compile(self.gaps)
        self.assertEqual(reviewed, self.reviewed)
        self.assertEqual(len(reviewed), len(old) + len(self.gaps["rows"]))
        for before, after in zip(old, reviewed):
            self.assertEqual(before[0], after[0])
            self.assertEqual(before[1], after[1][:len(before[1])])
            self.assertEqual(before[2], after[2][:len(before[2])])
            self.assertEqual(before[3:5], after[3:5])
        self.assertEqual(self.by_id["shopify:fb-1-5-2"][5], ["KEEP", "KEEP", "EXCLUDE"])

    def test_explicit_correction_wins_for_new_and_existing_ids(self):
        revised = self.compile(self.gaps, {
            "shopify:fb-1-5-2": {"supermarket": "EXCLUDE"},
            "shopify:fb-2-14#frozen-pasta": {"supermarket": "EXCLUDE", "hardware": "KEEP"},
        })
        by_id = {row[0][0]: row for row in revised}
        self.assertEqual(by_id["shopify:fb-1-5-2"][5], ["EXCLUDE"] * 3)
        self.assertEqual(by_id["shopify:fb-2-14#frozen-pasta"][5],
                         ["EXCLUDE", "EXCLUDE", "KEEP"])

    def test_gaps_have_purchasable_forms_and_profile_areas(self):
        cases = {
            "shopify:fb-2-5-30-1#vanilla-sugar": ("supermarket", "baking", "sachet"),
            "shopify:fb-1-6-2": ("supermarket", "coffee_tea", "g"),
            "shopify:fb-2-18#dry-soup": ("supermarket", "preserved", "pack"),
            "shopify:fb-2-15-2#canned-ravioli": ("supermarket", "preserved", "can"),
            "shopify:fb-2-5-16-7#fresh": ("supermarket", "chilled_convenience", "pack"),
            "shopify:fb-2-15-1-1#maultaschen": ("supermarket", "chilled_convenience", "pack"),
            "shopify:fb-2-18#chilled-soup": ("supermarket", "chilled_convenience", "pack"),
            "shopify:fb-2-14#frozen-pasta": ("supermarket", "frozen", "pack"),
            "shopify:hb-1-8-6-1": ("drugstore", "health", "pack"),
            "shopify:hb-1-8-6-4#gauze-bandage": ("drugstore", "health", "roll"),
            "shopify:bi-25-8#work-gloves": ("hardware", "tools", "pair"),
            "shopify:el-7-15-8#power-strip": ("hardware", "electrical", "piece"),
            "shopify:ha-10-2-2-6": ("hardware", "bathroom", "piece"),
            "shopify:ha-2-10#wood-panel": ("hardware", "building_materials", "piece"),
        }
        for identifier, (profile, area, unit) in cases.items():
            with self.subTest(identifier=identifier):
                i = PROFILES.index(profile)
                self.assertEqual(self.by_id[identifier][5][i], "KEEP")
                self.assertEqual(self.areas[identifier][i], area)
                self.assertEqual(self.by_id[identifier][4][0], unit)

    def test_rejects_duplicate_unknown_and_colliding_gap_data(self):
        gaps = copy.deepcopy(self.gaps)
        gaps["rows"].append(copy.deepcopy(gaps["rows"][0]))
        with self.assertRaises(ValueError):
            self.compile(gaps)
        gaps = copy.deepcopy(self.gaps)
        gaps["rows"][0][0] = ["shopify:missing#unknown"]
        with self.assertRaises(ValueError):
            self.compile(gaps)
        gaps = copy.deepcopy(self.gaps)
        gaps["aliases"]["atlas:milk"] = [["Mehl"], []]
        with self.assertRaisesRegex(ValueError, "New shopping gap alias collision"):
            self.compile(gaps)
        gaps = copy.deepcopy(self.gaps)
        gaps["aliases"]["atlas:unknown"] = [["Neue Milch"], []]
        with self.assertRaises(ValueError):
            self.compile(gaps)


if __name__ == "__main__":
    unittest.main()
