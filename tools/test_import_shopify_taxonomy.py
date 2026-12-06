import json
import re
import unittest
import unicodedata
from collections import defaultdict

from import_shopify_taxonomy import (
    DESTINATION,
    ROOT,
    SOURCE_BLOBS,
    build_catalog,
    encode_catalog,
    git_blob_hash,
    parse_categories,
)


def source(*rows):
    return ("\n".join("gid://shopify/TaxonomyCategory/" + row for row in rows)
            + "\n").encode("utf-8")


class ImportTest(unittest.TestCase):
    def test_build_joins_by_id_and_preserves_parent_terms(self):
        german = source("ha-1 : Werkzeug > Schrauben", "ha : Werkzeug")
        english = source("ha : Tools", "ha-1 : Tools > Screws")
        self.assertEqual(build_catalog(german, english), [
            ["ha", "Werkzeug", "Tools"],
            ["ha-1", "Schrauben", "Screws"],
        ])

    def test_rejects_duplicate_ids_and_invalid_hierarchy(self):
        for data in (
            source("ha : Tools", "ha : Other"),
            source("ha-1 : Tools > Screws"),
            source("ha : Tools", "ha-1 : Other > Screws"),
            source("ha : "),
            b"not a category\n",
        ):
            with self.subTest(data=data), self.assertRaises(ValueError):
                parse_categories(data)

    def test_rejects_mismatched_language_ids(self):
        with self.assertRaises(ValueError):
            build_catalog(source("ha : Werkzeug"), source("hb : Care"))


class CatalogTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.payload = (DESTINATION / "categories.json").read_bytes()
        cls.rows = json.loads(cls.payload)

    def test_canonical_catalog_and_license(self):
        self.assertEqual(self.payload, encode_catalog(self.rows))
        self.assertEqual(len(self.rows), 14606)
        self.assertLessEqual(len(self.payload), 1024 * 1024)
        self.assertEqual(git_blob_hash(self.payload), "33ec55cb9819219832dfeac78fcbae2e99453eaf")
        self.assertEqual(
            git_blob_hash((DESTINATION / "LICENSE").read_bytes()),
            SOURCE_BLOBS["LICENSE"],
        )

    def test_ids_and_hierarchy(self):
        identifiers = [row[0] for row in self.rows]
        self.assertEqual(identifiers, sorted(set(identifiers)))
        id_set = set(identifiers)
        for identifier, german, english in self.rows:
            self.assertIsNotNone(re.fullmatch(r"[a-z]{2}(?:-[0-9]+)*", identifier))
            self.assertTrue(german.strip())
            self.assertTrue(english.strip())
            parent, separator, _ = identifier.rpartition("-")
            if separator:
                self.assertIn(parent, id_set)
        self.assertEqual(sum("-" not in identifier for identifier in id_set), 26)

    def test_preserves_general_and_specific_nonfood_concepts(self):
        names = {identifier: german for identifier, german, _ in self.rows}
        for identifier, expected in {
            "ha-6-14-6": "Schrauben",
            "ha-6-14-6-15": "Holzschrauben",
            "ha-6-14-1": "Dübel",
            "hg-10-7-4": "Toilettenpapier",
            "hb-3-10-13-3": "Shampoo",
            "ap-2-26-7-3": "Shampoo",
            "hb-3-12-19": "Zahnpasta",
        }.items():
            self.assertEqual(names[identifier], expected)

    def test_report_exact_label_baseline(self):
        def normalize(name):
            return " ".join(unicodedata.normalize("NFC", name).lower().split())

        index = defaultdict(set)
        for identifier, german, english in self.rows:
            for name in (german, english):
                index[normalize(name)].add(identifier)
        benchmark = json.loads(
            (ROOT / "catalog" / "benchmark.de.json").read_text(encoding="utf-8")
        )
        self.assertEqual(sum(map(len, benchmark.values())), 90)
        print("\nExact-label baseline (not semantic or unit accuracy):")
        for group, terms in benchmark.items():
            counts = [len(index[normalize(term)]) for term in terms]
            print(f"{group}: {sum(n == 1 for n in counts)} unique, "
                  f"{sum(n > 1 for n in counts)} ambiguous, "
                  f"{sum(n == 0 for n in counts)} missing")
        # No coverage gate on the uncurated source. Enriched runtime
        # vocabulary needs independent semantic/category/unit tests.


if __name__ == "__main__":
    unittest.main()
