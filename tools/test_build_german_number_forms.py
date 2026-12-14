import json
import unittest

from build_german_number_forms import OUTPUT, build_forms, number_forms
from build_shopping_candidates import CANDIDATES, RELEVANCE_CANDIDATES, normalize_name


class GermanNumberFormsTest(unittest.TestCase):
    def test_dictionary_heads_preserve_preparation_and_qualifiers(self):
        lexicon = {
            "apfel": {("Apfel", "Äpfel", "m")},
            "äpfel": {("Apfel", "Äpfel", "m")},
            "tomaten": {("Tomate", "Tomaten", "f")},
            "aufstrich": {("Aufstrich", "Aufstriche", "m")},
            "kabel": {None},
            "blumenkohl": {("Blumenkohl", "Blumenkohle", "m")},
            "magermilch": {("Magermilch", "Magermilche", "f")},
        }
        self.assertEqual(number_forms("Tafeläpfel", lexicon), ("Tafelapfel", "Tafeläpfel"))
        self.assertEqual(number_forms("Gehackte Tomaten (Dose)", lexicon),
                         ("Gehackte Tomate (Dose)", "Gehackte Tomaten (Dose)"))
        self.assertEqual(number_forms("Veganer Aufstrich", lexicon),
                         ("Veganer Aufstrich", "Vegane Aufstriche"))
        self.assertIsNone(number_forms("Mehl", lexicon))
        self.assertIsNone(number_forms("Ladekabel", lexicon))
        self.assertIsNone(number_forms("Blumenkohl", lexicon))
        self.assertIsNone(number_forms("Magermilch", lexicon))
        self.assertIsNone(number_forms("Äpfel vom Markt", lexicon))
        for label in ("TK-Pasta", "Gehörschutz", "Baugips", "Silikon", "Limonade"):
            self.assertIsNone(number_forms(label, lexicon))

    def test_shared_alias_is_excluded(self):
        catalog = [
            [["atlas:one"], ["Apfel"], ["Apple"], "produce", ["piece"]],
            [["shopify:two"], ["Apfel"], ["Other"], "deli", ["piece"]],
        ]
        self.assertEqual(build_forms(catalog, {"apfel": {("Apfel", "Äpfel", "m")}}), [])

    def test_bundled_forms_cover_catalog_departments_with_matching_aliases(self):
        catalog = json.loads(CANDIDATES.read_bytes())
        by_id = {row[0][0]: row for row in catalog}
        forms = dict(json.loads(OUTPUT.read_bytes()))
        self.assertFalse(forms.keys() - by_id.keys())
        self.assertEqual({by_id[key][3] for key in forms},
                         {row[3] for row in catalog})
        self.assertGreater(len(forms), len(catalog) // 2)
        self.assertLessEqual(RELEVANCE_CANDIDATES.stat().st_size + OUTPUT.stat().st_size,
                             1024 * 1024)
        for key, pairs in forms.items():
            aliases = set(map(normalize_name, by_id[key][1]))
            self.assertTrue(pairs)
            for pair in pairs:
                self.assertEqual(len(pair), 2)
                self.assertNotEqual(pair[0], pair[1])
                self.assertTrue(aliases.intersection(map(normalize_name, pair)), (key, pair))
