"""Combine curated Atlas names with the Shopify development candidates."""

import json
import re
import unicodedata
from collections import defaultdict

from build_shopify_candidates import CANDIDATES as SHOPIFY, DEPARTMENTS, UNITS
from build_shopping_areas import AREAS, RULES, OVERRIDES, build_areas, encode_areas
from import_ingredient_atlas import (
    DESTINATION, ROOT, encode_vocabulary, git_blob_hash,
)


NAMES = DESTINATION / "shopping-names.json"
TAXONOMY = SHOPIFY.parent / "categories.json"
REFINEMENTS = ROOT / "catalog" / "shopping-refinements.json"
CANDIDATES = ROOT / "catalog" / "shopping-candidates.json"
RELEVANCE = ROOT / "catalog" / "relevance-audit.json"
GAP_REFINEMENTS = ROOT / "catalog" / "shopping-gap-refinements.json"
RELEVANCE_OVERRIDES = ROOT / "catalog" / "relevance-overrides.json"
RELEVANCE_CANDIDATES = ROOT / "catalog" / "relevance-candidates.json"
PROFILES = ["supermarket", "drugstore", "hardware"]
PURCHASE_UNITS = UNITS | {"sachet", "bunch", "pot", "cube"}


def normalize_name(name):
    return " ".join(unicodedata.normalize("NFC", name).lower().split())


def validate_semantics(identifier, department, units, german, english):
    if (department not in DEPARTMENTS or not isinstance(units, list) or not units
            or len(units) != len(set(units))
            or not set(units) <= PURCHASE_UNITS):
        raise ValueError(f"Invalid purchase semantics: {identifier}")
    for names in (german, english):
        if not isinstance(names, list) or any(not isinstance(name, str) for name in names):
            raise ValueError(f"Invalid name list: {identifier}")
        normalized = [normalize_name(name) for name in names]
        if not normalized or "" in normalized or len(set(normalized)) != len(names):
            raise ValueError(f"Empty or duplicate name: {identifier}")


def build_candidates(source, curated, shopify):
    source_ids = {row[0] for row in source}
    shop_rows = shopify["rows"]
    shop_ids = {row[0]: row[3] for row in shop_rows}
    curated_ids = [row[0] for row in curated]
    if (curated_ids != sorted(set(curated_ids))
            or not set(curated_ids) <= source_ids
            or len(shop_ids) != len(shop_rows)):
        raise ValueError("Unknown, duplicate or unsorted source ID")

    by_pair = defaultdict(set)
    explicit = {}
    by_id = {}
    result = []
    for identifier, department, units, german, english, links in curated:
        validate_semantics(identifier, department, units, german, english)
        row = [[f"atlas:{identifier}"], german, english, department, units]
        result.append(row)
        by_id[identifier] = row
        if not isinstance(links, list):
            raise ValueError(f"Invalid Shopify links: {identifier}")
        for link in links:
            if link in explicit or shop_ids.get(link) != department:
                raise ValueError(f"Invalid or duplicate Shopify link: {link}")
            explicit[link] = identifier
        for de in german:
            for en in english:
                by_pair[department, normalize_name(de), normalize_name(en)].add(identifier)

    for identifier, german, english, department, profile in shop_rows:
        matches = by_pair.get((department, normalize_name(german), normalize_name(english)), ())
        target = explicit.get(identifier)
        if target is not None and matches and target not in matches:
            raise ValueError(f"Reviewed link conflicts with bilingual names: {identifier}")
        if target is None and len(matches) == 1:
            target = next(iter(matches))
        if target is not None:
            by_id[target][0].append(f"shopify:{identifier}")
        else:
            result.append([[f"shopify:{identifier}"], [german], [english],
                           department, shopify["profiles"][profile]])
    return result


