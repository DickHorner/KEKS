import json
import unittest

from import_ingredient_atlas import (
    DESTINATION,
    SOURCE_BLOBS,
    build_vocabulary,
    encode_vocabulary,
    git_blob_hash,
)


class ImportTest(unittest.TestCase):
    def setUp(self):
        self.source = {
            "publicReleaseApproved": True,
            "license": {"metadata": "CC0-1.0"},
            "recordsBySlug": {
                "milk": {
                    "slug": "milk",
                    "displayName": "Milk",
                    "category": "dairy",
                    "aliases": ["milch"],
                    "license": {"metadata": "CC0-1.0"},
                    "images": {"original": {"path": "unused.webp"}},
                }
            },
        }

    def build(self):
        return build_vocabulary(json.dumps(self.source))

    def test_projects_only_vocabulary(self):
        self.assertEqual(self.build(), [
            ["milk", "Milk", "dairy", None, ["milch"]],
        ])

    def test_rejects_nonpublic_or_unlicensed_metadata(self):
        self.source["publicReleaseApproved"] = False
        with self.assertRaises(ValueError):
            self.build()
        self.source["publicReleaseApproved"] = True
        self.source["recordsBySlug"]["milk"]["license"]["metadata"] = "unknown"
        with self.assertRaises(ValueError):
            self.build()

    def test_rejects_mismatched_slug(self):
        self.source["recordsBySlug"]["milk"]["slug"] = "apple"
        with self.assertRaises(ValueError):
            self.build()


class VocabularyTest(unittest.TestCase):
    def test_pinned_projection(self):
        payload = (DESTINATION / "vocabulary.json").read_bytes()
        rows = json.loads(payload)
        self.assertEqual(payload, encode_vocabulary(rows))
        self.assertEqual(git_blob_hash(payload), "886020810af63b933cc1c3fe89af98704b9b624b")
        self.assertEqual(len(rows), 1896)
        self.assertEqual(sum(len(row[4]) for row in rows), 9100)
        self.assertEqual([row[0] for row in rows],
                         sorted(set(row[0] for row in rows)))
        self.assertEqual(git_blob_hash(
            (DESTINATION / "LICENSE-DATA.md").read_bytes()),
            SOURCE_BLOBS["LICENSE-DATA.md"])
        records = {row[0]: row for row in rows}
        self.assertIn("milch", records["milk"][4])
        self.assertIn("apfel", records["apple"][4])
        self.assertEqual(records["shampoo"][2], "personal")
        self.assertEqual(records["toilet-paper"][2], "household")
        self.assertEqual(records["cat-litter"][2], "pet")


if __name__ == "__main__":
    unittest.main()
