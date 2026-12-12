"""Build development-only shopping candidates from the pinned taxonomy."""

import json

from import_shopify_taxonomy import DESTINATION, git_blob_hash


FAMILIES = DESTINATION / "shopping-families.json"
CANDIDATES = DESTINATION / "shopping-candidates.json"
DEPARTMENTS = {
    "produce", "bakery", "grains", "baking", "breakfast", "preserved",
    "seasoning", "coffee_tea", "snacks", "household", "hygiene", "baby",
    "pet", "meat_fish", "deli", "convenience", "dairy", "frozen", "drinks", "non_food",
}
UNITS = {
    "piece", "pack", "g", "kg", "ml", "l", "bottle", "roll", "pair",
    "sheet", "tube", "jar", "can", "m", "bar", "bag", "cup",
}


def generic_label(label):
    label = label.lower()
    return ("&" in label or "/" in label or "replacement parts" in label
            or bool(set(label.split()) & {
                "and", "or", "und", "oder", "accessories", "prescription",
                "zubeh\u00f6r", "ersatzteile",
            }))


def build_candidates(source, mapping):
    profiles = mapping["profiles"]
    families = mapping["families"]
    excluded = set(mapping["excluded"])
    rules = {identifier: (department, profile)
             for identifier, department, profile in families}
    identifiers = [row[0] for row in source]
    if identifiers != sorted(set(identifiers)):
        raise ValueError("Source IDs must be unique and sorted")
    if (len(rules) != len(families)
            or len(excluded) != len(mapping["excluded"])
            or not (rules.keys() | excluded) <= set(identifiers)
            or rules.keys() & excluded):
        raise ValueError("Invalid or duplicate taxonomy family ID")
    if (set(profiles) != {profile for _, profile in rules.values()}
            or any(department not in DEPARTMENTS for department, _ in rules.values())
            or any(not units or len(units) != len(set(units))
                   or not set(units) <= UNITS for units in profiles.values())):
        raise ValueError("Invalid department or purchase-unit profile")

    rows = []
    for identifier, german, english in source:
        key = identifier
        rule = None
        while key:
            if key in excluded:
                rule = None
                break
            if rule is None:
                rule = rules.get(key)
            key = key.rpartition("-")[0]
        if rule is None or generic_label(german) or generic_label(english):
            continue
        department, profile = rule
        if department in {"produce", "meat_fish"} and any(
            word in (german + " " + english).lower()
            for word in ("frozen", "tiefk\u00fchl", "gefroren")
        ):
            continue
        rows.append([identifier, german, english, department, profile])
    return {"profiles": profiles, "rows": rows}


def encode_candidates(candidates):
    def compact(value):
        return json.dumps(value, ensure_ascii=False, separators=(",", ":"))

    lines = ["    " + compact(row) for row in candidates["rows"]]
    return ('{\n  "profiles": ' + compact(candidates["profiles"])
            + ',\n  "rows": [\n' + ",\n".join(lines) + '\n  ]\n}\n').encode("utf-8")


def main():
    source = (DESTINATION / "categories.json").read_bytes()
    if git_blob_hash(source) != "33ec55cb9819219832dfeac78fcbae2e99453eaf":
        raise ValueError("Unexpected pinned taxonomy projection")
    mapping = json.loads(FAMILIES.read_bytes())
    candidates = build_candidates(json.loads(source), mapping)
    payload = encode_candidates(candidates)
    CANDIDATES.write_bytes(payload)
    print(f"{len(candidates['rows'])} candidate rows; {len(payload)} UTF-8 bytes")
    print(f"Git blob: {git_blob_hash(payload)}")


if __name__ == "__main__":
    main()
