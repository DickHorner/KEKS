"""Compile profile-specific physical shopping areas from stable source references.

Development data for #38; list-level profile selection and UI are separate.
"""
import json

from import_ingredient_atlas import ROOT


RULES = ROOT / "catalog" / "shopping-area-rules.json"
OVERRIDES = ROOT / "catalog" / "shopping-area-overrides.json"
AREAS = ROOT / "catalog" / "shopping-areas.json"


def reference_families(ref):
    yield ref
    if not ref.startswith("shopify:"):
        return
    base, separator, _ = ref.partition("#")
    if separator:
        yield base
    while "-" in base:
        base = base.rpartition("-")[0]
        yield base


def build_areas(rows, rules, overrides, profiles):
    labels = rules["labels"]
    orders = rules["profiles"]
    departments = rules["departments"]
    if (list(orders) != profiles
            or set(labels) != {area for order in orders.values() for area in order}
            or any(not isinstance(names, list) or len(names) != 2
                   or any(not isinstance(name, str) or not name.strip() for name in names)
                   for names in labels.values())
            or any(not order or order[-1] != "other" or len(order) != len(set(order))
                   for order in orders.values())):
        raise ValueError("Invalid shopping area definitions")

    allowed = [set(orders[profile]) for profile in profiles]
    ids = {row[0][0] for row in rows}
    if len(ids) != len(rows) or set(departments) != {row[3] for row in rows}:
        raise ValueError("Invalid shopping area candidate identities or departments")

    def validate_choices(choices, *, partial):
        if (not isinstance(choices, list) or len(choices) != len(profiles)
                or not any(choice is not None for choice in choices)
                or any((choice is None and not partial)
                       or (choice is not None and
                           (not isinstance(choice, str) or choice not in allowed[i]))
                       for i, choice in enumerate(choices))):
            raise ValueError(f"Invalid shopping area choices: {choices}")

    for choices in departments.values():
        validate_choices(choices, partial=False)

    # Index known ancestors per legacy department. Refined variants can
    # match their pinned parent, but Atlas slugs are not a hierarchy.
    families = {(row[3], key) for row in rows
                for ref in row[0] for key in reference_families(ref)}
    family_rules = {}
    concept_rules = {}
    names = set()
    for name, department, refs, choices in rules["families"]:
        validate_choices(choices, partial=True)
        if not name or name in names or not refs:
            raise ValueError(f"Invalid or duplicate family rule: {name}")
        names.add(name)
        for ref in refs:
            if (department, ref) not in families:
                raise ValueError(f"Unknown shopping area family: {department}/{ref}")
            for i, choice in enumerate(choices):
                if choice is None:
                    continue
                key = (department, ref, i)
                if key in family_rules:
                    raise ValueError(f"Duplicate shopping area family: {key}")
                family_rules[key] = (choice, name)

    for name, refs, choices in rules["concepts"]:
        validate_choices(choices, partial=True)
        if not name or name in names or not refs:
            raise ValueError(f"Invalid or duplicate concept rule: {name}")
        names.add(name)
        for ref in refs:
            if ref not in ids:
                raise ValueError(f"Unknown shopping area concept: {ref}")
            for i, choice in enumerate(choices):
                if choice is None:
                    continue
                key = (ref, i)
                if key in concept_rules:
                    raise ValueError(f"Duplicate shopping area concept: {key}")
                concept_rules[key] = (choice, name)

    if not isinstance(overrides, dict):
        raise ValueError("Invalid shopping area overrides")
    for identifier, choices in overrides.items():
        if (identifier not in ids or not isinstance(choices, dict) or not choices
                or not set(choices) <= set(profiles)
                or any(not isinstance(area, str) or area not in orders[profile]
                       for profile, area in choices.items())):
            raise ValueError(f"Invalid shopping area override: {identifier}")

    result = []
    for refs, _, _, department, _, *_ in rows:
        identifier = refs[0]
        areas, evidence = [], []
        for i, profile in enumerate(profiles):
            override = overrides.get(identifier, {}).get(profile)
            exact = concept_rules.get((identifier, i))
            if override is not None:
                area, reason = override, f"override:{identifier}"
            elif exact is not None:
                area, reason = exact
            else:
                matches = set()
                for ref in refs:
                    for ancestor in reference_families(ref):
                        match = family_rules.get((department, ancestor, i))
                        if match is not None:
                            matches.add(match)
                            break
                if len({area for area, _ in matches}) > 1:
                    raise ValueError(f"Conflicting shopping areas: {identifier}/{profile}")
                if matches:
                    area = next(iter(matches))[0]
                    reason = "+".join(sorted({name for _, name in matches}))
                else:
                    area, reason = departments[department][i], f"department:{department}"
            areas.append(area)
            evidence.append(reason)
        result.append([identifier, areas, evidence])
    return {"labels": labels, "profiles": orders,
            "columns": ["id", "areas", "rules"], "rows": result}


def encode_areas(areas):
    def compact(value):
        return json.dumps(value, ensure_ascii=False, separators=(",", ":"))

    lines = ["    " + compact(row) for row in areas["rows"]]
    return ('{\n  "labels": ' + compact(areas["labels"])
            + ',\n  "profiles": ' + compact(areas["profiles"])
            + ',\n  "columns": ' + compact(areas["columns"])
            + ',\n  "rows": [\n' + ",\n".join(lines) + '\n  ]\n}\n').encode("utf-8")