def refine_candidates(rows, taxonomy, refinements):
    known = {ref for row in rows for ref in row[0]}
    taxonomy_refs = {f"shopify:{row[0]}" for row in taxonomy}
    known.update(taxonomy_refs)
    replaced = {}
    for i, (refs, german, english, department, units) in enumerate(refinements):
        if not isinstance(refs, list) or not refs:
            raise ValueError("Missing refinement source IDs")
        for ref in refs:
            if not isinstance(ref, str):
                raise ValueError(f"Invalid refinement reference: {ref}")
            source, separator, variant = ref.partition("#")
            # An authored subvariant has its own identity and a real pinned
            # taxonomy parent. It cannot replace or split a source row.
            authored = (len(refs) == 1 and separator == "#"
                        and source in taxonomy_refs
                        and re.fullmatch(r"[a-z0-9]+(?:-[a-z0-9]+)*", variant))
            if (ref not in known and not authored) or ref in replaced:
                raise ValueError(f"Unknown or duplicate refinement source: {ref}")
            replaced[ref] = i
        validate_semantics(refs[0], department, units, german, english)

    result = []
    for row in rows:
        refs = row[0]
        targets = {replaced.get(ref) for ref in refs}
        if targets != {None}:
            if None in targets or len(targets) != 1:
                raise ValueError(f"Refinement splits a consolidated row: {refs}")
        elif row[3] != "non_food" or any(ref.startswith("atlas:") for ref in refs):
            result.append(row)
    # Non-food taxonomy-only rows require explicit selection. The original
    # source projections remain available for future review.
    return result + refinements


def label_collisions(rows):
    collisions = {}
    for locale, column in (("de", 1), ("en", 2)):
        index = defaultdict(set)
        for i, row in enumerate(rows):
            for name in row[column]:
                index[normalize_name(name)].add(i)
        collisions[locale] = sorted(name for name, ids in index.items() if len(ids) > 1)
    return collisions


def extend_reviewed_candidates(rows, gaps, taxonomy):
    if (not isinstance(gaps, dict) or set(gaps) != {"rows", "aliases"}
            or not isinstance(gaps["rows"], list) or not isinstance(gaps["aliases"], dict)):
        raise ValueError("Invalid shopping gap refinements")
    by_id = {row[0][0]: row for row in rows}
    refs = {ref for row in rows for ref in row[0]}
    additions = gaps["rows"]
    for row in additions:
        if (not isinstance(row, list) or len(row) != 6
                or not isinstance(row[0], list) or len(row[0]) != 1
                or not isinstance(row[0][0], str) or row[0][0] in refs
                or not isinstance(row[5], list) or len(row[5]) != len(PROFILES)
                or not set(row[5]) <= {"KEEP", "EXCLUDE"} or "KEEP" not in row[5]):
            raise ValueError(f"Invalid shopping gap addition: {row}")
        refs.add(row[0][0])
    # Reuse the pinned-parent and purchase-semantics validation of authored
    # refinements, without replacing any frozen-audit concept.
    refine_candidates([], taxonomy, [row[:5] for row in additions])

    for identifier, names in gaps["aliases"].items():
        if (identifier not in by_id or not isinstance(names, list) or len(names) != 2
                or any(not isinstance(group, list) for group in names)
                or not any(names)):
            raise ValueError(f"Invalid shopping gap aliases: {identifier}")
        _, german, english, department, units, _ = by_id[identifier]
        validate_semantics(identifier, department, units, german + names[0], english + names[1])

    # The runtime resolves aliases across both languages. Keep existing
    # ambiguities, but never attach another identity to an occupied name.
    def name_index(candidates):
        index = defaultdict(set)
        for refs, german, english, *_ in candidates:
            for name in german + english:
                index[normalize_name(name)].add(refs[0])
        return index

    result = []
    for refs, german, english, department, units, statuses in rows:
        de, en = gaps["aliases"].get(refs[0], ([], []))
        result.append([refs, german + de, english + en, department, units, statuses])
    result.extend(additions)
    before = name_index(rows)
    for name, identities in name_index(result).items():
        if len(identities) > 1 and not identities <= before.get(name, set()):
            raise ValueError(f"New shopping gap alias collision: {name}")
    return result


