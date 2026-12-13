import csv
import hashlib
import io
import json
import unittest
from collections import Counter
from contextlib import redirect_stdout
from datetime import date

from import_shopify_taxonomy import git_blob_hash
from review_relevance import CATALOG, HEADER, PROFILES, compare, ratings, supplemental, worksheet


class RelevanceAuditTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.audit = json.loads((CATALOG / "relevance-audit.json").read_bytes())
        cls.rows = cls.audit["rows"]
        cls.summary = cls.audit["summary"]
        cls.frozen = json.loads((CATALOG / "relevance-review-sample.json").read_bytes())
        cls.sample = {",".join(r[0]) for r in cls.frozen["rows"]}
        cls.baseline = json.loads((CATALOG / "shopping-candidates.json").read_bytes())

    def test_pinned_inputs_and_identity(self):
        for name, blob in [
            ("shopping-candidates.json", "0b5688101d95d14308df11d712e0e5be377639f2"),
            ("shopify/categories.json", "33ec55cb9819219832dfeac78fcbae2e99453eaf"),
            ("relevance-review-sample.json", "60ad2a5891e8d59f17f931012d60effdfdce89ee"),
        ]:
            self.assertEqual(git_blob_hash((CATALOG / name).read_bytes()), blob)
        for data in (self.audit, self.frozen):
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

    def test_frozen_sample(self):
        seed = self.frozen["seed"]
        chosen = []
        for department in sorted({r[3] for r in self.baseline}):
            pool = sorted([[r[0], r[1][0], department] for r in self.baseline
                           if r[3] == department], key=lambda r: ",".join(r[0]))
            for i in range(len(pool) - 1, 0, -1):
                seed = (1664525 * seed + 1013904223) % 2**32
                j = seed * (i + 1) // 2**32
                pool[i], pool[j] = pool[j], pool[i]
            chosen.extend(pool[:20])
        self.assertEqual(chosen, self.frozen["rows"])
        self.assertEqual(len(self.sample), 380)

    def test_votes_and_reasons(self):
        raw = json.dumps([r[6:8] for r in self.rows], ensure_ascii=False, separators=(",", ":"))
        self.assertEqual(hashlib.sha256(raw.encode()).hexdigest(),
                         "9c02276058897389ca276905b446a6070c992b9d0e73474031c203f6da607f30")
        self.assertEqual(self.audit["profiles"], PROFILES)
        rules = self.audit["rules"]
        for status, codes in [("KEEP", "FVPCHBAWLOG"), ("EXCLUDE", "XSTINRD"), ("UNCLEAR", "U")]:
            for code in codes:
                self.assertEqual(rules[code][0], status)
                self.assertTrue(rules[code][1].strip())
        self.assertEqual(set(rules), set("FVPCHBAWLOGXSTINRDU"))
        for source in self.audit["sources"].values():
            self.assertTrue(source["url"].startswith("https://"))
            date.fromisoformat(source["date"])
            self.assertTrue(source["finding"].strip() and source["limit"].strip())
        reviews = self.audit["reviews"]
        self.assertEqual(set(reviews), {r[8] for r in self.rows if r[8]})
        for cause, reason, sources in reviews.values():
            self.assertTrue(cause and reason.strip())
            self.assertLessEqual(set(sources), self.audit["sources"].keys())
        for row in self.rows:
            refs, de, en, result, codes, flagged, first, second, review = row
            self.assertTrue(refs and de and en)
            self.assertIs(type(flagged), bool)
            self.assertEqual(len(codes), 3)
            self.assertEqual(result, [rules[c][0] for c in codes])
            for vote in (first, second):
                self.assertRegex(vote[0], r"^[FVPCHBAWLOGXSTINRDU]{3}!?$")
                if vote[0].endswith("!"):
                    self.assertTrue(flagged)
                if set("UGR") & set(vote[0]):
                    self.assertTrue(vote[1].strip())
            a, b = ratings(self.audit, row)
            if a != b or "U" in a + b + codes or codes != first[0][:3] or (
                    flagged and "KEEP" in result):
                self.assertIn(review, reviews, refs)
            if "R" in codes and not review:
                self.assertTrue(first[1].strip())

    def test_specialist_regressions(self):
        # One-based positions in the pinned, identity-checked sequence.
        parts = {492, 539, 936, 937, 960, 992, 1049, 1050, 1130, 1131, 1132, 1133, 1134,
                 1139, 1146, 1168, 1169, 1170, 1171, 1172, 1173, 1176, 1177, 1200, 1201,
                 1217, 1218, 1322, 1323, 1324, 1330, 1331, 1332, 1674, 1825, 1826,
                 1827, 2049, 2050}
        for i in parts:
            row = self.rows[i - 1]
            self.assertTrue(row[5], row[0])
            self.assertEqual(row[3], ["EXCLUDE"] * 3, row[0])
        for i in (234, 1150, 1603, 1806):
            self.assertIn("KEEP", self.rows[i - 1][3])

    def test_totals_and_pre_adjudication(self):
        selected = [r for r in self.rows if ",".join(r[0]) in self.sample]
        for j, profile in enumerate(PROFILES):
            counts = Counter(row[3][j] for row in self.rows)
            self.assertEqual(dict(counts), self.summary["final"][profile])
            for group, rows in [("before", self.rows), ("sampleBefore", selected)]:
                pairs = Counter(a[j] + b[j] for a, b in (ratings(self.audit, r) for r in rows))
                self.assertEqual(dict(pairs), self.summary[group][profile])
        causes = Counter()
        for row in self.rows:
            a, b = ratings(self.audit, row)
            if a != b:
                causes[self.audit["reviews"][row[8]][0]] += sum(x != y for x, y in zip(a, b))
        self.assertEqual(dict(causes), self.summary["disagreementsByCause"])
        self.assertEqual(sum(causes.values()), 430)
        self.assertEqual(sum("KEEP" in r[3] for r in self.rows), self.summary["union"])
        self.assertEqual(sum(r[5] for r in self.rows), self.summary["specialistReview"])
        self.assertEqual(sum(supplemental(self.audit, r) for r in self.rows),
                         self.summary["supplement"])
        expected = worksheet(self.audit, self.sample)
        self.assertEqual(len(expected), self.summary["blindTotal"])
        self.assertLessEqual(self.sample, expected.keys())

    def test_review_comparison(self):
        names = {"a": ["Mehl", "Flour", ""], "b": ["Hefe", "Yeast", ""]}
        votes = ["KEEP", "EXCLUDE", "EXCLUDE"]
        rows = [[key, *labels, *votes, ""] for key, labels in names.items()]
        rows[1][4] = "UNCLEAR"

        def run(items):
            stream = io.StringIO()
            csv.writer(stream, delimiter="\t").writerows([HEADER, *items])
            stream.seek(0)
            with redirect_stdout(io.StringIO()) as output:
                compare(stream, names, {"a"}, {"a": votes, "b": votes})
            return output.getvalue()

        report = run(rows)
        self.assertIn("sample supermarket 1/1", report)
        self.assertIn("additional supermarket 0/1", report)
        self.assertIn("b Hefe review UNCLEAR audit KEEP", report)
        for invalid in [rows[:1], rows * 2, [rows[0][:-2] + ["", ""]], [["unknown"]]]:
            with self.assertRaises(ValueError):
                run(invalid)
