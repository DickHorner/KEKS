import json
import unittest
import unicodedata
from collections import Counter

from import_shopify_taxonomy import ROOT, git_blob_hash


class SemanticBenchmarkTest(unittest.TestCase):
    def test_frozen_department_quality_sample(self):
        payload = (ROOT / "catalog" / "department-quality-sample.json").read_bytes()
        self.assertEqual(git_blob_hash(payload), "ed18c898ffd14677f83baa90fb972981877c79e0")
        sample = json.loads(payload)
        departments = {row[3] for row in json.loads(
            (ROOT / "catalog" / "shopping-candidates.json").read_bytes())}
        # The frozen sample predates the new convenience group.
        # Keep its original labels and hash; new prepared-food regressions
        # are covered separately in test_build_shopping_candidates.py.
        self.assertEqual(set(sample) | {"convenience"}, departments)
        seen = set()
        for department, rows in sample.items():
            per_locale = 6 if department in {"deli", "meat_fish"} else 3
            self.assertEqual(Counter(row[0] for row in rows),
                             {"de": per_locale, "en": per_locale})
            for _, name, unit in rows:
                key = " ".join(unicodedata.normalize("NFC", name).lower().split())
                self.assertTrue(key and unit)
                self.assertNotIn(key, seen)
                seen.add(key)

    def test_frozen_fixture(self):
        payload = (ROOT / "catalog" / "semantic-benchmark.json").read_bytes()
        self.assertEqual(git_blob_hash(payload), "533c4ad1f3f024c3c1a4ffc5ebe749c29a23b18b")
        benchmark = json.loads(payload)
        expected_counts = {
            "food": 30,
            "drugstore": 20,
            "household": 20,
            "hardware": 20,
            "garden": 20,
            "baby_pet": 20,
            "office_general": 20,
        }
        departments = {
            "produce", "bakery", "grains", "baking", "breakfast",
            "preserved", "seasoning", "coffee_tea", "snacks",
            "household", "hygiene", "baby", "pet", "meat_fish",
            "deli", "convenience", "dairy", "frozen", "drinks", "non_food", "other",
        }
        units = {
            "piece", "kg", "g", "l", "ml", "m", "pack", "roll",
            "pair", "sheet", "tube", "jar", "can", "cube", "bunch",
            "bar",
        }
        self.assertEqual(set(benchmark), {"domains", "abstain"})
        self.assertEqual(set(benchmark["domains"]), set(expected_counts))
        seen = set()

        def check_name(locale, name):
            normalized = " ".join(unicodedata.normalize("NFC", name).lower().split())
            self.assertTrue(normalized)
            key = (locale, normalized)
            self.assertNotIn(key, seen)
            seen.add(key)

        for domain, count in expected_counts.items():
            rows = benchmark["domains"][domain]
            self.assertEqual(len(rows), count)
            self.assertEqual(
                Counter(row[0] for row in rows),
                {"de": count // 2, "en": count // 2},
            )
            for locale, name, department, unit in rows:
                check_name(locale, name)
                self.assertIn(department, departments)
                self.assertIn(unit, units)

        abstain = benchmark["abstain"]
        self.assertEqual(len(abstain), 12)
        self.assertEqual(
            Counter((locale, reason) for locale, _, reason in abstain),
            {(locale, reason): 3 for locale in ("de", "en")
             for reason in ("ambiguous", "unknown")},
        )
        for locale, name, _ in abstain:
            check_name(locale, name)


if __name__ == "__main__":
    unittest.main()
