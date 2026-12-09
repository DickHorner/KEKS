import json
import unittest
from collections import Counter

from build_shopify_candidates import (
    CANDIDATES,
    FAMILIES,
    build_candidates,
    encode_candidates,
)
from import_shopify_taxonomy import DESTINATION


class FamilyTest(unittest.TestCase):
    def setUp(self):
        self.source = [
            ["ha", "Werkzeug", "Tools"],
            ["ha-1", "Schrauben", "Screws"],
            ["ha-1-1", "Holzschrauben", "Wood Screws"],
            ["ha-1-2", "Spezialschrauben", "Special Screws"],
            ["ha-1-2-1", "Stahlschrauben", "Steel Screws"],
            ["ha-1-3", "Schrauben & Muttern", "Screws & Nuts"],
            ["ha-10", "Kabel", "Cables"],
        ]
        self.mapping = {
            "profiles": {"pack": ["pack", "piece"], "piece": ["piece"]},
            "families": [["ha-1", "non_food", "pack"],
                         ["ha-1-1", "non_food", "piece"],
                         ["ha-1-2-1", "non_food", "piece"]],
            "excluded": ["ha-1-2"],
        }

    def test_specific_family_and_exclusion_precedence(self):
        self.assertEqual(build_candidates(self.source, self.mapping)["rows"], [
            ["ha-1", "Schrauben", "Screws", "non_food", "pack"],
            ["ha-1-1", "Holzschrauben", "Wood Screws", "non_food", "piece"],
        ])

    def test_rejects_unknown_family(self):
        self.mapping["families"].append(["ha-2", "non_food", "pack"])
        with self.assertRaises(ValueError):
            build_candidates(self.source, self.mapping)

    def test_rejects_invalid_unit(self):
        self.mapping["profiles"]["pack"] = ["calories"]
        with self.assertRaises(ValueError):
            build_candidates(self.source, self.mapping)


class CandidateTest(unittest.TestCase):
    def test_reproducible_projection(self):
        source = json.loads((DESTINATION / "categories.json").read_bytes())
        mapping = json.loads(FAMILIES.read_bytes())
        candidates = build_candidates(source, mapping)
        payload = CANDIDATES.read_bytes()
        self.assertEqual(payload, encode_candidates(candidates))
        self.assertFalse(any(row[0].startswith("hg-8-11-")
                             for row in candidates["rows"]))
        self.assertLessEqual(len(payload), 1024 * 1024)
        counts = Counter(row[3] for row in candidates["rows"])
        self.assertEqual(len(counts), 19)
        print(f"\nShopify candidates (not semantic accuracy): {len(payload)} bytes; "
              f"{dict(sorted(counts.items()))}")


if __name__ == "__main__":
    unittest.main()
