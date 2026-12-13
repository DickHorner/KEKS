"""Export the blind #36 worksheet or compare a completed copy. No catalog writes."""

import csv
import json
import sys
from pathlib import Path

from import_shopify_taxonomy import ROOT


CATALOG = ROOT / "catalog"
PROFILES = ["supermarket", "drugstore", "hardware"]
HEADER = ["refs", "de", "en", "source_parent", *PROFILES, "note"]


def ratings(audit, row):
    return tuple("".join(audit["rules"][code][0][0] for code in vote[0][:3])
                 for vote in row[6:8])


def supplemental(audit, row):
    first, second = ratings(audit, row)
    final = "".join(value[0] for value in row[3])
    return row[5] or first != second or first != final or "U" in first + second + final


def worksheet(audit, sample):
    parents = {key: de for key, de, _ in json.loads(
        (CATALOG / "shopify/categories.json").read_bytes())}
    result = {}
    for row in audit["rows"]:
        key = ",".join(row[0])
        if key not in sample and not supplemental(audit, row):
            continue
        context = []
        for ref in row[0]:
            if ref.startswith("shopify:"):
                parent = ref.split("#")[0].removeprefix("shopify:").rpartition("-")[0]
                if parent:
                    context.append(parents[parent])
        result[key] = [row[1], row[2], " / ".join(context)]
    return result


def compare(stream, expected, sample, decisions):
    reader = csv.reader(stream, delimiter="\t")
    if next(reader, None) != HEADER:
        raise ValueError("Unexpected review header")
    votes = {}
    for fields in reader:
        if len(fields) != len(HEADER):
            raise ValueError(f"Malformed row {reader.line_num}")
        key = fields[0]
        if key in votes or expected.get(key) != fields[1:4]:
            raise ValueError(f"Duplicate or changed identity at row {reader.line_num}")
        if not set(fields[4:7]) <= {"KEEP", "EXCLUDE", "UNCLEAR"}:
            raise ValueError(f"Missing or invalid decision at row {reader.line_num}")
        votes[key] = fields[4:7]
    if votes.keys() != expected.keys():
        raise ValueError("Incomplete review")

    for group, keys in [("sample", sample), ("additional", votes.keys() - sample)]:
        if not keys:
            continue
        for i, profile in enumerate(PROFILES):
            misses = sorted(k for k in keys if votes[k][i] != decisions[k][i])
            matches = len(keys) - len(misses)
            print(group, profile, f"{matches}/{len(keys)}", f"{matches / len(keys):.2%}")
            for key in misses:
                print(key, expected[key][0], "review", votes[key][i], "audit", decisions[key][i])


def main():
    audit = json.loads((CATALOG / "relevance-audit.json").read_bytes())
    frozen = json.loads((CATALOG / "relevance-review-sample.json").read_bytes())
    sample = {",".join(row[0]) for row in frozen["rows"]}
    expected = worksheet(audit, sample)
    if len(sys.argv) == 1:
        writer = csv.writer(sys.stdout, delimiter="\t", lineterminator="\n")
        writer.writerow(HEADER)
        for key, names in expected.items():
            writer.writerow([key, *names, "", "", "", ""])
    elif len(sys.argv) == 2:
        decisions = {",".join(row[0]): row[3] for row in audit["rows"]}
        with Path(sys.argv[1]).open(encoding="utf-8-sig", newline="") as stream:
            compare(stream, expected, sample, decisions)
    else:
        sys.exit("Usage: review_relevance.py [completed.tsv]")


if __name__ == "__main__":
    main()
