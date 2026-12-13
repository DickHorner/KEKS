import hashlib
import json
import unittest
from collections import Counter

from import_shopify_taxonomy import ROOT, git_blob_hash
from build_shopping_candidates import unfiltered_candidates
from import_ingredient_atlas import encode_vocabulary

CATALOG = ROOT / "catalog"
PROFILES = ["supermarket", "drugstore", "hardware"]


class RelevanceAuditTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.audit = json.loads((CATALOG / "relevance-audit.json").read_bytes())
        cls.rows = cls.audit["rows"]
        cls.baseline = unfiltered_candidates()

    def test_pinned_inputs_and_identity(self):
        for name, blob in [
            ("shopify/categories.json", "33ec55cb9819219832dfeac78fcbae2e99453eaf"),
        ]:
            self.assertEqual(git_blob_hash((CATALOG / name).read_bytes()), blob)
        self.assertEqual(git_blob_hash(encode_vocabulary(self.baseline)),
                         "0b5688101d95d14308df11d712e0e5be377639f2")
        for data in (self.audit,):
            self.assertEqual(data["baseline"], "2e12a9782888a699035bff92f0a99ac3f91308b3")
            self.assertEqual(data["catalog_blob"], "0b5688101d95d14308df11d712e0e5be377639f2")
        self.assertEqual(len(self.rows), 2058)
        self.assertEqual(len({tuple(r[0]) for r in self.rows}), 2058)
        refs = [ref for row in self.rows for ref in row[0]]
        self.assertEqual(len(set(refs)), len(refs))
        self.assertEqual([r[:3] for r in self.rows],
                         [[refs, de[0], en[0]] for refs, de, en, *_ in self.baseline])
        # Exact byte stream sent in twelve consecutive blocks, without departments.
        inputs = "".join(f"{i}\t{'/'.join(de)}\t{'/'.join(en)}\n"
                         for i, (_, de, en, *_) in enumerate(self.baseline, 1))
        self.assertEqual(hashlib.sha256(inputs.encode()).hexdigest(),
                         "9bd4ff344004db857d1534c26cfb9af0290a2584251621268b43e0bf8ed65af8")

    def test_votes_and_decisions(self):
        raw = json.dumps([r[6:8] for r in self.rows], ensure_ascii=False, separators=(",", ":"))
        self.assertEqual(hashlib.sha256(raw.encode()).hexdigest(),
                         "9c02276058897389ca276905b446a6070c992b9d0e73474031c203f6da607f30")
        self.assertEqual(self.audit["profiles"], PROFILES)
        rules = self.audit["rules"]
        priority = ["KEEP", "UNCLEAR", "EXCLUDE"]
        for row in self.rows:
            self.assertEqual(len(row), 8)
            for vote in row[6:8]:
                self.assertRegex(vote[0], r"^[FVPCHBAWLOGXSTINRDU]{3}!?$")
            codes = [min((row[6][0][i], row[7][0][i]),
                         key=lambda c: priority.index(rules[c][0])) for i in range(3)]
            self.assertEqual(row[4], "".join(codes))
            self.assertEqual(row[3], [rules[c][0] for c in codes])
        for i, profile in enumerate(PROFILES):
            counts = Counter(row[3][i] for row in self.rows)
            self.assertEqual({s: counts[s] for s in priority}, self.audit["summary"]["final"][profile])
            pairs = Counter("".join(rules[v[0][i]][0][0] for v in row[6:8]) for row in self.rows)
            self.assertEqual(dict(pairs), self.audit["summary"]["before"][profile])
        self.assertEqual(sum("KEEP" in row[3] for row in self.rows), self.audit["summary"]["union"])