def review_candidates(rows, audit, overrides, *, gaps=None, taxonomy=()):
    if audit["profiles"] != PROFILES:
        raise ValueError("Invalid relevance profiles")
    decisions = {}
    for refs, german, english, statuses, *_ in audit["rows"]:
        key = tuple(refs)
        if (key in decisions or len(statuses) != 3
                or not set(statuses) <= {"KEEP", "EXCLUDE", "UNCLEAR"}):
            raise ValueError(f"Invalid relevance decision: {refs}")
        decisions[key] = (german, english, statuses)
    identities = {tuple(row[0]) for row in rows}
    if len(identities) != len(rows) or identities != decisions.keys():
        raise ValueError("Relevance decisions do not cover candidate identities")
    reviewed = []
    for refs, german, english, department, units in rows:
        de, en, statuses = decisions[tuple(refs)]
        if (de, en) != (german[0], english[0]):
            raise ValueError(f"Relevance label mismatch: {refs}")
        reviewed.append([refs, german, english, department, units, statuses])
    if gaps is not None:
        reviewed = extend_reviewed_candidates(reviewed, gaps, taxonomy)
    identifiers = {row[0][0] for row in reviewed}
    if not isinstance(overrides, dict):
        raise ValueError("Invalid relevance overrides")
    for identifier, choices in overrides.items():
        if (identifier not in identifiers or not isinstance(choices, dict)
                or not choices or not set(choices) <= set(PROFILES)
                or any(value not in ("KEEP", "EXCLUDE") for value in choices.values())):
            raise ValueError(f"Invalid relevance override: {identifier}")
    result = []
    for refs, german, english, department, units, statuses in reviewed:
        choices = overrides.get(refs[0], {})
        effective = [choices.get(profile, status)
                     for profile, status in zip(PROFILES, statuses)]
        result.append([refs, german, english, department, units, effective])
    return result


def unfiltered_candidates():
    source = (DESTINATION / "vocabulary.json").read_bytes()
    taxonomy = TAXONOMY.read_bytes()
    if git_blob_hash(source) != "886020810af63b933cc1c3fe89af98704b9b624b":
        raise ValueError("Unexpected pinned Atlas projection")
    if git_blob_hash(taxonomy) != "33ec55cb9819219832dfeac78fcbae2e99453eaf":
        raise ValueError("Unexpected pinned taxonomy projection")
    rows = build_candidates(json.loads(source), json.loads(NAMES.read_bytes()),
                            json.loads(SHOPIFY.read_bytes()))
    rows = refine_candidates(rows, json.loads(taxonomy), json.loads(REFINEMENTS.read_bytes()))
    return rows


def main():
    reviewed = review_candidates(
        unfiltered_candidates(), json.loads(RELEVANCE.read_bytes()),
        json.loads(RELEVANCE_OVERRIDES.read_bytes()),
        gaps=json.loads(GAP_REFINEMENTS.read_bytes()),
        taxonomy=json.loads(TAXONOMY.read_bytes()),
    )
    areas = build_areas(reviewed, json.loads(RULES.read_bytes()),
                        json.loads(OVERRIDES.read_bytes()), PROFILES)
    AREAS.write_bytes(encode_areas(areas))
    RELEVANCE_CANDIDATES.write_bytes(encode_vocabulary(reviewed))
    rows = [row[:5] for row in reviewed if "KEEP" in row[5]]
    payload = encode_vocabulary(rows)
    CANDIDATES.write_bytes(payload)
    print(f"{len(rows)} candidate rows; {len(payload)} UTF-8 bytes")
    print(f"Git blob: {git_blob_hash(payload)}")
    for locale, names in label_collisions(rows).items():
        print(f"{locale}: {len(names)} unresolved exact-name collisions: {names}")


if __name__ == "__main__":
    main()
