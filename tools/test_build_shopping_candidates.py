import json
import unittest
from collections import Counter

from build_shopping_candidates import (
    CANDIDATES, NAMES, SHOPIFY, build_candidates, label_collisions,
)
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


class InventoryTest(unittest.TestCase):
    def test_reproducible_projection(self):
        source = (DESTINATION / "vocabulary.json").read_bytes()
        self.assertEqual(git_blob_hash(source), "886020810af63b933cc1c3fe89af98704b9b624b")
        curated = json.loads(NAMES.read_bytes())
        shopify = json.loads(SHOPIFY.read_bytes())
        rows = build_candidates(json.loads(source), curated, shopify)
        payload = CANDIDATES.read_bytes()
        self.assertEqual(payload, encode_vocabulary(rows))
        refs = [ref for row in rows for ref in row[0]]
        self.assertEqual(Counter(refs), Counter(
            [f"atlas:{row[0]}" for row in curated]
            + [f"shopify:{row[0]}" for row in shopify["rows"]]))
        self.assertEqual((len(curated), len(rows)), (491, 2045))
        self.assertEqual(len(refs), 2201)
        self.assertEqual(len({row[3] for row in rows}), 19)
        self.assertLessEqual(len(payload), 1024 * 1024)
        collisions = label_collisions(rows)
        self.assertEqual({locale: len(names) for locale, names in collisions.items()},
                         {"de": 19, "en": 8})
        print(f"\nCombined candidates: {len(rows)} rows; {len(payload)} bytes; "
              f"unresolved labels: {collisions}")


if __name__ == "__main__":
    unittest.main()
